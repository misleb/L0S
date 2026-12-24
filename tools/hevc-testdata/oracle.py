"""oracle.py -- the command lists the Raspberry Pi 5's HEVC decoder is given, worked out from a clip's facts.

    python3 oracle.py FACTS LIST --stream STREAM   a clip's, its stream checked first
    python3 oracle.py FACTS LIST --variants        cases made by hand, with no stream

make.py runs it for every list there is. What user/lib/media/hevc_list_test.l0 compares hevc_list.l0 with: the .list
files of user/lib/media/testdata, each from the .facts beside it. It was written from the hardware's description and
H.265 by another author, without sight of hevc_list.l0, and is to stay so: neither is ever changed by copying from
the other. Slice data is taken to be where its stream has it, from device address 0xA00000000.
"""
import argparse
from dataclasses import dataclass
from hashlib import sha256
from pathlib import Path
import re
from zlib import crc32

import cabac


VERSION = "1"
DEVICE_BASE = 0xA00000000
CABAC_INIT, SAO_LUMA, SAO_CHROMA, DEBLOCK_OFF, FILTER_SLICES, NO_BACKWARD, IDR = (
    1, 2, 4, 8, 16, 32, 64
)
CLIP = re.compile(r"clip (\d+) (\d+) shown (\d+) (\d+) (\d+) (\d+) frames (\d+) bytes (\d+)")
FRAME = re.compile(
    r"frame (\d+) au (\d+) (\d+) slice (\d+) (\d+) crc (\d+) nal (\d+)"
    r" type (\d+) poc (-?\d+) slot (\d+) qp (-?\d+) merge (\d+) flags (\d+)"
    r" deblock (-?\d+) (-?\d+) chroma (-?\d+) (-?\d+) refs((?: \d+:-?\d+)*)"
)


@dataclass(frozen=True)
class Clip:
    width: int
    height: int
    x: int
    y: int
    shown_width: int
    shown_height: int
    frames: int
    size: int


@dataclass(frozen=True)
class Fixed:
    min_cb: int
    ctb: int
    min_tb: int
    max_tb: int
    intra_depth: int
    inter_depth: int
    luma_depth: int
    chroma_depth: int
    chroma_format: int
    amp: int
    sao: int
    strong_intra: int
    cu_qp_delta: int
    qp_cb: int
    bypass: int
    skip: int
    sign_hiding: int
    constrained_intra: int
    cb: int
    cr: int
    parallel_merge: int
    filter_slices: int
    pictures_held: int


@dataclass(frozen=True)
class Frame:
    number: int
    au_start: int
    au_length: int
    slice_start: int
    slice_length: int
    crc: int
    nal: int
    slice_type: int
    poc: int
    slot: int
    qp: int
    merge: int
    flags: int
    beta: int
    tc: int
    cb: int
    cr: int
    refs: tuple[tuple[int, int], ...]


def require(condition, description):
    if not condition:
        raise ValueError(description)


def parse_clip(line):
    match = CLIP.fullmatch(line)
    require(match is not None, "invalid clip line")
    clip = Clip(*map(int, match.groups()))
    require(16 <= clip.width <= 4096 and 16 <= clip.height <= 4096, "coded size outside 16..4096")
    require(
        clip.shown_width > 0 and clip.shown_height > 0
        and clip.x + clip.shown_width <= clip.width
        and clip.y + clip.shown_height <= clip.height,
        "invalid shown window",
    )
    require(clip.frames > 0 and 0 < clip.size <= (1 << 32) * 64 - DEVICE_BASE,
            "invalid clip frame count or byte size")
    return clip


def parse_fixed(line, clip):
    fields = line.split()
    require(len(fields) == 24 and fields[0] == "fixed", "expected 23 fixed values")
    fixed = Fixed(*map(int, fields[1:]))
    require((fixed.luma_depth, fixed.chroma_depth, fixed.chroma_format) == (8, 8, 1),
            "only 8-bit 4:2:0 is supported")
    require(3 <= fixed.min_cb <= fixed.ctb <= 6, "unsupported coding block sizes")
    require(2 <= fixed.min_tb < fixed.min_cb and fixed.min_tb <= fixed.max_tb <= min(5, fixed.ctb),
            "unsupported transform block sizes")
    for depth in (fixed.intra_depth, fixed.inter_depth):
        require(0 <= depth <= fixed.ctb - fixed.min_tb, "invalid transform hierarchy depth")
    for flag in (fixed.amp, fixed.sao, fixed.strong_intra, fixed.cu_qp_delta, fixed.bypass,
                 fixed.skip, fixed.sign_hiding, fixed.constrained_intra, fixed.filter_slices):
        require(flag in (0, 1), "invalid fixed flag")
    require(fixed.min_cb <= fixed.qp_cb <= fixed.ctb, "invalid CU QP delta block size")
    require(fixed.cu_qp_delta or fixed.qp_cb == fixed.ctb, "disabled CU QP delta requires CTB size")
    require(-12 <= fixed.cb <= 12 and -12 <= fixed.cr <= 12, "invalid PPS chroma QP offset")
    require(2 <= fixed.parallel_merge <= fixed.ctb, "invalid log2 parallel merge level")
    require(1 <= fixed.pictures_held <= 16, "invalid pictures-held count")
    require(clip.width % (1 << fixed.min_cb) == 0 and clip.height % (1 << fixed.min_cb) == 0,
            "coded size must be a multiple of the minimum coding block")
    return fixed


