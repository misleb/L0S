"""facts.py -- what a clip's HEVC stream holds, worked out from the stream alone, and the clip's record made from it.

The field values come from ffmpeg's trace_headers filter. Where each NAL unit lies comes from this file's own search of
the stream's bytes. The rest is worked out here from H.265's clauses, named beside each step. It takes what x265 makes
for make.py and refuses the rest: reference sets taken or predicted from the SPS's, later or long-term references,
tiles, WPP and weighted prediction.
"""

import hashlib
import re
import struct
import subprocess
import zlib

P, I = 1, 2
AUD, VPS, SPS, PPS = 35, 32, 33, 34
IDRS = (19, 20)


class Wrong(Exception):
    """The stream is not as it must be, or holds something this file does not work out."""


# ---------------------------------------------------------------- bytes


def nal_units(b):
    """Each NAL unit of an Annex B stream, as (start, begin, end): its start code's first byte, with the zero byte that
    may come before it, its own first byte, and the byte past its last. Zeros after a NAL unit are not its own (B.2)."""
    codes = [m.start() for m in re.finditer(b"\x00\x00\x01", b)]
    units = []
    for k, at in enumerate(codes):
        begin = at + 3
        end = codes[k + 1] if k + 1 < len(codes) else len(b)
        while end > begin and b[end - 1] == 0:
            end -= 1
        start = at - 1 if at > 0 and b[at - 1] == 0 else at
        units.append((start, begin, end))
    return units


def stored_index(nal, n):
    """Where byte n of a NAL unit, counted without its emulation-prevention bytes, is as stored. A 3 after two zeros is
    such a byte (7.3.1.1)."""
    zeros = seen = 0
    for k, v in enumerate(nal):
        if zeros >= 2 and v == 3:
            zeros = 0
            continue
        if seen == n:
            return k
        seen += 1
        zeros = zeros + 1 if v == 0 else 0
    raise Wrong(f"a NAL unit has no byte {n}")


# ---------------------------------------------------------------- ffmpeg's trace


class Fields:
    """One NAL unit's fields, in order: each a name, its first bit (from the NAL unit's, emulation-prevention bytes
    removed), its length in bits and its value."""

    def __init__(self):
        self.all = []

    def get(self, name, absent=None):
        for n, _, _, v in self.all:
            if n == name:
                return v
        if absent is None:
            raise Wrong(f"the trace has no {name}")
        return absent

    def at(self, name):
        for n, at, _, _ in self.all:
            if n == name:
                return at
        raise Wrong(f"the trace has no {name}")

    def end(self):
        _, at, bits, _ = self.all[-1]
        return at + bits


LINE = re.compile(r"\[trace_headers @ [^]]*\] (\d+) +(\S+) +([01]+) = (-?\d+)$")


def traced(text):
    """The NAL units of trace_headers' output, after the copy of the parameter sets it prints first."""
    units = []
    started = False
    for line in text.splitlines():
        if not line.startswith("[trace_headers"):
            continue
        if "] Packet: " in line:
            started = True
        m = LINE.match(line)
        if not (started and m):
            continue
        at, name, bits, value = int(m[1]), m[2], m[3], int(m[4])
        if name == "forbidden_zero_bit":
            units.append(Fields())
        units[-1].all.append((name, at, len(bits), value))
    return units


def trace(path):
    r = subprocess.run(
        ["ffmpeg", "-hide_banner", "-nostdin", "-v", "trace", "-f", "hevc", "-i", path, "-c", "copy", "-bsf:v", "trace_headers", "-f", "null", "-"],
        capture_output=True, text=True, errors="replace")
    if r.returncode != 0:
        raise Wrong("ffmpeg can't read the stream")
    return traced(r.stderr)


# ---------------------------------------------------------------- H.265's derivations


