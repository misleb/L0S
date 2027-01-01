# 0097: The player's own text is drawn from the font service

Track: Display · Status: done · Needs: 0019 (met), 0095 (met) · Spec: slideshow.md, programs.md, pi5.md, testing.md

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

- [x] **A strike in the player**: `font` asked for the menu's as the player
  starts, its answer taken as a message whenever it comes, never waited
  for; `font` started by `pi5/show`.
- [x] **The menu** and its refusal line painted from it, or in the letters
  it has now without it.
- [x] **The loading message**, the same way.
- [x] The Pi 5.

## Spec changes

- slideshow.md: what the menu and `Loading` are drawn in, and what they are
  without `font`.
- programs.md: `showoff` as a client of `font`, and the libraries it links.
- pi5.md: what the slideshow's card starts.
- testing.md: the tests above.

## Log

- 2026-12-31: written. `showoff` type checks linked with `render.l0` and
  the toolkit's painting, no name of theirs clashing; nothing else tried.
- 2026-12-31: the strike, the menu and `Loading` (`letters.l0`). The player
  links the toolkit's painting and no widget, the Makefile's `UI_PAINT`.
  Host tests have the sizes at 1080 and 2160 rows and for a 1080 show
  doubled by a 2160 screen, the letters before a strike comes, when none
  does and when it is refused, and the painting. On QEMU a program of the
  player's letters alone, started before `font`, was given the strike at
  80 once `font` served, and painted the menu's titles with as many
  pixels inked as on a Mac, 16,910; it was not kept. The menu itself is
  still to be seen, on a Pi 5.
- 2026-12-31: seen on a Pi 5 at 3840×2160, smoothed: the menu, 1920 wide at
  a line height of 80, was too large and far too wide, and `Loading` twice
  too large. Now the menu is at 60 and half as wide, and `Loading` at 40,
  from a strike of its own; to be seen again.
- 2026-12-31: seen again there, the strikes at 60 and 40 held: both sizes
  right. What is left of the last step is the menu with `font` not started.
- 2026-12-31: on a Pi 5 started without `font` the menu opened in the
  player's own letters and its box moved. Done.