def parse_frame(line, clip, fixed, number):
    match = FRAME.fullmatch(line)
    require(match is not None, "invalid frame line")
    *fields, refs_text = match.groups()
    refs = tuple(tuple(map(int, ref.split(":"))) for ref in refs_text.split())
    frame = Frame(*map(int, fields), refs)
    require(frame.number == number, f"expected frame {number}")
    require(frame.slice_type in (1, 2), "only P and I slices are supported")
    require(frame.nal in (*range(10), *range(16, 22)), "unsupported VCL NAL type")
    require(frame.flags < 128, "unknown frame flags")
    require(bool(frame.flags & IDR) == (frame.nal in (19, 20)), "inconsistent IDR flag")
    require(0 <= frame.qp <= 51, "8-bit slice QP must be in 0..51")
    require(frame.slot < 16 and all(slot < 16 for slot, _ in refs), "invalid picture slot")
    require(-6 <= frame.beta <= 6 and -6 <= frame.tc <= 6, "invalid deblocking offset")
    for base, offset in ((fixed.cb, frame.cb), (fixed.cr, frame.cr)):
        require(-12 <= offset <= 12 and -12 <= base + offset <= 12, "invalid slice chroma QP offset")
    require(fixed.sao or not frame.flags & (SAO_LUMA | SAO_CHROMA), "slice SAO requires SPS SAO")
    require(fixed.filter_slices or not frame.flags & FILTER_SLICES,
            "slice loop filter requires PPS loop filter across slices")
    if frame.slice_type == 2:
        require(not refs and frame.merge == 0 and not frame.flags & (CABAC_INIT | NO_BACKWARD),
                "I slice has inter-only fields")
    else:
        require(1 <= len(refs) <= 15 and 1 <= frame.merge <= 5 and not frame.flags & IDR,
                "invalid P slice references, merge count or IDR flag")
        require(bool(frame.flags & NO_BACKWARD) == all(poc <= frame.poc for _, poc in refs),
                "no-backward-reference flag disagrees with full picture order counts")
    require(
        frame.au_start <= frame.slice_start
        and frame.slice_start + frame.slice_length <= frame.au_start + frame.au_length <= clip.size
        and frame.slice_length > 0,
        "slice bytes must be inside their access unit and clip",
    )
    require(frame.crc <= 0xFFFFFFFF, "CRC-32 out of range")
    return frame


def read_facts(text, name, stream, variants):
    lines = [line.strip() for line in text.splitlines() if line.strip()]
    records = [line for line in lines if not line.startswith("#")]
    if variants:
        require(stream is None, "variants have no stream")
        require(records and len(records) % 3 == 0, "expected clip/fixed/frame triples")
        frames = []
        for start in range(0, len(records), 3):
            clip = parse_clip(records[start])
            fixed = parse_fixed(records[start + 1], clip)
            frame = parse_frame(records[start + 2], clip, fixed, len(frames))
            require(frame.crc == 0, "streamless variants require crc 0")
            frames.append((clip, fixed, frame))
        return frames

    require(stream is not None, "a stream is required")
    hash_line = re.compile(rf"# {re.escape(Path(name).stem)}\.hevc SHA-256 ([0-9a-fA-F]{{64}})")
    hashes = [match[1].lower() for line in lines if (match := hash_line.fullmatch(line))]
    require(len(hashes) == 1, "expected one stream SHA-256 in facts")
    require(sha256(stream).hexdigest() == hashes[0], "stream SHA-256 mismatch")
    require(len(records) >= 2, "missing clip or fixed line")
    clip = parse_clip(records[0])
    fixed = parse_fixed(records[1], clip)
    require(clip.size == len(stream), "stream byte count mismatch")
    require(clip.frames == len(records) - 2, "frame count mismatch")
    frames = []
    previous_end = 0
    for number, line in enumerate(records[2:]):
        frame = parse_frame(line, clip, fixed, number)
        require(frame.au_start >= previous_end, f"frame {number}: access units overlap or are out of order")
        previous_end = frame.au_start + frame.au_length
        data = stream[frame.slice_start:frame.slice_start + frame.slice_length]
        require(crc32(data) == frame.crc, f"frame {number}: slice CRC-32 mismatch")
        frames.append((clip, fixed, frame))
    return frames


