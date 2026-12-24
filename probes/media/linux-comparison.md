# The decoder's code compared with Linux's driver

For [roadmap 0083](../../roadmap/0083-hevc-decoder.md), 2026-12-23, before
any of the decoder's code moved here. What was compared, what must be
written again before it moves, and, as each part moves, what was.

**Steps 3's and 5's parts are written again**: a test and a comment, then
the buffers' sizes and the order of the writes. The six pure libraries,
`hevc_job.l0`, `hevc_hw.l0` and, since step 6, `hevc_clip.l0` are in
`user/lib/media/`; the decoder's part of `hvs-show` is still in the
project it comes from. The table under "To write again" says
what is owed and at which step.

## The rule

Linux's driver is under the GPL. What the hardware is may be used from it:
its registers, their bits, the layouts it reads and writes, and the order
it needs things in. So may H.265's own tables and names. What the driver's
authors chose or wrote may not: its code, its comments, and its policies,
such as how large to make a buffer, where the hardware would take another.

This is one reader's comparison, Claude's, of both sources side by side.
It is not a lawyer's opinion.

## What was compared

Ours: the decoder's libraries, its part of `hvs-show`, its probe, their
tests and the tools that make their data, as they stood on 2026-12-22.

Linux's: raspberrypi/linux at `5958a31`, the version the hardware's
description was written from.

| Linux's files | What was read |
|---|---|
| `hevc_dec/hevc_d_h265.c`, `hevc_d_h265.h`, `hevc_d_hw.c`, `hevc_d_hw.h`, `hevc_d.h`, `hevc_d_video.h` | all |
| `hevc_dec/hevc_d_video.c` | the formats and buffer sizes; of the rest, V4L2's calls, only the list of functions |
| `hevc_dec/hevc_d.c` | the list of functions: V4L2's and the platform's, which ours has no part like |
| `bcm2712-iommu.c`, `bcm2712-iommu-cache.c` | starting it, and forgetting old entries |
| `vc4_plane.c`, `vc4_regs.h` | columns of 128 bytes |

Three ways:

- Each of ours read beside the part of Linux's that does the same work.
- A search for any five words in a row that both have, comments and
  names included. In the decoder's files two were found, and neither is
  Linux's: the name of a firmware request, and one of H.265's names.
- A search for names both have. One is Linux's own, `PROB_BACKUP`, in a
  comment.

## To write again

| What | Where it is | Why | Step | Written again |
|---|---|---|---|---|
| How large the bitstream's buffer is | `hevc_job.l0`, and again in `hevc_clip.l0` | Linux's `bit_buf_size`: the same fractions of the picture and the same two limits. The hardware asks for none of them. A record gives each slice's length, so the largest can size it. | 5 | Yes: the longest slice data in the clip's record, and 64 bytes. `hevc_clip.l0` works out no size of it. |
| Rounding a size up to a power of two or half as much again | the same two files | Linux's `hevc_d_round_up_size`, worked out another way but giving the same sizes. Nothing in the hardware needs it. | 5 | Yes: nothing is rounded but to whole columns and rows of 8. |
| The least size of the two work buffers | `hevc_job.l0` | The picture's area, and a quarter of it, are where Linux starts. Ours are then four times that, which is our own. To be given a reason of their own, and to be no smaller until 0083's open question about them is settled. | 5 | Yes: twice what the coefficients take written out, and twice 24 bytes for each smallest prediction unit. A test checks that neither is smaller than before at any size. |
| The order phase 2's registers are written in | `hevc_hw.l0`, and what goes by it in `hevc_job.l0`, the probe and the tests | The same 79 writes in the order of Linux's `phase2_claimed`. Linux's own header says the order does not matter, but for the last, which starts the phase. By address, say. | 5 | Yes: by address, the last still last. |
| The same for phase 1's four buffer registers | `hevc_job.l0`, the probe | Linux's order in `phase1_claimed`. Short, but as free. The last write, which starts the phase, stays last. | 5 | Yes: how many commands, the coefficients, the units, then the list. |
| A test that works out a CABAC byte "as the Linux driver works it out" | `hevc_cabac_test.l0` | It restates the arithmetic of Linux's `write_prob`. The code it tests follows H.265 9.3.2.2 and is not in question. Known values, or the standard's formula written apart, do instead. | 3 | Yes: each byte is read back as the state it stands for, and compared with H.265 9.3.2.2's, worked out by division. |
| The name `PROB_BACKUP` | a comment in `hevc_list.l0` | Linux's name for a value. Say what the write does. | 3 | Yes: the comment says what the write does. |

