# 0073: The display protocol says what a driver can do, and places, fades and scales

Track: Display · Status: done · Needs: – · Spec: display.md, programs.md

## Why

`layers` puts whole buffers at whole pixels, opaque. A program that
shows photographs full screen needs more: a picture faded over the one
before, a caption whose edges are seen through, a photograph shown at
another size or moved by less than a pixel, and photographs kept as
NV12, at 1.5 bytes a pixel. It also has to know whether the driver can
do these, since `virtio-gpu` cannot and a Pi 5's HVS can.

This goal is the protocol's client side only, `display.l0`. No driver
serves the new requests yet, and `wm` asks none of them. The slideshow
player (0074) is their first user: it asks `info` what the driver can
do, and on a driver that lists nothing it shows its slides by `layers`.
A driver for the Pi 5 that serves them is a goal of its own, to come.

[0007](0007-viewports-subsurfaces.md) wants a layer to show a source
rectangle of its buffer. A stack's layers each name one, so this gives
0007 a request to use, and nothing more: no driver of the desktop's
serves it, and subsurfaces and a shared title bar buffer stay 0007's.

## Done when

- `display.l0` reads what a driver lists after `info`'s scale, and asks
  for a stack, a fine stack, a numbered stack, a buffer with alpha, a
  background color and an NV12 buffer, each tested on the host.
- `virtio-gpu`, as it is, refuses `nv12`, and its `info` is unchanged,
  shown by a test of its own.
- Nothing there before changes: `display.l0` only gains names, none of
  them one of `wm`'s, the only program that links it, and no test's
  expected output or pinned pixel is touched.
- `make check` passes with no new copy warning and nothing added to
  `undocumented.txt`, and `make test` and `make e2e` pass.

## Steps

- [x] **Abilities**: `Abilities`, `abilities_of`, `can_do` and
  `display_abilities`, reading `hz MHZ` and `can WORD ...`. `info_of`
  reads the longer reply as it read the shorter.
- [x] **Stacks**: `stack` and `stackfine` by `display_stack` and
  `display_stack_fine`; the numbered `stackdone` and `stackfinedone`,
  their ticket and the `stk` notice.
- [x] **Buffers and the ground**: `premult`, `nv12` and `background`,
  and `virtio-gpu`'s test that it refuses `nv12`.

## Spec changes

- display.md: a section, "Placing, fading and scaling": the abilities
  and the requests each stands for, the numbers each request takes and
  what a driver must refuse, and the notice. Its Limits: no driver lists
  any of these, and no program asks for them. 0074 takes out the second.
  (By step.)
- programs.md: `display.l0`'s row names them. (Step 1.)

## Log

- 2026-12-23: written. The code exists and has run on a Pi 5 with a
  driver that serves it; what moves here is the part the player calls.
  Requests for video (128-byte columns, clips) are left for the goal
  that brings a decoder.
- 2026-12-23: the three steps in, in one change. Opacities from a
  client's own range (`opacity_in`), which the second step named, are
  left out: the player counts them 0 to 4095 itself, and nothing else
  asks. The player builds over this `display.l0` unchanged, and `wm`,
  the only program here that links it, builds to the same bytes as
  before. Every suite but `make test-virt` was run on a Mac: what failed
  there is what 0072 found of `main` there, three of the API proxy's
  tests, `agent_build`, `ssh` and `gpu-screen` always, and `args`,
  `kill` and `virtio-gpu` now and then.
