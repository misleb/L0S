# 0079: One display driver for the Pi 5: the desktop and shows

Track: Display · Status: idea · Needs: 0078 (met) · Spec: display.md, slideshow.md, programs.md, pi5.md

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
- `hvs-show` plans line memory clear of every list that may still be read,
  by `units.l0`'s `clear_got`, `clear_kept` and `clear_taken_over`, which
  stand in for `pieces.l0`'s `upm_got`, `upm_kept` and `upm_taken_over`:
  those plan beside one list.
- It tells a release by the pages a buffer was shown over (`owed.l0`),
  where `hvs` goes by the ID alone (`pending.l0`'s `rel`).
- It watches its clients and gives up what they shared when they exit
  (`clients.l0`), gives back the pages of a buffer it refuses, and refuses
  one it cannot clean out of the caches; `hvs` does none of these.
- It reads `background` and `nv12` in a file of its own, `asked.l0`, which
  belongs in `display_server.l0`: linked there, its texts alone moved the
  places of `hvs`'s, and so its bytes.
- It gives numbered stacks their tickets in a file of its own,
  `tickets.l0`, beside `shown.l0`, whose changes have no place for one,
  and refuses another client's screen while a ticket is on its way.
- It has a black first frame, where `hvs` shows the wallpaper.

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
