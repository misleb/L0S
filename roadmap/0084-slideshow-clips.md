# 0084: A slideshow plays its clips

Track: Display · Status: done · Needs: 0074 (met), 0082 (met), 0083 (met) · Spec: slideshow.md, programs.md, testing.md

## Why

A slide that has a clip shows its still picture in `showoff`, whatever the
display can do. Where the display driver lists `clip`
([0083](0083-hevc-decoder.md)) it can play.

The project the player came from has this written, some 1,300 lines and
as many of tests. On 2026-12-22 all 17 clips of a test show played on a
Pi 5. It is newer than the rest and is not finished: see Open.

The clips are read from the card as they play, so the card must keep up
([0082](0082-faster-card-reads.md)).

## Done when

- A show of photographs and clips plays on a Pi 5, looping, with the
  clips' frames in order and no blank between a slide and the next.
- A clip that is refused, fails or cannot be read in time leaves its still
  picture on the screen, and the show goes on.
- On a display that does not list `clip`, `showoff` is as it is today.
- The host tests drive it through whole shows against a driver that
  refuses, fails and answers late.
- What stands under Open below is settled, or is a Limit in the spec.

## Steps

- [x] The show's format says how a clip is given: its record, its stream,
  and its still picture. The reader checks it.
- [x] `showoff` reads a clip ahead and plays it, by a cut from its still
  picture and to the next slide. An item with no time of its own then
  lasts its clip; a shorter one cuts it, a longer one holds its last
  frame. The record is checked against the manifest and the stream's
  length.
- [x] Fades, pushes and captions beside a clip, a pause, and the slideshows
  screen and the menu over one.
- [x] A sample clip in `mkshow`'s show, a pattern made by a program.
- [x] A Pi 5 plays a show of clips and photographs, looping.

## Open

Settled:

- **Fades beside a clip** ran at 30 frames a second, not 60, in the project
  the player came from. Here they run at 60 on a Pi 5.
- **A read of the file that is never answered** is waited for without end:
  a Limit in the spec.
- Two faults found there on 2026-12-22, an old frame number kept past a
  clip's end and a photograph's last replies taken for the clip's: the
  player's part is written anew here, with tests of both.

## Spec changes

- slideshow.md: a slide's clip in the format, how it plays, and the
  Limits.
- programs.md: `showoff`'s row.
- testing.md: the player's tests with clips.

## Not here

- Sound with a clip.

## Log

- 2026-12-23: written.
- 2026-12-24: the format gives a clip as ShowOff writes it, and
  `showclip.l0` reads it, by the rules ShowOff's own preview has; one that
  is wrong is left out, with why. `showoff` does not use it yet, so shows
  play as before.
- 2026-12-24: `showoff` reads a clip ahead and plays it, by cuts, written
  anew. A slide's time starts again with its clip's first frame, so the
  end is no longer cut, which stood under Open. Whole shows run on the
  host against the driver's own bookkeeping, and `showoff` itself on QEMU
  against a stand-in for the driver, not kept; no board has played one.
- 2026-12-24: the next slide fades or is pushed in over a clip's last
  frame, which stands still; captions, a pause, the menu and the
  slideshows screen work over a clip. Run on QEMU against the same
  stand-in, also with its decoder stopping under the menu.
- 2026-12-24: `mkshow` makes a third show, `clips`, of the decoder's
  pattern clip.
- 2026-12-24: a Pi 5 played a show ShowOff exported, 5 photographs and 7
  clips, 608 to 1920 pixels wide, two of them one after another, going
  round for 38 slides. Each of the 19 clips played to its end showed every
  frame, and every fade and push, beside a clip too, ran at 60 frames a
  second. A slide came 33 ms after its time, but for one at 166 ms as the
  kernel's log was printed. Esc during a clip, twice, gave everything
  back. It looked right to the person watching.
- 2026-12-24: an independent review of the whole. Mended, with tests: a
  clip's first frame refused no longer ends the show, a clip begun as its
  slide's time runs out has that time from there, and one paused behind its
  time stays at its frame.
