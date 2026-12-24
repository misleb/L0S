# 0083: H.265 clips decoded on the Pi 5, for the display to show

Track: Display · Status: done · Needs: 0073 (met), 0078 (met), probes/media/REQUEST-pi5-hevc.md (met) · Spec: display.md, programs.md, pi5.md, testing.md

## Why

A slideshow has short clips beside its photographs. The Pi 5's decoder
writes frames of NV12 in columns 128 bytes wide, which the HVS can show
where they lie. The decoder is to be part of `hvs-show`, since a frame's
buffer is the decoder's until it is decoded and the HVS's until it has
left the screen, and one program then knows both.

The project the slideshow player came from has this written: some 3,300
lines of libraries for the decoder, 1,900 more in `hvs-show`, the
protocol's requests, and their tests. A pattern clip's 12 frames came
out of a Pi 5 as `ffmpeg` decodes them, in every sample. What moves here
is that, a part at a time.

**L0 gives a program no way to the decoder today.** Its registers, its
interrupt control and the IOMMU in front of it are no regions, and its
interrupt is not one L0 gives.
[REQUEST-pi5-hevc.md](../probes/media/REQUEST-pi5-hevc.md) asks L0 for
them, and the change is L0's, in its own repository. The steps before the
decoder's device code do not need it.

**Where it came from is checked first.** The decoder has no public data
sheet. What its registers mean was learned by reading Raspberry Pi's
Linux driver, `drivers/media/platform/raspberrypi/hevc_dec/`, which is
under the GPL. Facts about hardware may be used; that driver's code may
not. So nothing moves until each part has been compared with it, and what
follows it too closely has been written again.
[linux-comparison.md](../probes/media/linux-comparison.md) is the record:
most is its own, and it lists what is to be written again, and at which
step.

The decoder takes little on purpose: 8 bits, 4:2:0, blocks of 64, one
slice a frame, I and P frames, and no tiles, wavefronts, scaling lists,
PCM, asymmetric partitions, temporal motion prediction or weighted
prediction. A clip is made that way beforehand. Any other is refused as
it is opened.

## Done when

- A record of the comparison with Linux's driver says, file by file,
  what was compared and what was rewritten.
- The pattern clip decodes on a Pi 5 with every sample as `ffmpeg` gives
  it, and plays through `hvs-show` with its frames in order, none torn
  and none blank.
- Every pure part is tested on the host against values that share none of
  its code, and the bench runs whole clips.
- `info` lists `clip` only where a decoder came up; `virtio-gpu` and
  `hvs` list and serve nothing new, and `hvs.img` is the same bytes.
- What stands under Open below is settled, or is a Limit in the spec.

## Steps

- [x] The request to L0, for three regions and an interrupt, with
  `want.l0`, which opens the three and says how many it was given.
- [x] The comparison with Linux's driver, before any code moves.
- [x] The pure parts, as libraries: a clip's record read and checked, its
  settings as register words, a frame's command list, the scheduler of
  the decoder's two phases, and who holds each buffer. With them two
  small pattern clips, made by a program, as test data. What the
  comparison lists for this step is written again first. The clips one
  client has open, `hevc_clip.l0`, are pure too, but answer the
  protocol's requests and ask the decoder's sizes, so they come with
  those.
- [x] `hvs-show` shows NV12 in columns: the ability `columns` and its
  request.
- [x] The decoder's device code, and a program to try it on a board that
  compares the pattern clip's frames. What the comparison lists for this
  step is written again first.
- [x] The ability `clip` and its requests in the display protocol: a clip
  opened, a frame queued, a clip closed, and the notice of what is done.
- [x] `hvs-show` serves them, with the bench.
- [x] A Pi 5 plays the pattern clip, and clips of several sizes one after
  another.

## Open

Both are Limits in the spec now.

- **The decoder's work buffers** are at least four times the size first
  tried, at which every frame of some clips failed. Each row of coding
  tree blocks has an equal share, so one busy row can overflow its own
  with the rest empty. How large they must be is not known.
  `hevc-check` says how much of its share the fullest row of each frame
  wrote. Of seven clips up to 1920 by 1080 and 38 Mb/s, the most was 22%
  of the coefficients' and 15% of the prediction units', so half the size
  would have left each more than twice what it used; a busier clip may
  need more. At 1920 by 1080 a set is some 15 MB, and playing takes
  three.
