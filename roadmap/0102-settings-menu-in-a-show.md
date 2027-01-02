# 0102: A settings menu in a show, and settings that are kept

Track: Display · Status: done · Needs: 0098 (met) · Spec: slideshow.md, programs.md, pi5.md, testing.md

## Why

[0098](0098-settings-while-a-show-plays.md) gave each setting a number key
and a list that says what each is. A key can only turn a thing over or go a
step, so transitions are the show's or none, a slide's time is a few parts
of the show's, and a person with a remote has eight keys to remember. And
what was set is gone once the player ends.

## What the key 0 opens

A menu over the slide, while the show goes on. Up and Down move, Enter or a
remote's OK turns a setting over or opens its choices, Left and Right change
the one it is on, and Esc or Back goes back from the choices and then closes
it.

| Setting | Choices | Key |
|---|---|---|
| Captions | on, off | 1 |
| Slide time | as made, or from 2 seconds to 24 hours | 2, 3 |
| Transitions | as made, cut, fade, push left, right, up or down, or each way in turn | |
| Transition length | as made, or from half a second to 3 | |
| Pans and zooms | as made, pans only, zooms only, still | |
| Shuffle | on, off | |
| Repeat | as made, on, off | |
| Readout | on, off | |
| Everything as made | puts all of it back | |

The keys 4 to 8 do nothing again. What is set holds for every show, and is
kept in a small file the player is told of, never in a show.

## Done when

- The menu does what the table says by a remote alone, and the number keys
  left do what they did, the menu open or not.
- A slide's time can be 24 hours, and a pan or zoom goes as slowly.
- Slides joined into one long zoom stay joined whatever the transition.
- What was set is set again after a restart, and a file that is missing,
  damaged or cannot be written never stops a show.
- Nothing is written while a slide moves, so no frame is missed for it.
- With everything as made, a show is what it is now, stack for stack.
- Host tests cover every choice, the menu's moves, and the file read and
  written. What is drawn is seen on a Pi 5.

## Known

- A pan that lasts a day is 5,184,000 frames, and `pan_lasting` looked at
  each before it let one be shown. Only those near the ends, where its part
  is all but too small or too large, need be looked at.
- A zoom that slow has long times with no new frame, which are none missed.
- A photograph fitted to the screen has nothing outside it to pan over, so
  the menu adds no pan or zoom a show does not have.

## Steps

- [x] **The choices**: times, transitions, their length, pans and zooms,
  repeat, and what each does to a show.
- [x] **The menu**, by keys and by the remote.
- [x] **Kept**: the file, read as the player starts, written when it may be.
- [x] The whole of it on a Pi 5 at 3840×2160, by the remote.

## Spec changes

- slideshow.md: the keys, the menu, what each choice does, the file and the
  player's word for it.
- programs.md: `showoff`'s files. pi5.md: where its card keeps the file.
- testing.md: the tests above.

## Log

- 2027-01-01: written.
- 2027-01-01: the choices, the menu and the file, tested on the host and, by
  typed words and with the file read back off the disk, on QEMU, whose
  display has no menu. None of it seen on a Pi 5 yet.
- 2027-01-01: on a Pi 5 at 3840×2160, in a show of 78 photographs, the menu
  was opened and captions, slide times of 2 to 10 seconds, cuts, fades,
  pushes left and a transition of 1 second were set from it, each seen from
  the next slide, and all put back as made. Every fade and push kept the
  screen's rate, the longest gap 17 ms. Everything was as made when the menu
  was closed, so the file was not written.
- 2027-01-01: on the Pi 5 again, slides of 2 seconds, pushes left of 1
  second, zooms only and shuffle were set, held in the next show begun, and
  were in the file on the card, read back over SSH. After a restart the
  player read that file, and a show began as it says. Still to be seen
  there: the menu over a long zoom, where a missed frame would show most.
- 2027-01-01: reviewed by a second reader. A pan whose slide's time had been
  changed jumped as the next slide faded in over it, 364 pixels down to 243
  in the test that now shows it: fixed. The settings are not written while a
  clip's first screen is on its way.
- 2027-01-01: done. On a Pi 5 at 3840×2160 the menu was opened over a show of
  joined zooms, whose slide time was changed as it went: 8 zooms, 95 s, and
  no frame missed, the longest gap 18 ms.
