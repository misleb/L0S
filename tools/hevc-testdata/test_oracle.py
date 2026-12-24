"""test_oracle.py -- tests of oracle.py, and that it makes every .list of user/lib/media/testdata as it is there."""
from dataclasses import replace
from hashlib import sha256
from pathlib import Path
import unittest

import oracle


DATA = Path(__file__).resolve().parents[2] / "user/lib/media/testdata"
VARIANTS = DATA / "hevc-variants.facts"


class Commands(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.frames = oracle.read_facts(VARIANTS.read_text(), VARIANTS.name, None, True)

    def commands(self, case):
        return oracle.command_list(*self.frames[case])

    def registers(self, case):
        return dict(self.commands(case))

    def test_full_order_and_address(self):
        commands = self.commands(0)
        # Frame 2: 3479 = 54*64+23, length 359 including the stored tail.
        self.assertEqual(commands[:4], [
            (0x40, 0x28000036), (0x44, 359), (0x48, 0x80), (0x48, 0x57),
        ])
        # 20*4096+20*64 = 0x14500. Two references give 3+2*2 messages.
        self.assertEqual([r for r, _ in commands[4:43]], list(range(0x1000, 0x109C, 4)))
        self.assertEqual(commands[43:45], [(0x68, 0x14500), (0x60, 7)])
        self.assertEqual([r for r, _ in commands[45:52]], list(range(0x4000, 0x401C, 4)))
        # CTBs cover 136x96 in 3 columns and 2 rows. The last CTB is (2,1).
        # SLICE uses width 8, height 32, SAO both, type 1, two refs, three merges.
        # STATUS uses 1 + 2*32 + 1*2^18. MODE sets bits 17 and 18 over 0xffff.
        self.assertEqual(commands[52:], [
            (0x00, 0x00885263), (0x04, 0x00210000), (0x08, 0x95), (0x18, 0),
            (0x10, 0), (0x14, 0x10002), (0x64, 0x10002), (0x0C, 0x2010D023),
            (0x30, 0), (0x1C, 0x6FFFF), (0x34, 0), (0x38, 0x40041),
        ])

    def test_signed_fields_and_filter_flags(self):
        # -6 is 0xa in four bits. tc occupies the high nibble. Tile filter is 0x400.
        self.assertEqual(self.registers(2)[0x4024], 0x45A)
        # Case 3 disables SAO and slice filtering. Tile filtering is inferred as 1.
        self.assertEqual(self.registers(3)[0x400C], 0x500)
        self.assertEqual(self.registers(3)[0x0C], 0x20101013)
        # PPS combines (-5-7, 7+5) => (0xf4, 0x0c).
        # Slice alone uses signed five-bit (-7, 5) => 0x19 | (5*32).
        self.assertEqual(self.registers(4)[0x08], 0x000CF495)
        self.assertEqual(self.registers(4)[0x4028], 0xB9)

    def test_slice_message_and_ref_order(self):
        registers = self.registers(8)
        # 0x4000 for collocated L0, 0x1800 for 3 merges, 0x400 for backward-only,
        # 8 for two L0 references and 2 for P. 69999 mod 65536 is 0x116f.
        self.assertEqual([registers[r] for r in range(0x4000, 0x401C, 4)],
                         [0x5C0A, 15, 0x116F, 4, 0, 0x400, 0])
        intra = self.registers(5)
        # I uses 1 in the message, 2 in SLICE, no L0 or merge fields.
        self.assertEqual(intra[0x4000], 0x4001)
        self.assertEqual(intra[0x4004], 0x600)  # Filter across slices and tiles.
        self.assertEqual(intra[0x0C], 0x2010E000)

    def test_coded_size_and_full_ctb(self):
        # 816 -> 12*64+48 (not 810). 1080 -> 16*64+56.
        # 1920 -> 30 full CTBs. 1088 -> 17 full CTBs.
        for case, slice_reg, tile_end, status in (
            (6, 0x3860D015, 0x10000C, 0x400181),
            (7, 0x4080D011, 0x10001D, 0x4003A1),
        ):
            with self.subTest(case=case):
                regs = self.registers(case)
                self.assertEqual((regs[0x0C], regs[0x14], regs[0x64], regs[0x38]),
                                 (slice_reg, tile_end, tile_end, status))

    def test_fixed_fields(self):
        # Case 5: QP block 6, bypass (0x20), skip (0x40), constrained intra (bit 24).
        self.assertEqual(self.registers(5)[0x08], 0x01000066)
        self.assertEqual(self.registers(5)[0x04], 0x00010000)
        clip, fixed, frame = self.frames[0]
        fixed = replace(fixed, min_cb=4, ctb=5, min_tb=3, max_tb=4, intra_depth=2,
                        inter_depth=1, amp=1)
        # SPS0 nibbles from high to low: inter=1, intra=2, 8, 8, max=4, min=3, CTB=5, CB=4.
        # SPS1 adds AMP at bit 18 to chroma format 1 and strong intra at bit 21.
        # Clearing just SAO luma leaves bit 15 on.
        regs = dict(oracle.command_list(replace(clip, width=144), fixed,
                                      replace(frame, flags=frame.flags & ~oracle.SAO_LUMA)))
        self.assertEqual((regs[0x00], regs[0x04], regs[0x0C] & 0xC000),
                         (0x12884354, 0x250000, 0x8000))

    def test_cabac_init_types_and_end_padding(self):
        # H.265 §9.3.2.2. SAO merge 153 gives m=0,n=56, byte 14.
        # I at QP51: SAO type 200 gives (m,n)=(15,48), state 95, byte 63.
        # Split 139/141 give states 56/72 and bytes 14/17.
        self.assertEqual(self.registers(5)[0x1000], 0x110E3F0E)
        # P at QP23: 185 has (10,56), state 70, byte 13.
        # Split 107/139 give states 50/64 and bytes 26/1.
        self.assertEqual(self.registers(8)[0x1000], 0x011A0D0E)
        # P with cabac_init_flag uses type 2. 160 clamps the state to 1 at either
        # endpoint. At QP0 split 107/139 give state 72 (byte 17) for both.
        # At QP51 they give 24/56 (bytes 78/14). Negative shifts round down.
        self.assertEqual(self.registers(0)[0x1000], 0x11117C0E)
        self.assertEqual(self.registers(1)[0x1000], 0x0E4E7C0E)
        self.assertEqual(self.registers(1)[0x30], 51)
        # I at QP51: last two chroma significance values 139/111 give
        # 56/56 (from 72-16 and 104-48). Both bytes are 14. Two zero pads follow.
        self.assertEqual(self.registers(5)[0x1098], 0x00000E0E)
        # 154 has m=0,n=64 and is 1 for every initType and QP. It is position 39.
        for case in (0, 1, 5, 8):
            self.assertEqual(self.registers(case)[0x1024] >> 24, 1)

    def test_unsupported_facts(self):
        source = VARIANTS.read_bytes()
        for old, new, message in (
            (b"0 0 8 8 1", b"0 0 10 10 1", "8-bit"),
            (b"type 1", b"type 0", "P and I"),
            (b"flags 39", b"flags 167", "unknown frame flags"),
            (b"crc 0", b"crc 1", "require crc 0"),
            (b"slice 3479 359", b"slice 3479 360", "inside their access unit"),
            (b"flags 39", b"flags 7", "no-backward-reference flag"),
            (b"15:69999", b"16:69999", "picture slot"),
        ):
            with self.subTest(message=message), self.assertRaisesRegex(ValueError, message):
                oracle.render(source.replace(old, new, 1), VARIANTS.name, variants=True)

    def test_lists_of_cases(self):
        for stem in ("hevc-variants", "hevc-large"):
            with self.subTest(stem=stem):
                facts = DATA / f"{stem}.facts"
                self.assertEqual(oracle.render(facts.read_bytes(), facts.name, variants=True),
                                 (DATA / f"{stem}.list").read_bytes())


class Clips(unittest.TestCase):
    def test_lists_of_clips(self):
        for stem, start in (("hevc-pattern", 102), ("hevc-extended", 108)):
            with self.subTest(stem=stem):
                name = f"{stem}.facts"
                facts = (DATA / name).read_bytes()
                stream = (DATA / f"{stem}.hevc").read_bytes()
                actual = oracle.render(facts, name, stream)
                self.assertEqual(actual, (DATA / f"{stem}.list").read_bytes())
                # AU starts at byte zero. Slice begins at 64 + 38 or 64 + 44,
                # with 2529 bytes in either stream (0x9e1). Header EPBs only move it.
                self.assertEqual(actual.splitlines()[2:7], [
                    b"frame 0 entries 60", b"0040 28000001", b"0044 000009e1", b"0048 00000080",
                    b"0048 00000066" if start == 102 else b"0048 0000006c",
                ])

    def test_stream_hash_and_each_clip_crc(self):
        for stem, start in (("hevc-pattern", 102), ("hevc-extended", 108)):
            with self.subTest(stem=stem):
                name = f"{stem}.facts"
                facts = (DATA / name).read_bytes()
                stream = (DATA / f"{stem}.hevc").read_bytes()
                corrupt = stream[:start] + bytes([stream[start] ^ 1]) + stream[start + 1:]
                with self.assertRaisesRegex(ValueError, "SHA-256 mismatch"):
                    oracle.render(facts, name, corrupt)
                # Replace the full-stream hash so the CRC must independently detect the change.
                adjusted = facts.replace(sha256(stream).hexdigest().encode(),
                                         sha256(corrupt).hexdigest().encode(), 1)
                with self.assertRaisesRegex(ValueError, r"frame 0: slice CRC-32 mismatch"):
                    oracle.render(adjusted, name, corrupt)


if __name__ == "__main__":
    unittest.main(verbosity=2)
