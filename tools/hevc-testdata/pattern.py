"""pattern.py -- the clips' pictures: a synthetic test pattern, computed, never footage.

Two scenes of moving shapes. `cut` is the frame the second scene starts at. A block of fixed texture is hidden and
shown again, so the encoder has a reason to refer further back than the frame before.
"""


def frame(k, width, height, cut):
    """Frame k as planar 4:2:0, full range."""
    second = k >= cut
    luma = bytearray()
    for y in range(height):
        for x in range(width):
            if second:
                v = 40 + (x * 3 + y * 2) % 150 + (30 if ((x + 2 * k) // 12 + y // 12) % 2 else 0)
            else:
                v = 200 - (x + 2 * y) % 140 + (35 if (x // 10 + (y + k) // 10) % 2 else 0)
            # The texture, in view on two frames of three.
            if k % 3 != 1 and 48 <= x < 96 and 24 <= y < 72:
                v = 60 + ((x * 7) ^ (y * 13)) % 128
            # A square that moves 5 right and 3 down a frame.
            if 0 <= x - (8 + 5 * k) % (width - 16) < 16 and 0 <= y - (6 + 3 * k) % (height - 16) < 16:
                v = 235
            luma.append(min(255, v))
    cw, ch = width // 2, height // 2
    cb = bytes((90 + (x + k) % 70) if second else (170 - (y + k) % 70) for y in range(ch) for x in range(cw))
    cr = bytes((160 - (y * 2) % 60) if second else (100 + (x * 2) % 60) for y in range(ch) for x in range(cw))
    return bytes(luma) + cb + cr


def clip(frames, width, height, cut):
    return b"".join(frame(k, width, height, cut) for k in range(frames))
