# 0096: One long zoom, across several photographs

Track: Display · Status: done · Needs: 0081 (met) · Spec: slideshow.md

## Why

A photograph may take 40 MiB and a zoom shows it from 2/3 to twice its
size, so at 3840×2160 one zoom goes in by 1.5 times before the photograph
is enlarged. A picture of 39,242 pixels across has ten times to go in. A
show can do that with a zoom for each part of the way, each beginning at
the view the one before ended at and cut to. Two things show the joins:

- **The speed jumps.** A zoom's edges go evenly from one view to the other
  (`pan_at`), so one that goes in by 1.5 times goes in, for its size, 1.5
  times as fast at its end as at its start. The next starts slow again.
- **The picture stands still.** The next slide is asked for once the time
  of the one before is up (`play_due`), and its clock starts as its first
  frame is told. On a Pi 5 at 3840×2160 zooms in turn began 34 to 50 ms
  after their time, two or three frames.

## Done when

- A `panSource` may have `"easing": "steady"`: its view's size changes by
  the same ratio each frame, and its middle goes straight from one view's
  to the other's, by host tests of its places against ones worked out
  apart. `linear` is as it was.
- Of two steady zooms joined, of the same ratio and time, the ratio from
  each frame to the next is the same across the join as within either, but
  for the rounding to 64ths, by a host test.
- A slide that is cut to from one whose pan or zoom goes on to the end of
  its time has its first frame one refresh after that one's last, by a host
  test of what is asked and for when, when its photograph is ready in time.
  Any other slide begins as now.
- On a Pi 5 at 3840×2160 a zoom of ten times over six photographs is seen
  to go in without a join, and the log's times say so.

## Steps

- [x] **Steady**: the easing read (`showextras.l0`), its places worked out
  (`pan.l0`), and the checks of a zoom's size made of them.
- [x] **Joined**: whether a slide goes on from the one before, and its first
  frame asked behind that one's last, not once it has been told.
- [x] **The join said**: how long after the last frame of the one before the
  first was shown.
- [x] The Pi 5, with a show of ten times.
- [x] **The caption stays**: a slide joined to one with the same caption in
  the same place keeps it up, not off for the caption's delay.
- [x] The Pi 5 again, in and back out, a caption up throughout.

## Spec changes

Made: slideshow.md says what `steady` is, what a player that does not know
it does, when a slide is joined to the one before, what is said of it, and
how to make a long zoom.

## Log

- 2026-12-31: written, after a show of six zooms on a Pi 5.
- 2026-12-31: the first three steps, by host tests alone. Whether two views
  are the same cannot be told, as each is in its own photograph's pixels, so
  any slide cut to after a pan that goes on to its end is joined.
- 2026-12-31: on a Pi 5 at 3840×2160, a zoom of 9.3 times over six
  photographs of 5572×3136, 15 s each. Each began 16 ms after the last
  frame of the one before, the longest gap within one 17 ms, and a person
  who watched it saw no join.
- 2026-12-31: on the same board, the same six photographs in and then back
  out, 12 slides of 15 s under one caption, for two rounds. The 12 joins
  said, the turn and the start of the second round among them, each came
  16 or 17 ms after the frame before with the caption up at 0 ms; the
  longest gap within a zoom was 20 ms. The rest of the second round's lines
  were past what the player keeps to say. It was watched and looked right.
  Done.
