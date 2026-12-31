# 0097: The player's own text is drawn from the font service

Track: Display · Status: ready · Needs: 0019 (met), 0095 (met) · Spec: slideshow.md, programs.md, pi5.md, testing.md

## Why

`showoff` draws two texts itself: its menu, with the line under it that says
why a choice was refused, and `Loading`. Both are `menutext.l0`'s letters,
5 by 7 squares made larger, which look coarse on a large screen and unlike
the rest of L0S.

The font service, `font`, has Source Sans 3 and Source Code Pro smoothed,
at line heights from 8 to 128. It needs no `wm`: it reads `/etc/fonts` and
shares its strikes with whoever asks (the e2e case `fonts` runs it with
neither `wm` nor a display). The toolkit's painting (`paint.l0`) draws text
from those strikes into any 32-bit buffer, and rounded rectangles, rings
and icons too; it is code a program links, and needs no `wm` either.
`showoff` type checks linked with it.

A show's captions are not part of this. They stay pictures the show
brings, so that whoever made the show decides how they look.

## Done when

- The menu's choices and its refusal line are in Source Sans 3, smoothed,
  at a height that suits the screen's, 1080 rows or 2160; and then so is
  `Loading`.
- The player never waits for `font`. With no `font`, one that has not
  answered, or a strike refused, both texts are in the letters they have
  now, and every key does what it does now. The menu is the way back to
  the other system, so it hangs on no other program.
- It is the same from the desktop and with no `wm`.
- A show loses no frame to it: text is painted before it is needed or
  while the show stands still.
- The Pi 5's slideshow (`pi5/show`) starts `font`.
- Host tests cover the text's size and place, the letters used when there
  is no strike, and an answer that comes late. QEMU's display serves no
  `stack`, so what is seen is seen on a Pi 5.
- On a Pi 5 at 3840×2160 the menu and `Loading` are seen smoothed, and the
  menu again with `font` not started.

## Steps

- [ ] **A strike in the player**: `font` asked for the menu's as the player
  starts, its answer taken as a message whenever it comes, never waited
  for; `font` started by `pi5/show`.
- [ ] **The menu** and its refusal line painted from it, or in the letters
  it has now without it.
- [ ] **The loading message**, the same way.
- [ ] The Pi 5.

## Spec changes

- slideshow.md: what the menu and `Loading` are drawn in, and what they are
  without `font`.
- programs.md: `showoff` as a client of `font`, and the libraries it links.
- pi5.md: what the slideshow's card starts.
- testing.md: the tests above.

## Log

- 2026-12-31: written. `showoff` type checks linked with `render.l0` and
  the toolkit's painting, no name of theirs clashing; nothing else tried.
