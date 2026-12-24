"""cabac.py -- CABAC initialization (H.265 9.3.2.2) in the hardware's order, for oracle.py.

The values are H.265's tables, taken from HM-16.18, tag commit cad50b5f, ContextTables.h.
Rows below are in H.265 initType order (I, P, B). HM lists them B, P, I.
"""
CNU = 154
LAST = (
    (110, 110, 124, 125, 140, 153, 125, 127, 140, 109, 111, 143, 127, 111, 79, 108, 123, 63),
    (125, 110, 94, 110, 95, 79, 125, 111, 110, 78, 110, 111, 111, 95, 94, 108, 123, 108),
    (125, 110, 124, 110, 95, 94, 125, 111, 111, 79, 125, 126, 111, 111, 79, 108, 123, 93),
)
# Each row has 27 luma and 15 chroma values. Drop HM's extra context
# at the end of each component's separate block.
SIGNIFICANCE = (
    (111, 111, 125, 110, 110, 94, 124, 108, 124, 107, 125, 141, 179, 153,
     125, 107, 125, 141, 179, 153, 125, 107, 125, 141, 179, 153, 125,
     140, 139, 182, 182, 152, 136, 152, 136, 153, 136, 139, 111, 136, 139, 111),
    (155, 154, 139, 153, 139, 123, 123, 63, 153, 166, 183, 140, 136, 153,
     154, 166, 183, 140, 136, 153, 154, 166, 183, 140, 136, 153, 154,
     170, 153, 123, 123, 107, 121, 107, 121, 167, 151, 183, 140, 151, 183, 140),
    (170, 154, 139, 153, 139, 123, 123, 63, 124, 166, 183, 140, 136, 153,
     154, 166, 183, 140, 136, 153, 154, 166, 183, 140, 136, 153, 154,
     170, 153, 138, 138, 122, 121, 122, 121, 167, 151, 183, 140, 151, 183, 140),
)
BLOCKS = (
    ((153,), (153,), (153,)),  # SAO merge, position 0
    ((200,), (185,), (160,)),  # SAO type
    ((139, 141, 157), (107, 139, 126), (107, 139, 126)),  # Split CU
    ((CNU,) * 3, (197, 185, 201), (197, 185, 201)),  # Skip CU
    ((154,),) * 3,  # CU QP delta, first bin
    ((CNU,), (149,), (134,)),  # Prediction mode
    ((184, CNU, CNU, CNU), (154, 139, 154, 154), (154, 139, 154, 154)),
    ((184,), (154,), (183,)),  # Previous intra luma mode
    ((63,), (152,), (152,)),  # Intra chroma mode
    ((CNU,), (110,), (154,)),  # Merge flag
    ((CNU,), (122,), (137,)),  # Merge index
    ((CNU,) * 5, (95, 79, 63, 31, 31), (95, 79, 63, 31, 31)),
    ((CNU, CNU), (153, 153), (153, 153)),  # Reference index
    ((CNU,), (168,), (168,)),  # MVP
    ((CNU, CNU), (140, 198), (169, 198)),  # MVD greater than 0 and 1
    ((CNU,), (79,), (79,)),  # Root CBF
    ((153, 138, 138), (124, 138, 94), (224, 167, 122)),  # Split transform
    ((111, 141), (153, 111), (153, 111)),  # Luma CBF
    ((94, 138, 182, 154, 154), (149, 107, 167, 154, 154), (149, 92, 167, 154, 154)),
    ((154,),) * 3,  # Position 39. Both candidate contexts have this value.
    (  # Coefficient level greater than 1. Each row is 16 luma + 8 chroma.
        (140, 92, 137, 138, 140, 152, 138, 139, 153, 74, 149, 92, 139, 107, 122, 152,
         140, 179, 166, 182, 140, 227, 122, 197),
        (154, 196, 196, 167, 154, 152, 167, 182, 182, 134, 149, 136, 153, 121, 136, 137,
         169, 194, 166, 167, 154, 167, 137, 182),
        (154, 196, 167, 167, 154, 152, 167, 182, 182, 134, 149, 136, 153, 121, 136, 122,
         169, 208, 166, 167, 154, 152, 167, 182),
    ),
    LAST,  # Last significant coefficient X
    LAST,  # Last significant coefficient Y
    ((91, 171, 134, 141), (121, 140, 61, 154), (121, 140, 61, 154)),  # Subblock
    ((138, 153, 136, 167, 152, 152), (107, 167, 91, 122, 107, 167),
     (107, 167, 91, 107, 107, 167)),  # Coefficient level greater than 2
    ((139, 139),) * 3,  # Transform skip
    SIGNIFICANCE,
)


def state_byte(init_value, qp):
    slope, offset = divmod(init_value, 16)
    m = 5 * slope - 45
    n = 8 * offset - 16
    state = min(126, max(1, ((m * qp) >> 4) + n))
    if state >= 64:
        return 2 * (state - 64) + 1
    return 2 * (63 - state)


def words(init_type, qp):
    contexts = [value for block in BLOCKS for value in block[init_type]]
    assert len(contexts) == 154
    states = bytes(state_byte(value, qp) for value in contexts) + b"\0\0"
    return [int.from_bytes(states[i:i + 4], "little") for i in range(0, 156, 4)]