def order_count(lsb, log2_max_lsb, prev, irap):
    """A picture's order count, from its low part and prev, that of the last picture of temporal layer 0 that may be
    referred to (8.3.1). Every IRAP picture here starts a sequence, so its high part is 0."""
    if irap:
        return lsb
    size = 1 << log2_max_lsb
    prev_lsb = prev % size
    msb = prev - prev_lsb
    if lsb < prev_lsb and prev_lsb - lsb >= size // 2:
        msb += size
    elif lsb > prev_lsb and lsb - prev_lsb > size // 2:
        msb -= size
    return msb + lsb


def earlier_set(h, sps):
    """The slice's reference picture set: the earlier pictures, nearest first, each as its distance back and whether
    this picture uses it (7.4.8). Only a set the slice spells out is worked out; x265 writes no other kind here."""
    if h.get("short_term_ref_pic_set_sps_flag") or h.get("inter_ref_pic_set_prediction_flag", 0):
        raise Wrong("a slice takes or predicts its reference set from the SPS's, which this check does not work out")
    if sps.get("num_short_term_ref_pic_sets") or sps.get("long_term_ref_pics_present_flag"):
        raise Wrong("the SPS has reference sets or long-term pictures, which this check does not work out")
    if h.get("num_positive_pics"):
        raise Wrong("a slice refers to later pictures")
    back, out = 0, []
    for k in range(h.get("num_negative_pics")):
        back += h.get(f"delta_poc_s0_minus1[{k}]") + 1
        out.append((back, bool(h.get(f"used_by_curr_pic_s0_flag[{k}]"))))
    return out


def list0(used, active):
    """Reference list 0 with no later or long-term pictures and no changes: the earlier ones used, nearest first, over
    again up to the active count (8.3.4)."""
    if not used:
        raise Wrong("a P slice uses no picture")
    return [used[k % len(used)] for k in range(active)]


# ---------------------------------------------------------------- the facts


def clip_facts(sps, pps):
    """The sizes, the frame rate the VUI gives, and the 23 fixed values in the record's order."""
    for f, name in ((pps, "tiles_enabled_flag"), (pps, "entropy_coding_sync_enabled_flag"), (pps, "weighted_pred_flag"),
                    (pps, "dependent_slice_segments_enabled_flag"), (pps, "lists_modification_present_flag"),
                    (pps, "output_flag_present_flag"), (pps, "num_extra_slice_header_bits"),
                    (sps, "scaling_list_enabled_flag"), (sps, "pcm_enabled_flag"), (sps, "sps_temporal_mvp_enabled_flag")):
        if f.get(name):
            raise Wrong(f"{name} is {f.get(name)}, outside the constrained stream")
    unit = 2 if sps.get("chroma_format_idc") == 1 else None
    if unit is None:
        raise Wrong("the stream is not 4:2:0")
    coded = sps.get("pic_width_in_luma_samples"), sps.get("pic_height_in_luma_samples")
    left, right, top, bottom = (unit * sps.get(f"conf_win_{s}_offset", 0) for s in ("left", "right", "top", "bottom"))
    min_cb = sps.get("log2_min_luma_coding_block_size_minus3") + 3
    ctb = min_cb + sps.get("log2_diff_max_min_luma_coding_block_size")
    min_tb = sps.get("log2_min_luma_transform_block_size_minus2") + 2
    top_layer = sps.get("sps_max_sub_layers_minus1")
    fixed = [
        min_cb, ctb, min_tb, min_tb + sps.get("log2_diff_max_min_luma_transform_block_size"),
        sps.get("max_transform_hierarchy_depth_intra"), sps.get("max_transform_hierarchy_depth_inter"),
        sps.get("bit_depth_luma_minus8") + 8, sps.get("bit_depth_chroma_minus8") + 8, sps.get("chroma_format_idc"),
        sps.get("amp_enabled_flag"), sps.get("sample_adaptive_offset_enabled_flag"), sps.get("strong_intra_smoothing_enabled_flag"),
        pps.get("cu_qp_delta_enabled_flag"), ctb - pps.get("diff_cu_qp_delta_depth", 0),
        pps.get("transquant_bypass_enabled_flag"), pps.get("transform_skip_enabled_flag"), pps.get("sign_data_hiding_enabled_flag"),
        pps.get("constrained_intra_pred_flag"), pps.get("pps_cb_qp_offset"), pps.get("pps_cr_qp_offset"),
        pps.get("log2_parallel_merge_level_minus2") + 2, pps.get("pps_loop_filter_across_slices_enabled_flag"),
        sps.get(f"sps_max_dec_pic_buffering_minus1[{top_layer}]") + 1,
    ]
    return {"coded": coded, "shown": (left, top, coded[0] - left - right, coded[1] - top - bottom), "fixed": fixed,
            "rate": (sps.get("vui_time_scale"), sps.get("vui_num_units_in_tick"))}