- **A Pi 5 stopped twice at one clip of 1440×1080**, and not in the runs
  of 2026-12-22. Those never replaced the pool of picture buffers, which
  is one suspect: a show that starts with a small clip would try it.
  `hvs-show`'s pool now has room for 1920 by 1080 from the first clip, so
  only a clip larger than that replaces it.
  `hevc-check` decoded four clips of 1440 by 1080 with no stop, but it
  neither shows a picture nor replaces a pool. `hvs-show` then played
  the four, seven times in all, after smaller clips and each other, with
  no stop. Why it stopped is not known, nor has a board replaced a pool.

## Spec changes

All moved: display.md, programs.md, pi5.md and testing.md.

## Not here

- Sound with a clip.
- Clips scaled or panned, 10-bit color, and any other format.
- `hvs`, the desktop's driver
  ([0079](0079-one-pi5-display-driver.md)).

## Log

- 2026-12-23: written, and the request to L0. None of the three opens yet.
- 2026-12-23: the comparison with Linux's driver. Nothing has moved, so
  nothing is written again yet.
- 2026-12-23: the pure parts moved: `user/lib/media`'s six libraries,
  their tests and the two clips, with `tools/hevc-testdata`, which makes
  the clips. The test and the comment the comparison listed are written
  again. No program links them yet.
- 2026-12-23: `hvs-show` shows NV12 in columns, at its own size: the
  ability `columns`, and `nv12col`. Host tests alone; the board's turn is
  the last step's. `hvs` builds to the same bytes.
- 2026-12-23: the decoder's device code, `hevc_job.l0` and `hevc_hw.l0`,
  and `hevc-check`, which decodes a clip and compares every picture with
  `ffmpeg`'s. The buffers' sizes and the order of the writes are written
  again. Host tests alone: it has not run on a board, which needs the L0
  that gives the decoder's regions.
- 2026-12-24: `hevc-check` on a Pi 5, with L0 at `3050d5b` for the
  kernel: the decoder started, at 910 MHz, and all 12 frames of the
  pattern clip were right, six runs of six, `hvs-show` and `showoff`
  running beside it. Each phase took 0.02 to 0.14 ms. The fullest rows
  wrote 8064 of 73728 bytes of coefficients and 1984 of 18432 of
  prediction units, too small a clip to size the work buffers by.
- 2026-12-24: the display protocol's clips: `clipopen`, `clipframe`,
  `clipclose` and the notice `clp`, the client's side in `display.l0`, and
  for a driver `display_clip.l0`, which reads them, and `hevc_clip.l0`,
  which keeps the clips. That is written again, at half its length, and
  asks `hevc_job.l0` for sizes. A clip is known by its client and its
  number both, as two clients may each have a clip 1. No driver lists
  `clip` or links these yet; host tests alone.
- 2026-12-24: `hevc-check` on a Pi 5 with seven clips of a camera's, read
  from the card's volume: 608, 816, 1440 (four) and 1920 by 1080, 4 to
  24 MB each. All 847 frames were right, in each of two runs, the second
  in the opposite order. The slowest frame's two phases took 18 ms
  together in the first run, and nine in ten under 6; the clips are 30
  frames a second. The fullest rows wrote 22% of their share of the
  coefficients and 15% of the prediction units.
- 2026-12-24: `hvs-show` serves clips, in four files of its own written
  again over the libraries, some 860 lines for the 1,600 there were: the
  requests and what the decoder is told, a picture on the screen, the
  pool, and the decoder with the bench that stands in for it. It lists
  `clip` where the decoder came up. Host tests alone; `hvs` builds to the
  same bytes.
- 2026-12-24: `playclip`, which plays clips one after another through the
  display protocol, and a Pi 5 playing with it: the pattern clip; the
  seven of a camera's; then six of the eight in another order. All 1,484 frames were shown, none
  late, with no more than 16.6 ms between two refreshes, and they looked
  right to the person watching. The pool took 96 ms, once.
