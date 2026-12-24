# 0081: A zoom moves by parts of a pixel

Track: Display · Status: done · Needs: 0074 (met), 0078 (met) · Spec: display.md, slideshow.md, testing.md

## Why

`showoff` moves a zoom's edges by whole pixels of the photograph
([slideshow.md](../spec/slideshow.md)), while a pan moves by 64ths. A slow
zoom so has nothing new to show at some refreshes: on a Pi 5 one that
widens by 320 pixels in 9 s showed 297 frames of 540
([0078](0078-hvs-stacks.md)'s log). As each edge is rounded on its own,
one that also drifts across the photograph can change its scale by a
little back and forth, and moves its detail unevenly. Of seven such zooms on a Pi 5, the two of
landscapes seemed to shimmer slightly. Worked out from their edges, the
rounding moves the middle of one of them by up to 0.6 of a screen pixel
from a frame to the next, and its left edge by up to 0.9, off where the
zoom should be. That this is the whole of the shimmer is not known: a
photograph shown smaller than it is can shimmer by itself.

A layer's offsets, `fx` and `fy`, say where within a pixel its part
starts, but its size is in whole pixels, so parts of a pixel at the far
edges cannot be asked for.

## Done when

- A zoom's four edges move by parts of a pixel where the display can, and
  it has a new frame at each refresh, shown by the player's report on a
  Pi 5.
- A display that cannot is asked for whole pixels, as now, by host tests.

## Steps

- [x] **A part's size in 64ths**: the ability `zoom` and its requests
  `stackzoom` and `stackzoomdone` in `display.l0`, `hvs-show` serving
  them, and `showoff` keeping a zoom's edges in 64ths where they are
  listed. `virtio-gpu` and `hvs` list nothing new and are asked nothing
  new.
- [x] **A run on a Pi 5**, by eye and by the player's report.

## Spec changes

- display.md: the ability `zoom`, `stackzoom` and `stackzoomdone`, and what
  `hvs-show` does with them.
- slideshow.md: how zooms move, and when by whole pixels.
- testing.md: the zooms by 64ths among `hvs-show`'s cases.

## Log

- 2026-12-23: step 1 is in, with host tests: a 9 s zoom of 320 pixels has a
  new frame at each of its 540 refreshes. A zoom within the display's limits
  by whole pixels can be past them by 64ths, and a refusal ends the show, so
  such a one goes by whole pixels.
  A review found that at 4K a zoom starting at its own size could find no
  line buffer at its next step in a fade: every filtered photograph now has
  one amount throughout.
- 2026-12-23: step 2 ran on a Pi 5 (D0, 1920×1080): the seven zooms that
  had seemed to shimmer, by 64ths, no longer did. Of the first six, four had
  a new frame at each of their 540 refreshes and two missed one; the
  player's line for the seventh did not reach the serial line. Seven fades,
  231 frames, missed none, and nothing was refused. None was seen pushed while
  it zoomed by 64ths; host tests check where such a cut falls.
