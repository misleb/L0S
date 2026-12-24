# 0081: A zoom moves by parts of a pixel

Track: Display · Status: idea · Needs: 0074 (met), 0078 (met) · Spec: display.md, slideshow.md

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