`hevc_clip.l0`'s sizes were listed for step 3 as well. It moved with the
protocol, at step 6, without them: it asks `hevc_job.l0` how large the
coefficients are, and leaves the rest to the driver.

The order of writes and the buffers' sizes are what a board run
checks, so both are new to the Pi 5 when they move: the pattern clip is
decoded again after, with `hevc-check`. It was, on 2026-12-24, and every
frame was right.

## File by file

| Ours | Linux's | Found |
|---|---|---|
| `hevc_cabac.l0` | `prob_init`, `write_prob` | All 462 values are equal, as they should be: they are H.265's tables, in the order the hardware takes them. Ours are laid out by syntax element, and the arithmetic is the standard's, not Linux's. Its own. |
| `hevc_setup.l0` | `new_slice_segment`, `mk_config2`, `try_ctrl_sps`, `try_ctrl_pps` | The same bits in the same registers. The checks are from H.265's own ranges. Its own. |
| `hevc_list.l0` | `write_bitstream`, `write_prob`, `program_slicecmds`, `pre_slice_decode`, `new_slice_segment`, `new_entry_point`, `write_slice` | The nearest of all: see "The command list's order". The code is unlike: a list built from a record, with no state. |
| `hevc_sched.l0` | `hevc_d_hw.c`'s claims and threads | Unlike. Ours is one pure state machine. Three sets of buffers, as Linux has: one in each phase and one between. Its own. |
| `hevc_record.l0`, `hevc_hold.l0` | none | Nothing of the kind in Linux's. Their own. |
| `hevc_clip.l0` | none | Its own. The sizes it had are gone. |
| `hevc_job.l0` | `hevc_d_h265_start`, `phase1_claimed`, `phase2_claimed`, `find_slot` | The sizes and orders above. A row's bytes rounded down to 64, and the output's columns, are the hardware's. Its checks of every address before a start are its own. |
| `hevc_hw.l0` | `hevc_d_hw.c`, `hevc_d_hw.h`, `bcm2712-iommu.c` | Addresses, bits and register offsets, which are facts. The clock is asked of the firmware directly, where Linux goes through its clock framework. The phase 2 order above. For the IOMMU see below. |
| `hvs-show`'s `decoder.l0` | `phase1_thread`, `check_status` | The same status bits read. Linux grows a full buffer and tries again; ours fails the frame. Its own. |
| `hvs-show`'s `clips.l0` | none | Its own. |
| the probe | the same as the libraries it drives | Its own state machines and log. It clears the interrupt twice as it starts, as Linux does, which is harmless and may be the hardware's need. |
| the tests' lists and clips | none | The lists are from a program written apart from the hardware's description, the clips from a pattern a program draws. No one's film. |

## What is alike and may stay

**The command list's order.** Phase 1 runs a list of register writes. For
one slice and no tiles, ours come in the order Linux's do. The hardware
runs them as they come, and some of the order is plainly needed: the
stream stopped before it is started, the CABAC table written before it is
kept, the last CTB named at the end. Whether all of it is needed is not
known: there is no data sheet, and this is the only order seen to work.
It is taken as how the hardware is driven, and kept.

**Spare reference slots.** The decoder has 16, and each must name memory
it may read. Linux fills an empty one with the nearest picture; ours with
the first reference, or with the frame itself. The need is the hardware's
and the choice is ours.

**Starting the IOMMU.** The order of its registers is
`bcm2712-iommu.c`'s. L0S already has it so for the display's IOMMU, in
`user/sbin/hvs/iommu.l0` and `bringup.l0`. The decoder's is a second copy
of the same, so nothing new comes in with it. When it moves, the helpers
that are the same should be shared, as long as `hvs` stays the same bytes.

**The registers' names** are those Linux gives them, there being no
others.

## Columns, for step 4

The register's fields, where a column's bytes are, and how many fetches a
row takes are the hardware's, and ours says them in its own form. How the
HVS's prefetch memory is sized for them follows Linux's sum, as L0S's
rows already do. L0S's `nv12.l0` has changed since the column code was
written, so that code was written again to fit it, with tests whose bytes
and fetches were counted from a buffer laid out in Python. One comment in
the earlier code, on a plane's alpha, quoted a sentence of Linux's: it did
not come.
