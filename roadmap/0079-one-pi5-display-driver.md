# 0079: One display driver for the Pi 5: the desktop and shows

Track: Display · Status: done · Needs: 0078 (met) · Spec: display.md, slideshow.md, desktop.md, programs.md, pi5.md, boot.md, testing.md

## Why

0078 brought `hvs-show`, which places, fades and scales, beside `hvs`,
which drew the desktop. One device then had two front ends, each with
its own account of buffers and releases, and going from the desktop to a
show took a restart. The aim is one. Below, `hvs` and `hvs-show` are the
two as they were; step 6 made the second `hvs`.

It is also what [0007](0007-viewports-subsurfaces.md) and
[0009](0009-alpha-layers.md) waited for: parts of buffers, opacity and
premultiplied pixels on the Pi 5's desktop.

It changes how the desktop is drawn, so L0S's maintainer leads it.

## Can it be done

Yes, and with `hvs-show`'s front end as the one kept. It already links
every hardware file of `hvs`'s and serves `info`, `buffer`, `forget`,
`damage`, `layers` and `frames`. It lacks `shape`, `cursor`, `move`,
`capture`, the wallpaper, the stages and leaving out what does not fit.
The other way round, `hvs` would need all of `hvs-show`'s front end but
that: 3,191 lines, against the 742 of `hvs.l0` and `capture.l0`.

**The planners agree.** Eight of `lists_test.l0`'s screens (the wallpaper, a
window, the pointer over one, rounded corners, off an edge, a ring, line
memory kept, and one cut at 4K) were planned by both on the host, on D0,
and gave the same words (Log). They differ where a screen does not fit.

**The driver keeps one client.** With a desktop, `showoff` is an app of
`wm`'s, full screen, and `wm` passes on what it asks of the display. Were
both clients of the driver, their buffer IDs would collide (`showoff`'s
101, 201, 401 and 501 are also windows' of `wm`'s), each would replace the
other's screen, each would be told the other's releases, and both would
hear the keyboard. `wm` already settles all four for windows: it gives the
IDs, asks the one screen, tells each client its own releases, and sends
keys to the window in front. It also watches its clients, so a show that
ends, however it ends, gives the desktop back.

**What passing on costs** is a message each way more for a screen, and no
pixel: photographs, captions and a clip's bytes are pages the driver
shares.

| For each screen | Takes | Measured |
|---|---|---|
| Its request read, its IDs changed, written again | 13 µs for 3 layers, 39 µs for 10 | on an i3-13100F |
| A round trip more | 0.27 ms at the most | on QEMU, `t-ping`'s 9,000 in 2.4 s ([0002](0002-faster-with-more-cpus.md)) |
| A frame at 60 Hz | 16.7 ms | |

Neither is timed on a Pi 5; step 8 does. `showoff` has two screens on
their way at a time (`ahead_most`), so one passed on a little late is
still shown in its frame.

**What can cost frames is `wm` being busy.** It does one thing at a time
and waits for each answer of the display's; a restack is about 9 ms with
two windows. So during a show it asks nothing for the desktop (step 8).
It does wait while the first clip opens, 96 ms, as the driver answers
nothing then.

What else differs between the drivers, and which way it goes:

