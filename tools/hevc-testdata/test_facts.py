"""test_facts.py -- tests of facts.py and extend.py on bytes and numbers worked out by hand."""

import unittest

import extend
import facts


def fields(**kw):
    f = facts.Fields()
    f.all = [(k, 0, 1, v) for k, v in kw.items()]
    return f


class Bytes(unittest.TestCase):
    def test_nal_units(self):
        # A four-byte start code, then a three-byte one; the zero after 8 is the four-byte code's that follows it.
        b = bytes([0, 0, 0, 1, 7, 8, 0, 0, 1, 9, 0, 0, 0, 1, 5])
        self.assertEqual(facts.nal_units(b), [(0, 4, 6), (6, 9, 10), (10, 14, 15)])

    def test_trailing_zeros_are_no_nal_units(self):
        self.assertEqual(facts.nal_units(bytes([0, 0, 1, 7, 0, 0, 0])), [(0, 3, 4)])

    def test_stored_index(self):
        # Without its 3, the unit is 1 0 0 1 9: byte 3 is stored at 4, and byte 4 at 5.
        nal = bytes([1, 0, 0, 3, 1, 9])
        self.assertEqual([facts.stored_index(nal, k) for k in range(5)], [0, 1, 2, 4, 5])

    def test_a_plain_three_stays(self):
        self.assertEqual(facts.stored_index(bytes([1, 0, 3, 9]), 3), 3)

    def test_escaping(self):
        # Four zeros and a 1: a 3 goes in after each two zeros that a byte of 0 to 3 follows.
        self.assertEqual(extend.escaped(bytes([0, 0, 0, 0, 1])), bytes([0, 0, 3, 0, 0, 3, 1]))
        self.assertEqual(extend.unescaped(bytes([0, 0, 3, 0, 0, 3, 1])), bytes([0, 0, 0, 0, 1]))

    def test_exp_golomb(self):
        self.assertEqual([extend.ue(v) for v in (0, 1, 4)], ["1", "010", "00101"])


class Derived(unittest.TestCase):
    def test_order_count_wraps(self):
        # 4 bits of low part: 15 then 1 is 17, and 17 then 15 is 15 again.
        self.assertEqual(facts.order_count(1, 4, 15, False), 17)
        self.assertEqual(facts.order_count(15, 4, 17, False), 15)

    def test_order_count_half_way(self):
        # 8 back is a wrap; 8 ahead is not a step back (8.3.1: >= one way, > the other).
        self.assertEqual(facts.order_count(0, 4, 8, False), 16)
        self.assertEqual(facts.order_count(8, 4, 16, False), 24)

    def test_order_count_of_an_idr(self):
        self.assertEqual(facts.order_count(0, 4, 99, True), 0)

    def test_list0(self):
        self.assertEqual(facts.list0([7, 5], 2), [7, 5])
        self.assertEqual(facts.list0([7, 5], 3), [7, 5, 7])
        self.assertRaises(facts.Wrong, facts.list0, [], 1)

    def test_earlier_set(self):
        # Distances are each less one, from the one before: 1, then 1 + 3. The second is held, not used.
        h = fields(**{"short_term_ref_pic_set_sps_flag": 0, "num_negative_pics": 2, "num_positive_pics": 0, "delta_poc_s0_minus1[0]": 0,
                      "used_by_curr_pic_s0_flag[0]": 1, "delta_poc_s0_minus1[1]": 2, "used_by_curr_pic_s0_flag[1]": 0})
        sps = fields(num_short_term_ref_pic_sets=0, long_term_ref_pics_present_flag=0)
        self.assertEqual(facts.earlier_set(h, sps), [(1, True), (4, False)])

    def test_a_set_from_the_sps_is_refused(self):
        self.assertRaises(facts.Wrong, facts.earlier_set, fields(short_term_ref_pic_set_sps_flag=1), fields())


class Slots(unittest.TestCase):
    def test_lowest_free(self):
        # 2 holds 0 and 1; 3 holds only 2, so it takes slot 0, and 2 stays in its own; an IDR empties them all.
        frames = facts.slotted([{"nal": n, "poc": p, "held": h, "refs": r} for n, p, h, r in (
            (20, 0, [], []), (1, 1, [0], [0]), (1, 2, [1, 0], [1, 0]), (1, 3, [2], [2]), (20, 0, [], []))])
        self.assertEqual([(f["slot"], f["slots"]) for f in frames], [(0, []), (1, [0]), (2, [1, 0]), (0, [2]), (0, [])])

    def test_a_reference_gone_is_refused(self):
        self.assertRaises(facts.Wrong, facts.slotted, [{"nal": 1, "poc": 5, "held": [], "refs": [4]}])


class Traced(unittest.TestCase):
    def test_lines(self):
        text = "\n".join("[trace_headers @ 0x1] " + s for s in (
            "Extradata", "0           forbidden_zero_bit       0 = 0", "Packet: 9 bytes", "Slice Segment Header",
            "0           forbidden_zero_bit       0 = 0", "47          slice_qp_delta      0001001 = -4"))
        units = facts.traced(text)
        self.assertEqual([u.all for u in units], [[("forbidden_zero_bit", 0, 1, 0), ("slice_qp_delta", 47, 7, -4)]])
        self.assertEqual(units[0].end(), 54)


if __name__ == "__main__":
    unittest.main()