def slice_messages(frame):
    # P and I map to 2 and 1. With temporal MVP off, L0 is inferred.
    header = (3 - frame.slice_type) | (len(frame.refs) << 2) | (frame.merge << 11) | (1 << 14)
    if frame.flags & NO_BACKWARD:
        header |= 1 << 10
    messages = [header]
    for slot, poc in frame.refs:
        messages.extend((slot, poc & 0xFFFF))

    # H.265 infers the loop-filter-across-tiles flag as 1 with tiles disabled.
    deblocking = (frame.beta & 15) | ((frame.tc & 15) << 4) | (1 << 10)
    deblocking |= bool(frame.flags & DEBLOCK_OFF) << 8
    deblocking |= bool(frame.flags & FILTER_SLICES) << 9
    messages.append(deblocking)
    messages.append((frame.cb & 31) | ((frame.cr & 31) << 5))
    return messages


def command_list(clip, fixed, frame):
    # The start remainder belongs to the enable write.
    address, remainder = divmod(DEVICE_BASE + frame.slice_start, 64)
    commands = [(0x40, address), (0x44, frame.slice_length), (0x48, 0x80), (0x48, 0x40 | remainder)]
    init_type = 0 if frame.slice_type == 2 else (2 if frame.flags & CABAC_INIT else 1)
    qp = min(51, max(0, frame.qp))
    commands.extend((0x1000 + 4 * i, word) for i, word in enumerate(cabac.words(init_type, qp)))
    commands.append((0x68, (20 << 12) | (20 << 6)))

    messages = slice_messages(frame)
    commands.append((0x60, len(messages)))
    commands.extend((0x4000 + 4 * i, word) for i, word in enumerate(messages))

    sps0 = sum(value << (4 * i) for i, value in enumerate((
        fixed.min_cb, fixed.ctb, fixed.min_tb, fixed.max_tb, fixed.luma_depth,
        fixed.chroma_depth, fixed.intra_depth, fixed.inter_depth,
    )))
    sps1 = (fixed.chroma_format << 16) | (fixed.amp << 18) | (fixed.strong_intra << 21)
    pps = (fixed.qp_cb | (fixed.cu_qp_delta << 4) | (fixed.bypass << 5) | (fixed.skip << 6)
           | (fixed.sign_hiding << 7) | (((fixed.cb + frame.cb) & 255) << 8)
           | (((fixed.cr + frame.cr) & 255) << 16) | (fixed.constrained_intra << 24))
    commands.extend(((0x00, sps0), (0x04, sps1), (0x08, pps), (0x18, 0)))

    ctb_size = 1 << fixed.ctb
    last_col, last_width = divmod(clip.width - 1, ctb_size)
    last_row, last_height = divmod(clip.height - 1, ctb_size)
    tile_end = (last_row << 16) | last_col
    slice_reg = (frame.merge | (len(frame.refs) << 4) | (frame.slice_type << 12)
                 | (bool(frame.flags & SAO_LUMA) << 14) | (bool(frame.flags & SAO_CHROMA) << 15)
                 | ((last_width + 1) << 17) | ((last_height + 1) << 24))
    status = 1 | (last_col << 5) | (last_row << 18)
    commands.extend(((0x10, 0), (0x14, tile_end), (0x64, tile_end), (0x0C, slice_reg),
                     (0x30, qp), (0x1C, 0x6FFFF), (0x34, 0), (0x38, status)))
    return commands


def render(facts_bytes, name, stream=None, variants=False):
    frames = read_facts(facts_bytes.decode("ascii"), name, stream, variants)
    lines = [f"# {name} SHA-256 {sha256(facts_bytes).hexdigest()}", f"# HEVC command-list oracle {VERSION}"]
    for clip, fixed, frame in frames:
        commands = command_list(clip, fixed, frame)
        lines.append(f"frame {frame.number} entries {len(commands)}")
        lines.extend(f"{offset:04x} {value:08x}" for offset, value in commands)
    return ("\n".join(lines) + "\n").encode("ascii")


def main():
    parser = argparse.ArgumentParser(description="HEVC command lists from a clip's facts")
    parser.add_argument("facts", type=Path)
    parser.add_argument("output", type=Path)
    source = parser.add_mutually_exclusive_group(required=True)
    source.add_argument("--stream", type=Path, help="paired .hevc stream to verify")
    source.add_argument("--variants", action="store_true", help="read streamless clip/fixed/frame triples")
    args = parser.parse_args()
    try:
        stream = args.stream.read_bytes() if args.stream is not None else None
        result = render(args.facts.read_bytes(), args.facts.name, stream, args.variants)
        args.output.write_bytes(result)
    except (OSError, ValueError) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")


if __name__ == "__main__":
    main()
