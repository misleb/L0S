# 0079: One display driver for the Pi 5: the desktop and shows

Track: Display · Status: idea · Needs: 0078 · Spec: display.md, slideshow.md, programs.md, pi5.md

## Why

0078 brings `hvs-show`, which places, fades and scales, beside `hvs`,
which draws the desktop. One device then has two front ends, each with
its own account of buffers and releases, and going from the desktop to a
show takes a restart. The aim is one.

It changes how the desktop is drawn, so L0S's maintainer leads it.

What is known to differ:

- `hvs` leaves out the pieces that do not fit and shows the rest; a stack
  is shown whole or refused.
- `hvs` works out what is hidden for opaque layers, and a stack's layers
  may be seen through.
- `hvs` has the pointer, rounded corners, `capture` and the wallpaper,
  which `hvs-show` refuses or has not.
- Two faults that 0078's step 2 mends for `hvs-show` alone are still in
  `hvs`: a list seen taken late is dated a refresh late, and in the
  fallback the firmware's second list is written over whether or not the
  channel was seen on the first.

## Done when

- One driver serves the desktop and `showoff` on a Pi 5, and a show opens
  from the desktop and goes back to it with no restart.
- The desktop at 1920×1080 and 3840×2160 is as it was, seen on a board.

## Steps

To be written, by the maintainer or with them.

## Spec changes

- display.md, programs.md: one driver, and what it serves.
- slideshow.md: the player started from the desktop.
- pi5.md: the `pi5/show` profile gone, if nothing else needs it.

## Log

- 2026-12-23: written with 0078, which leaves this to be done.
