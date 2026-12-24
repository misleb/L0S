"""extend.py -- a stream given a slice header extension of zero bytes, so that emulation-prevention bytes come before
its slice data, where x265's own short headers have none.

Each PPS gets slice_segment_header_extension_present_flag. Each slice header gets an extension of EXTENSION zero bytes
before its alignment. Decoders ignore what an extension holds (H.265 7.4.7.1), so the pictures stay the same, and the
slice data's stored bytes do not change.
"""

import facts

EXTENSION = 4


def unescaped(nal):
    """A NAL unit's bytes without its emulation-prevention bytes."""
    out, zeros = bytearray(), 0
    for v in nal:
        if zeros >= 2 and v == 3:
            zeros = 0
            continue
        out.append(v)
        zeros = zeros + 1 if v == 0 else 0
    return bytes(out)


def escaped(raw):
    """The same bytes with a 3 put after two zeros wherever a byte of 0 to 3 follows them (7.4.2)."""
    out, zeros = bytearray(), 0
    for v in raw:
        if zeros >= 2 and v <= 3:
            out.append(3)
            zeros = 0
        out.append(v)
        zeros = zeros + 1 if v == 0 else 0
    return bytes(out)


def bits(b, n):
    """The first n bits of b, as a string of 0s and 1s."""
    return "".join(f"{v:08b}" for v in b[:(n + 7) // 8])[:n]


def packed(s):
    return bytes(int(s[k:k + 8], 2) for k in range(0, len(s), 8))


def ue(v):
    """v as an unsigned Exp-Golomb code (9.2)."""
    s = f"{v + 1:b}"
    return "0" * (len(s) - 1) + s


def extended_pps(nal, h):
    """A PPS with its extension flag for slice headers set: one bit, in place."""
    raw = bytearray(unescaped(nal))
    at = h.at("slice_segment_header_extension_present_flag")
    raw[at // 8] |= 0x80 >> at % 8
    return escaped(raw)


def extended_slice(nal, h):
    """A slice with the extension before its header's alignment, its slice data's stored bytes as they were."""
    raw = unescaped(nal)
    head = bits(raw, h.at("alignment_bit_equal_to_one")) + ue(EXTENSION) + "0" * (8 * EXTENSION) + "1"
    head += "0" * (-len(head) % 8)
    # The header's last byte holds its alignment's 1, so no run of zeros crosses into the slice data.
    return escaped(packed(head)) + nal[facts.stored_index(nal, h.end() // 8):]


def extended(b, units):
    """The whole stream, b, with units its traced NAL units."""
    out, after = bytearray(), 0
    for (_, begin, end), h in zip(facts.nal_units(b), units):
        out += b[after:begin]
        nal = b[begin:end]
        kind = h.get("nal_unit_type")
        if kind == facts.PPS:
            nal = extended_pps(nal, h)
        elif kind < 32:
            nal = extended_slice(nal, h)
        out += nal
        after = end
    return bytes(out + b[after:])
