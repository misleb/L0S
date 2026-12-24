# 0078: The Pi 5 places, fades and scales: `showoff` as it is meant to look

Track: Display · Status: done · Needs: 0073 (met), 0074 (met) · Spec: display.md, slideshow.md, programs.md, pi5.md, testing.md

## Why

0073 gave the display protocol requests that place, fade and scale, and
0074 a player that asks them, but
[no driver serves any](../spec/display.md#limits). On a Pi 5 `showoff`
would cut from slide to slide on black, with no caption, pan,
slideshows screen or menu, and make each photograph's NV12 into packed
pixels on the CPU. The BCM2712's HVS does all of it itself, as it
fetches.

A driver that serves them, `hvs-show`, was written over an earlier L0S in
the project the player came from. It has shown photographs with fades,
pushes, captions, pans and zooms on one Pi 5, a D0 board at 1920×1080.
What moves here is that, less what it has for video.

## A second driver, for now

The aim is one driver for the Pi 5, serving the desktop and shows. This
goal is the step before: `hvs-show` comes in as it is, a second front end
that links `hvs`'s hardware files and its `bringup.l0` and has a
`serve_from` of its own. It runs in place of `hvs`, from a boot profile
that starts no desktop. The cost, until they are joined, is two accounts
of buffers and releases, and a restart to go from the desktop to a show.

Joining them changes how the desktop is drawn, so it is a goal of its
own, [0079](0079-one-pi5-display-driver.md), and not begun here. Nothing
here changes what `hvs` does:

- `hvs.l0` is not touched. What `hvs-show` needs in the files both link is
  added beside what `hvs` calls. Where a function would have to behave
  otherwise, `hvs-show` has one of its own, and 0079 says which.
- `hvs` builds to the same bytes after each step. If one cannot keep to
  that, it stops there until the desktop's side has been agreed.

It comes in modules, as it was written, so that 0079 can take them one by
one: `stack.l0`, a stack planned as planes, `yuv.l0`, NV12 photographs,
and `owed.l0`, the releases owed, all three pure; `buffers.l0` and
`clients.l0`; and the front end, `hvs-show.l0`. That last is 1,158 lines
in three sections, serving, requests and showing, and comes in as a file
for each. The line memory's planning, for photographs of either kind, is
a pure file of its own, `units.l0`.

## Done when

- On a Pi 5 the sample show plays with a cut, a fade, a push, a caption,
  a pan and a zoom, and its slideshows screen and menu open: seen by a
  person, and `showoff` says `PLAYER result: PASS` with no buffer not
  given back. The log has each fade's and pan's frames and those missed.
- `info` lists only what has been seen to work on a board, with no boot
  argument to turn any of it on.
- The desktop is as it was: `hvs` builds to the same bytes as before the
  goal.
- What a list is made of is tested on the host word by word, and the
  whole driver is driven there, requests and ends of frame in, lists and
  notices out. On QEMU, with no HVS, it says so and exits 0.
- `make check` passes with no new copy warning and nothing added to
  `undocumented.txt`, and `make test` and `make e2e` pass.

## Steps

- [x] **Planes**: in files of their own beside `hvs`'s, `look.l0`,
  `nv12.l0`, `scaler.l0` and `matrix.l0`: a plane's opacity and its
  pixels' alpha, multiplied already or not; an NV12 plane, one that starts
  within a pixel, and one scaled; the filter's kernel, the line buffer
  each takes, and BT.709's matrix. `hvs` asks for none, and its lists do
  not change. Each number is traced to where it comes from: a register's
  layout or a size may be known from Linux's driver, as `hvs`'s are, but
  no code or table is copied from it; the kernel here is a triangle and
  the matrix BT.709's own factors.
- [x] **When a list is taken**: for `hvs-show` alone, beside what `hvs`
  uses, in `dated.l0` and `fallback.l0`. A list is dated by whether
  `STATUS`'s frame runs or has ended, not by its count alone, which on a
  Pi 5 told 413 screens of 492 a refresh late. And in the fallback, where the channel
  does not take the driver's list and the firmware's two are written over,
  the second is written, and buffers released, only once the channel is
  seen on the first. No board has yet been seen to take that path, so its
  tests are the host's. `hvs` has the same two faults, and keeps them
  until 0079.
- [x] **Photographs**: `hvs-show`, in its modules, serving `info`,
  `buffer`, `forget`, `damage`, `frames`, `layers`, `background` and
  `nv12`, its releases, and what a client's exit gives up; its own UPM,
  planned clear of every list the channel may still read, where `hvs`
  plans beside one; `pi5/show`, the boot profile that starts it and
  `showoff`, and the Makefile's `PI5_ETC` to make a card of it; the e2e
  case with no HVS. On a Pi 5 the sample show plays, in cuts.
- [x] **Stacks**: `stack`, `premult`, `stackfine` and the numbered two,
  so fades, pushes, captions, pans, the slideshows screen and the menu.
  `tools/mkshow`'s show, which has fades, gains a push, a caption, a pan
  and a grid, which QEMU goes on showing as cuts. `pi5/show`'s inittab
  gains `dev /bin/showoff`, for the mailbox the menu asks for Raspberry
  Pi OS through. Run on a Pi 5.
- [x] **Scaling**: `resize`, an NV12 layer from 2/3 to twice its size,
  listed without `hvs-show.resize=try`, the boot argument it has now; the
  sample show gains a zoom. Run on a Pi 5, where a zoom through a
  photograph's own size is watched for a jump, as step 1's phases are its
  own. A layer both made smaller and started within a pixel is past what a
  phase holds: refused, or its whole pixels put in its address.

## Spec changes

- display.md: a section on `hvs-show`, what it serves and refuses, its
  planes, its releases and when its lists are taken, and what differs from
  `hvs` (steps 1 to 5).
  Its Limits: no longer that no driver places, fades or scales; instead
  one board, at 1920×1080, D0 only, no pointer, capture or rounded
  corner, and what has not been seen, such as 4K (steps 3 to 5).
- slideshow.md: the player on a Pi 5, and Limits that are QEMU's alone
  (steps 3 to 5).
- programs.md: `hvs-show`'s row, and `mkshow`'s show (steps 3 and 4).
- pi5.md: the `pi5/show` profile, and how to make a card of it (step 3).
- testing.md: the driver's bench on the host, and its e2e case (step 3).

## Not here

- Video: 128-byte columns, clips and the decoder. That code is to be
  compared with Linux's line by line before any of it moves.
- Faster card reads (`sdhci`'s DMA and four lines, `fs` reading ahead).
  They are apart from the display. Without them a slide may come later
  than its time, which the player says; step 3 measures by how much.
- Windows with source rectangles, subsurfaces and shadows
  ([0007](0007-viewports-subsurfaces.md), [0009](0009-alpha-layers.md)).
  The planes of step 1 are what they would use in `hvs`.

## Log

- 2026-12-23: written. The code to move is the state before video, some
  2,300 lines and 2,800 of tests, beside changes to eight of `hvs`'s own
  files. Those have changed here since only by 0072's move and 0077's
  clocks, both in the bring-up.
- 2026-12-23: agreed with L0S's maintainer that one driver is the aim, and
  that joining the two, which reaches the desktop, is the maintainer's to
  lead: 0079. So step 2, first written to fix `hvs` as well, leaves it as
  it is.
- 2026-12-23: step 1. The planes are in four new files, and no file `hvs`
  had is changed: it builds to the same bytes. Compared line by line with
  Linux's `vc4` at 80bdb2561255, the words, their fields and the matrix's
  registers are the hardware's, and the kernel and the matrix's factors
  worked out apart. One function was not: the scaling word followed
  `vc4_write_ppf` step by step, with its two compromises over rounding,
  and started a scaled luma, near its own size, half a sample from where
  one at its own size starts, so that a zoom may have jumped there. It is written anew from where the
  pixels lie, one formula at every scale, which gives the words seen on a
  Pi 5 at a photograph's own size. The new phases have not been on a
  board; step 5 runs them. The luma's line buffer, which never needs more
  than the chroma's, is no longer counted apart.
- 2026-12-23: step 2. Two new files call `hvs`'s functions as they are, and
  take the place of five: 0079 can put `frames_taken_ended`,
  `taken_by_ended`, `frames_changed_at`, `list_switch_tried` and
  `fw_lists_tried` where `hvs` calls `frames_taken`, `taken_by`,
  `frames_changed_now`, `list_switched` and `fw_lists_written`. `hvs`
  builds to the same bytes. A fault found on the way in: a screen tried
  again each second over a stalled channel kept its pages once more each
  time, so the pages kept grew for as long as the stall lasted. Each is
  now kept once. For step 3: while a screen waits to be seen on the
  firmware's lists (`lists_unconfirmed`), an end of frame and an alarm must
  not go through `pending.l0`'s steps, which would take the old list as
  taken; that needs a test of the whole driver. The dating has run on a Pi 5 as first written, not yet as
  it is here; step 3 runs it.
- 2026-12-23: step 3's driver, its tests, `pi5/show` and the boot case are
  in. `hvs`
  builds to the same bytes. Three things are otherwise than in the driver
  that ran before. A screen is shown whole or refused: that one left out a
  packed photograph that did not fit and showed the rest, but a stack or
  an NV12 photograph only whole. An exited client's buffers are dropped at
  once, and only their pages wait for the lists: they were kept by number
  until then, so a new client's buffer of the same number would have been
  dropped in their place. And a background waiting for an end of frame is
  written too if the wait for a list outlasts its alarm.
- 2026-12-23: step 3 ran on a Pi 5, a D0, at 1920×1080: a card of
  `pi5/show` played the sample show, NV12 and packed, clean to the eye, 44
  slides, with nothing warned of. Of the 32 not asked by a key, 31 came at
  most 33 ms after their time, and one 566 ms, while two damaged files were
  read for the first time. A photograph of 1920×1080 takes 1.2 s to read
  from the card, so a slide timed for less comes late. The player killed as
  it played, another started over it, with nothing warned of. Every list
  was taken by an end of frame: the fallback has still not run.
- 2026-12-23: step 4's driver, its tests, the sample show's push, caption,
  pan and grid, and the mailbox for the menu are in; the run on a Pi 5 is
  left. `hvs` builds to the same bytes, so a ticket is not kept in its
  `shown.l0`, whose changes carry none, but in `tickets.l0`, dated by the
  same frames. The stack replaces no code of the layers: both become
  pieces with a look, planned by one function.
- 2026-12-23: step 4 ran on the same Pi 5: a card of `pi5/show` with five
  shows of six photographs, from 608×1080 to 1920×1080 and pans' sources
  up to 1920×3414, chosen on the slideshows screen, clean to the eye, with
  nothing warned of. All 17 fades, 918 frames, and 10 pushes, 480 frames,
  missed no refresh. Of 9 pans by 64ths, 4,425 frames, 4 held one frame a
  refresh or two too long. Of the 23 slides that came by the clock, 22
  came at most 50 ms after their time and one 816 ms, as a pan's source of
  1920×3414 takes 4 s to read from the card and the slide before it lasted
  4 s. Every list was taken by an end of frame. The menu opened over the
  slideshows screen, and its Back to Raspberry Pi OS set the firmware's
  flag and restarted the board; but the card had no `tryboot.txt`, so the
  firmware went round the card and USB, and booted nothing until its power
  was cut. Started again, the menu's box went to each choice and Power off
  turned the board off. Closing the menu, and opening it over a show, are
  still only the host's tests.
- 2026-12-23: a sixth step, that the menu offer Back to Raspberry Pi OS
  only where the card has a `tryboot.txt`, is taken out: a card can go by
  `autoboot.txt` instead. It is [0080](0080-card-of-several-systems.md)'s.
- 2026-12-23: step 5's driver, its tests and the sample show's zoom are in;
  the run on a Pi 5 is left. `hvs` builds to the same bytes. The driver
  that ran before refused a scaled layer the screen's edge cuts, which a
  slide that zooms and is pushed asks for, and the player ends at a
  refusal; here it is cut between the photograph's pixels. A phase past
  what its word holds has a whole pixel put in the address.
  A review found that two zooms fading at 4K could run out of line buffer,
  as each step needed another amount: a zoom now has one amount throughout.
- 2026-12-23: step 5 ran on the same Pi 5, with five shows of seven
  photographs, and looked good to the eye. Its serial line shows 8 zooms,
  at 4/5 to 6/5 of a photograph's size, four of the photographs passing
  through their own size, and one zoom pushed in and out. All 33 fades,
  1,176 frames, and 11 pushes, 528 frames, missed no refresh, and the
  slides timed by the clock came at most 66 ms after their time. Nothing
  was refused, and every buffer was given back. The zooms' edges are whole
  pixels, so a slow one had no new frame for some refreshes: 297 frames
  shown in 9 s for one that widens by 320 pixels, 473 for one of 800. That
  is [0081](0081-finer-zooms.md)'s. In a second run seven zooms that
  also drift across their photographs had a new frame at every refresh, 540
  in 9 s, and looked smooth but for perhaps a slight shimmer on the two
  landscapes, which is 0081's too. The fallback has still not run.