def slice_facts(h, kind, sps, pps, poc):
    """What a slice header says, and what it leaves to the PPS (7.4.7.1)."""
    p = h.get("slice_type") == P
    sao = h.get("slice_sao_luma_flag", 0), h.get("slice_sao_chroma_flag", 0)
    off = h.get("slice_deblocking_filter_disabled_flag", pps.get("pps_deblocking_filter_disabled_flag", 0))
    beta, tc = (h.get(f"slice_{n}_offset_div2", pps.get(f"pps_{n}_offset_div2", 0)) for n in ("beta", "tc"))
    across = h.get("slice_loop_filter_across_slices_enabled_flag", pps.get("pps_loop_filter_across_slices_enabled_flag"))
    used, held = [], []
    if kind not in IDRS:
        before = earlier_set(h, sps)
        held = [poc - back for back, _ in before]
        used = [poc - back for back, u in before if u]
    refs = []
    if p:
        if h.get("num_ref_idx_active_override_flag"):
            active = h.get("num_ref_idx_l0_active_minus1") + 1
        else:
            active = pps.get("num_ref_idx_l0_default_active_minus1") + 1
        refs = list0(used, active)
    flags = (h.get("cabac_init_flag", 0) | sao[0] << 1 | sao[1] << 2 | off << 3 | across << 4
             | (p and all(r < poc for r in refs)) << 5 | (kind in IDRS) << 6)
    return {
        "type": h.get("slice_type"), "qp": 26 + pps.get("init_qp_minus26") + h.get("slice_qp_delta"),
        "merge": 5 - h.get("five_minus_max_num_merge_cand") if p else 0, "flags": flags, "deblock": (beta, tc),
        "chroma": (h.get("slice_cb_qp_offset", 0), h.get("slice_cr_qp_offset", 0)), "refs": refs, "held": held,
    }


def stream_facts(b, units):
    """The clip's facts, and each frame's in decode order, from the stream's bytes and its traced NAL units."""
    places = nal_units(b)
    kinds = [(b[begin] >> 1) & 63 for _, begin, _ in places]
    if kinds != [u.get("nal_unit_type") for u in units]:
        raise Wrong("ffmpeg's NAL units are not the ones in the stream's bytes")
    sps = pps = clip = None
    frames, starts, prev = [], [], 0
    for (start, begin, end), kind, h in zip(places, kinds, units):
        if kind == AUD:
            starts.append(start)
        elif kind == SPS:
            sps = h
        elif kind == PPS:
            pps = h
        if kind >= 32:
            continue
        if kind not in IDRS + (0, 1):
            raise Wrong(f"NAL unit type {kind} is neither IDR nor trailing")
        if not h.get("first_slice_segment_in_pic_flag") or len(starts) != len(frames) + 1:
            raise Wrong("a picture is not one slice after one delimiter")
        now = clip_facts(sps, pps)
        if clip not in (None, now):
            raise Wrong("the parameter sets change")
        clip = now
        poc = order_count(h.get("slice_pic_order_cnt_lsb", 0), sps.get("log2_max_pic_order_cnt_lsb_minus4") + 4, prev, kind in IDRS)
        if kind != 0 and h.get("nuh_temporal_id_plus1") == 1:
            prev = poc
        # The header ends with byte_alignment(), so the slice data starts on a whole byte (7.3.6.1, 7.3.2.12).
        last = h.all[-1][0]
        if not last.startswith("alignment_bit_equal_to_") or h.end() % 8:
            raise Wrong("a slice header does not end aligned")
        rbsp = h.end() // 8
        at = begin + stored_index(b[begin:end], rbsp)
        frames.append({"nal": kind, "poc": poc, "slice": (at, end - at), "rbsp": begin + rbsp, **slice_facts(h, kind, sps, pps, poc)})
    if not frames or starts[0] != 0:
        raise Wrong("the stream does not start with a delimiter and a picture")
    for f, start, after in zip(frames, starts, starts[1:] + [len(b)]):
        f["au"] = (start, after - start)
    return clip, frames