| | `hvs` | `hvs-show` | One driver |
|---|---|---|---|
| A screen that does not fit | the pieces that need new line memory left out, the lowest first | refused whole | `layers` as `hvs`, a stack as `hvs-show` |
| Line memory | clear of one list (`upm_got`, `upm_kept`, `upm_taken_over`) | clear of every list that may be read (`clear_got`, `clear_kept`, `clear_taken_over`) | `hvs-show`'s |
| When a list was taken | by the count, a refresh late if seen late | by `MODE` too (`dated.l0`) | `hvs-show`'s |
| The fallback's second list | written whether or not the first was seen | only once it was (`fallback.l0`) | `hvs-show`'s |
| A release | by ID (`pending.l0`'s `rel`) | by the pages (`owed.l0`) | `hvs-show`'s |
| A client's exit, a refused buffer's pages, one not cleaned | not looked at | given back, or refused | `hvs-show`'s |
| Pointer, corners, `capture`, wallpaper, stages | has them | refuses them or has none | `hvs`'s |

What it costs: the desktop's driver also holds the H.265 decoder, so a
fault there is the desktop's too. A decoder that stops ends only clips,
as now, and its 85 MB are taken only at the first clip.

## Done when

- One driver, `hvs`, serves the desktop and `showoff` on a Pi 5, and a
  show opens from the desktop and goes back to it with no restart, its
  windows as they were, seen on a board. `hvs-show` is gone.
- The same is a screen test on QEMU: the desktop, `showoff`, its end, and
  the desktop's pixels as before; and again with the player killed.
- The desktop at 1920×1080 and 3840×2160 is as it was, seen on a board:
  `lists_test.l0`'s words unchanged, and five windows dragged and resized
  for five minutes with no frame over 25 ms by `hvs watch`, as
  [0038](0038-hvs-4k-wide-layers.md) had it.
- A show played from that desktop is as smooth as one played alone: the
  same show on the same board, its fades' and pushes' longest gaps and its
  clips' frames as `showoff` says them, no more missed under `wm`, with
  System Monitor open behind it.
- A card that starts a slideshow in place of the desktop still does.
- `make check`, `make test` and `make e2e` pass.

A show made for another size than the screen's is still refused, so a
desktop at 4K opens only shows made for 4K. That is
[0090](0090-hvs-scales-packed-pixels.md)'s.

## Steps

Steps 1 to 4 added to `hvs-show` and left the `hvs` of then as it was, so
the desktop could go back to it until step 6. Steps 7 and 8 needed none of
them: on `virtio-gpu`, and on that `hvs`, a show under `wm` is cut from
slide to slide, as it is there alone.

- [x] **One planner**: `lists_test.l0`'s screens through `units.l0` as
  well, the pointer a piece on top, and `layers` leaving out what does not
  fit as `pieces.l0`'s `screen_fit` does, over the lists `units.l0` plans
  beside. A stack stays whole or refused. A stack's layers are cut to
  what shows on a screen 2560 wide or more, as `layers`'s are, but for one
  scaled or filtered: 0007 needs it at 4K. Host tests alone.
- [x] **The pointer**: `cursor` and `move`, over `layers` and stacks
  alike, and `cursor` in `info`. A stack that fits only without the
  pointer is refused, so a move is never. Bench tests; and the time a
  move takes to plan with five windows, against `hvs`'s, as it plans the
  whole screen each time.
- [x] **Corners and capture**: `shape`, with `corners.l0`'s stamps at each
  screen and damage; `capture` while the screen is `layers`, and refused
  over a stack, whose photographs and opacities it cannot copy.
- [x] **The start**: the wallpaper as the first frame and its corner's
  color as the background until a client asks one, black with no
  `/etc/wallpaper.qoi`, as a slideshow's card has none; and `hvs`'s stages.
- [x] **The desktop on it, on a board**: a card whose inittab starts
  `hvs-show` under `wm`, at 1920×1080 and 3840×2160: "Done when"'s third
  point; a screenshot; and `dmesg` with no refusal.
- [x] **The swap**: it is named `hvs`; `hvs.l0`'s front end and what only
  it called in `pieces.l0`, `pending.l0` and `frames.l0` go. Whatever
  names `hvs-show` follows: the Makefile, both inittabs, `pi5/show`,
  `startup_services.l0`, Settings' tests, `asked.l0`'s readers into
  `display_server.l0`, the e2e cases and the spec. `pi5/show` stays, as
  the profile that starts `showoff` and no `wm`, straight on the driver.
- [x] **Passing on**: `wm`'s `relay.l0`, pure, makes a full-screen
  client's display request the driver's, and a notice of the driver's the
  client's. An ID goes up by 500,000, past all of `wm`'s own, and comes
  down again; one of 500,000 or more is refused. Pages named where `wm`
  has them become where the driver has them, from a table that is right
  also after the driver gave back a refused buffer's. A clip's number goes
  up by the last of the clients before, as the driver wants each of `wm`'s
  higher than the one before it. The ports of `stackdone` and `clipopen`
  become `wm`'s, and `frames` is answered by `wm`, which is told already;
  `stk` and `clp` become the client's, its pid in place of `wm`'s. `info`
  is passed on without
  `cursor`; `cursor`, `move`, `shape` and `capture` are refused. Host
  tests, each request and notice there and back.
- [x] **A full-screen window**: `wm`'s `fullscreen PORT TITLE`, whose reply
  is the window's ID and a port that serves it the display protocol by the
  step before, in the screen's own pixels. One at a time, always in front.
  While it is there `wm` hides the pointer and asks the display nothing for
  the desktop: other windows' requests are answered, their damage kept and
  given once the show ends, their frames told by an alarm, once a second.
  Keys go to it as to any window, grabs first, and one key is `wm`'s, to
  leave a client that hangs. At its `close` or exit the desktop's
  `layers` is asked, with the background black again, then its clip closed
  and its buffers forgotten (`relay_ended`). `wm` gives up its own mapping
  of a client's pages as `relay.l0` says the driver has. No pointer is
  `cursor -1 0 0`. A screen test on QEMU with a small client; and on a Pi 5
  the time from a request at `wm` to the driver's answer, against one
  asked straight.
- [x] **`showoff` under `wm`**: it asks `compositor` first, and `display`
  itself where there is none, its keys then the window's notices. The rest
  of the player is as it is, as both speak one protocol. An app in
  `/Applications` starts it on the mounted volume that has a show, or says
  there is none, and its menu offers Back to the Desktop. The screen test
  on QEMU, then the board: "Done when"'s smoothness; and open, play a
  fade, a pan and a clip, go back, ten times over, with no page or handle
  lost by `ps`.

## Spec changes

- display.md: one Pi 5 driver and what it serves; the "Photographs"
  section folded into `hvs`'s.
- slideshow.md: a show from the desktop on a Pi 5, and its menu there.
- programs.md, boot.md, pi5.md: no `hvs-show`; `pi5/show` starts `hvs`.
- testing.md: the bench as `hvs`'s.

## Log

- 2026-12-23: written with 0078, which leaves this to be done.
- 2026-12-29: looked into, and steps written. A scratch test linked
  `hvs-show`'s files with `lists_test.l0` and planned eight of its screens
  by `screen_fit` and by `shots_planned`: every word the same on D0, the
  pointer and a rounded window among them. Of seventeen strips too wide
  for the line memory `hvs` shows sixteen and `hvs-show` refuses all. C0
  was not compared, and nothing was run on a board. The two clients' IDs
  were read from `wm.l0` and `showoff`'s files.
- 2026-12-29: `showoff` is to be a full-screen app of `wm`'s, not a second
  client of the driver, so the steps that gave each client its own IDs and
  screen, and `front`, `back` and `scr`, are gone, and steps 7 to 9 are
  new. A scratch program timed `stackzoomdone` requests of 3 and 10 layers
  read, their IDs changed and written again, 20,000 times each, three runs
  within 7% of each other. Nothing of it is built, or timed on a Pi 5.
- 2026-12-29: step 7, `relay.l0` and its 29 host tests, the driver's
  replies and notices written by hand in them, not a driver's own. `wm`
  does not call it yet. Read in `hvs-show` on the way: a clip's number not
  above its client's last is refused, so without the renumbering a second
  show would have had no clips. An error's words are passed on as they
  are, so an ID in one is the driver's, 500,000 up. A client reads the
  notices of a request after its reply, where the driver's own client
  finds them waiting before it, as `wm` takes them in once it has
  answered; step 8 is to see that `showoff` does not mind.
- 2026-12-29: step 8 on QEMU, not on a board, so it is not ticked:
  `fullscreen`, `testcard` and `tests/fullscreen.sh`, in 2D mode. While a
  window is full screen `wm` does ask the driver some things for the
  desktop, those that change nothing on the screen: buffers given, shaped
  and forgotten, as windows open, resize and close. The rest it answers
  itself in one place, `display.l0`'s muted display, rather than keeping
  each window's damage: all is damaged whole at the end. The key that
  leaves is F11. `hvs` serves `cursor -1` and an empty screen by its host
  tests alone. `showoff`'s loops block on their notice port, and so do not
  mind a request's notices coming after its reply, read, not run. The 27
  screen tests passed; of the boot cases, `cpu_usage` fails now and then,
  `ping` not finding `echo` in its second, and does at af6e65f too, whose
  kernel and programs there are the same bytes.
- 2026-12-29: step 8 on a Pi 5, 3840x2160 at 60 Hz, `hvs` and `wm` put on
  its card. `testcard` opened, a second was refused, and killed, it gave
  the desktop back: `snip`'s captures before and after were the same
  bytes. `testcard time`, twice, medians of 200, through `wm` and
  straight: `info` 90 and 51 us, `damage` 188 and 149, `layers` 81 and
  42. So `wm` costs about 40 us a request, 0.24% of a frame, and is no
  reason against `showoff` under it. Forgetting a 4K buffer took `hvs` 42
  ms once, and giving one 11 to 17 ms, which a player that makes buffers
  as it plays would see. `hvs` refuses `relay_ended`'s `background`,
  which `wm` passes over. Seen at the
  monitor too: the bars over all of it, no pointer, and the desktop back.
  Step 8 is done.
- 2026-12-29: step 9 on QEMU, not on a board, so it is not ticked:
  `showoff`'s `stage.l0`, a window or the display; the app Slideshow; the
  menu's Back to the Desktop; and `tests/slideshow.sh`. The app is a
  program of its own that starts `/bin/showoff` and waits for it, as only
  it can then say in a window that there is no show. `wm` counted the
  player's window as no window of the app's, and said after 10 s that the
  app had opened none; a full-screen window now counts for its client's
  parent too. `virtio-gpu` serves no `stack`, so the menu has not been
  drawn under `wm`, and neither has a fade, a pan or a clip gone through
  it. Today's `hvs` serves none either: on a board these wait for
  `hvs-show` under `wm`, step 5, and only cuts can be tried before it.
  Left: the board, and its ten times over by `ps`.
- 2026-12-29: a show played from Slideshow on a Pi 5's desktop, at
  3840x2160 on `hvs`, by the maintainer: no fades, as `hvs` has no
  `stack`, and blue round the photographs, the wallpaper's corner's color,
  as `hvs` refused `background`. `hvs` now serves it, its readers in
  `display_server.l0`, and `wm` asks black as a window goes full screen
  and the wallpaper's corner's color after. Host tests; not run on a
  board. The `virtio-gpu` boot case, whose count of frames came out one
  more with the app's icon added and four CPUs, is pinned to one.
- 2026-12-29: the new `hvs` and `wm` put on the Pi 5's card and booted, at
  3840x2160. The maintainer opened Slideshow from the desktop on a show
  whose background is black, with photographs narrower than the screen:
  `hvs` refused nothing, where it had refused `background` before. Seen
  at the monitor: black round the photographs, no longer blue. A second show
  started meanwhile was refused, `another window is full screen`. Esc
  ended the show and gave the desktop back, with no menu, as `hvs` serves
  no `stack`.
- 2026-12-29: steps 1 to 4, host tests alone; `hvs` is as it was, and
  nothing of this has run on a board. `hvs-show`'s planner makes
  `lists_test.l0`'s screens, and 1,800 at random, the same words as
  `screen_fit`'s on C0 and D0, with as many layers left out. One answer
  differs on purpose: where nothing would be left, `hvs` shows the
  background and `hvs-show` refuses. A stack is refused if it leaves less
  than two more pointers' line memory, not only if it fits without the
  pointer alone: a move is planned beside the list before it, so it needs
  room for both. A move over the firmware's lists, not seen taken, may
  still be refused, and leaves the pointer where it was. A scratch program
  planned a move over five windows, the bar and the wallpaper 40,000 times,
  twice, on this host: `hvs`'s planner 58 us and `hvs-show`'s 63 at
  1920x1080, 130 and 140 at 3840x2160, so 8% more. Not timed on a Pi 5. The
  bench has no pages, so the pixels a corner cuts, a capture's copy and the
  wallpaper's drawing, all `hvs`'s own code or a copy of it, are for step 5
  to see.
- 2026-12-29: step 5, on the Pi 5 (D0) with the LG 4K monitor, from its
  own card: `/etc/system` with `hvs-show` for `hvs` and, first, a line
  that puts the old file back, `start /bin/sh -c cp ...`, so that a hang
  would have cost one power cycle; none did. 3840x2160, and 1920x1080 by
  `hdmi=boot`. The wallpaper, pointer, corners, five windows and `snip` as
  under `hvs`, by screenshots and by the maintainer at the monitor, who
  dragged and resized for about 80 s and 65 s, not the five minutes asked,
  and saw nothing wrong. A scratch program then moved five windows and the
  pointer at every refresh for five minutes at each size: 18,163 steps at
  1080p and 17,420 at 4K, none refused; pieces left out twice at 1080p, 144
  times at 4K. `hvs watch` said no frame over 25 ms in any of these. It did
  count two of 47 ms, at 4K, while another scratch program gave and forgot
  a buffer of the screen's size 30 times over.
  The driver took no end of frame for 100 to 194 ms four times at 4K, as
  windows were maximized or restored, their pages mapped and given up.
  From fresh starts at 4K, five windows open, medians asked straight, two
  runs each, `hvs` and `hvs-show`: `layers` of 12, 453 and 462 us, 488 and
  494; `move` 250 and 250, 282 and 284; a 3840x2096 buffer given, 28.5 and
  31.4 ms, 29.3 and 34.4; forgotten, 14.1 and 15.5, 14.8 and 17.5.
  `hvs-show` listed no `clip`: the card's kernel is of November 5, before
  L0 gave the decoder as a region, so step 9's clips need a newer one there.
  The card starts `hvs` again; the new `hvs-show` is on it.
- 2026-12-29: step 6, the swap, on the host and QEMU; not on a board.
  `hvs-show`'s files are `user/sbin/hvs`'s, and the old front end, its
  planner (`screen_fit`) and its account of releases are gone.
  `lists_test.l0`'s words are unchanged, now through `units.l0`; the 1,800
  random screens, compared with the old planner until now, are pinned by a
  hash both planners gave (`fitted_test.l0`). Step 5 ran these files under
  their old name. A card whose own `/etc/system` or `slideshow` preset
  starts `/sbin/hvs-show` must say `/sbin/hvs` once it has this build.
- 2026-12-29: this build on the Pi 5, put there by the maintainer with
  `install --net`, its kernel too, and started at 3840x2160. The
  maintainer played a show from the desktop: it works, and it fades. By
  `dmesg`, `hvs` lists every ability, `clip` among them now that the kernel
  gives it the decoder; the show's buffers came through `wm` (500101 up)
  and were forgotten at its end, 22 s on; nothing was refused, every change
  was shown, and the one gap over 100 ms between ends of frame, 110 ms, was
  as the show's buffers were given.
- 2026-12-29: step 9 on the Pi 5, from its desktop at 3840x2160, `showoff`
  started over SSH on a scratch show: a fade with a caption, a pan, a push
  into a zoom, and a 1920x1080 clip of 180 frames at 30 a second, faded to
  and then pushed in. By the player's lines, six slides: every fade and
  push 60 frames in 999 ms, the pan and the zoom 480 in 7,999, both clips
  180 of 180, none late, the longest gap 19 ms, and 35 between a clip's
  frames. With System Monitor open behind it, the same: 19 and 35. Then a
  fade, a pan and a clip, opened and ended ten times over: all passed, no
  frame missed, and after each the pages the kernel has given were the
  same, 133,324, as were `wm`'s own and shared, 12,608 and 18,992, and
  `hvs`'s, 6,344 and 46,416. `hvs` refused nothing. It took no end of frame
  for 100 to 184 ms as shows opened, their buffers given, and for 123 as
  the first clip took its 85 MB; none while a slide moved. Then `wm` was
  stopped and the same show played straight on `hvs`: the same frames of
  everything, none missed, the longest gap 19 ms and 35 between a clip's
  frames, so `wm` costs a show nothing seen. Last, the maintainer
  opened Slideshow at the monitor, and Esc and Back to the Desktop: the
  menu and the desktop after it were right. Step 9 is done. Of "Done when"
  one point has not been seen with this build: a card that boots into a
  slideshow in place of the desktop.
- 2026-12-29: that too, on the same Pi 5 at 3840x2160: the preset
  `slideshow`, its folder changed to the one on the card's data volume, and
  a restart. `hvs` served `display` 5.8 s after the start and the player's
  first buffer came at once; over 40 s each 600 frames showed 124 changes,
  the fades of a slide each 5 s, none refused. The maintainer saw it right,
  fades and all. Then the desktop's `/etc/system` was put back. Every point
  of "Done when" is met, but that the five minutes of dragging and resizing
  were 80 s and 65 s by hand, and the rest by a program that moved windows
  (step 5). The goal is done.
