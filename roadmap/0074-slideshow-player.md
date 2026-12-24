# 0074: A slideshow player, with a sample show, on QEMU

Track: Display · Status: done · Needs: 0073 (met) · Spec: slideshow.md (new), display.md, programs.md, testing.md, README.md

## Why

L0S has no program that shows photographs full screen. ShowOff, an app
for the Mac, prepares slideshows and writes each as a folder of files, a
show bundle: a catalog and a manifest in JSON, and photographs already
fitted to the screen as raw images. The player reads that folder from a
volume and plays it.

Whoever clones L0S should see it run without ShowOff, a Raspberry Pi or
anyone's photographs. So a script makes a sample show of color bars, and
one `make` target boots it on QEMU.

`showoff` is a command, `/bin/showoff`, not an app of the desktop: it has
no window. It talks to the display driver itself, so it runs in place of
`wm`, never beside it. No inittab of the demo or the Pi 5 starts it.

On QEMU slides cut from one to the next, without captions, as
`virtio-gpu` lists none of 0073's abilities. Fades, pushes, captions and
zooms are in the player and tested on the host, and show once a driver
serves them. Video is not in this goal: a slide that has a clip shows
its still picture.

## Done when

- From a fresh clone, `make showoff` makes the sample show, boots QEMU
  and plays it in a window, with nothing but what `make demo` needs and
  `python3`.
- The sample show has eight items. Five are shown. Three are damaged on
  purpose (a wrong checksum, a file cut short, a byte too many), and the
  player refuses each and says why.
- A screen test boots the same show headless, checks pixels of a slide on
  the screen, the three refusals, and `PLAYER result: PASS`. It is one of
  `make e2e`'s.
- Nothing there before behaves otherwise. The only expected output that
  changes is that of the five e2e cases that list or count the
  initramfs's files (`shell`, `fs`, `install`, `install_boot` and
  `rootboot_tmpfs`), and there only by `showoff`'s name and one file
  more in each count.
- `make check` passes with no new copy warning and nothing added to
  `undocumented.txt`, and `make test` and `make e2e` pass.

## Steps

- [x] **The files a show is made of**, as libraries in
  `user/lib/format/`, pure, reading bytes they are given: raw images,
  packed and NV12, and the catalog and manifest, with the limits each is
  held to and their tests. They open no file; that is the player's. They
  keep their magics, `GL0WRAW1` and `GL0WRAW2`, which ShowOff writes.
- [x] **`showoff`**, `user/bin/showoff/`: opening a show's files, the
  slides, the slideshows screen, the menu, the keyboard and the serial
  line, and the buffers' ownership, with their tests and the fixture
  show they read. The five e2e cases' expected output with it, each
  difference looked at, and the initramfs's size before and after, which
  `mkinitramfs` refuses past `INITRAMFS_MAX`. Written as L0S is on the
  way in: a start that fails gives 1, and each of its three short sleeps
  is a wait on a port or a name, or says why it cannot be.
- [x] **The sample show**, `tools/mkshow`, in Python with nothing to
  install, and `make showoff`: the show on a FAT32 disk image, an
  initramfs whose `inittab` starts the player, and QEMU.
- [x] **The screen test**, `tests/showoff.sh`, in `SCREEN_TESTS`.

## Spec changes

- slideshow.md, new: the show bundle and the raw images, field by field,
  with their limits; what the player does with what is wrong or not
  known; its words, keys and lines; its Limits: slides are cut on
  `virtio-gpu`, a photograph of 1920x1080 takes seconds to read on QEMU,
  clips are not played. (Steps 1 and 2.)
- display.md: the limit that no program asks for 0073's requests goes.
  (Step 2.)
- README.md of the spec: the new page's row. (Step 1.)
- programs.md: `showoff`, the libraries, `mkshow`. (Steps 1 to 3.)
- testing.md: `make showoff` and `tests/showoff.sh`. (Steps 3 and 4.)

## Log

- 2026-12-23: written. The player exists outside L0S. On 2026-12-22 it
  was built over L0S at `418e9ce` with 0073's protocol additions, and
  played the sample show on QEMU to `PLAYER result: PASS`, five slides
  shown and three refused.
- 2026-12-23: the four steps in, in one change, its place in L0S agreed.
  What was not needed here was left behind: the clips' schedule and
  reader, and a few functions only the tests used. `show.json` and
  `catalog.json` are read by libraries of their own, `showbundle.l0` and
  `showextras.l0`, the second for what is left out, not refused, when it
  is wrong. The three sleeps stay, each saying why: the kernel tells
  nobody of a mount, nor that another process's queue has room, and a
  buffer's release is told to a port a show is reading. `showoff` is 471
  KB, and the demo's initramfs goes from 21.6 to 22.1 MB, of the 50.3
  `INITRAMFS_MAX` allows. `virtio-gpu` serves no `background` either, so
  a slide smaller than the screen lies on black on QEMU, which the spec's
  limits now say and `tests/showoff.sh` checks.