# ---------------------------------------------------------------- the slots, and what is written


def slotted(frames):
    """Gives each frame a slot of the decoder's 16 to be kept in, and its references theirs: the lowest slot free once
    the pictures this frame no longer holds are gone."""
    slots = {}
    for n, f in enumerate(frames):
        slots = {} if f["nal"] in IDRS else {s: p for s, p in slots.items() if p in f["held"]}
        where = {p: s for s, p in slots.items()}
        if any(p not in where for p in f["refs"]):
            raise Wrong(f"frame {n} refers to a picture that is gone")
        f["slots"] = [where[p] for p in f["refs"]]
        f["slot"] = next(s for s in range(16) if s not in slots)
        slots[f["slot"]] = f["poc"]
    return frames


def record(clip, frames):
    """The clip's record, a GL0WHVR1 file, as user/lib/media/hevc_record.l0 reads it."""
    head = b"GL0WHVR1" + struct.pack("<11I", 128, 64, len(frames), *clip["coded"], *clip["shown"], *clip["rate"])
    out = (head + struct.pack("<18B2b3B", *clip["fixed"])).ljust(128, b"\0")
    for f in frames:
        refs = b"".join(struct.pack("<Bxxxi", s, p) for s, p in zip(f["slots"], f["refs"]))
        out += struct.pack("<4Ii7B4b", *f["au"], *f["slice"], f["poc"], f["nal"], f["type"], f["slot"], f["qp"], f["merge"],
                           len(f["refs"]), f["flags"], *f["deblock"], *f["chroma"]).ljust(32, b"\0") + refs.ljust(32, b"\0")
    return out


def words(*parts):
    return " ".join(str(v) for p in parts for v in (p if isinstance(p, (list, tuple)) else [p]))


def facts_text(b, clip, frames, about):
    """The facts as text: comments, the clip, its fixed values, and a line a frame."""
    lines = [f"# {line}" for line in about]
    lines.append(words("clip", clip["coded"], "shown", clip["shown"], "frames", len(frames), "bytes", len(b)))
    lines.append(words("fixed", clip["fixed"]))
    for n, f in enumerate(frames):
        data = b[f["slice"][0]:sum(f["slice"])]
        lines.append(f"# frame {n}'s slice data: SHA-256 {hashlib.sha256(data).hexdigest()}")
        lines.append(words("frame", n, "au", f["au"], "slice", f["slice"], "crc", zlib.crc32(data), "nal", f["nal"], "type", f["type"],
                           "poc", f["poc"], "slot", f["slot"], "qp", f["qp"], "merge", f["merge"], "flags", f["flags"],
                           "deblock", f["deblock"], "chroma", f["chroma"], "refs", [f"{s}:{p}" for s, p in zip(f["slots"], f["refs"])]))
    return "\n".join(lines) + "\n"
