# 0090: The HVS scales packed pixels, and a 1080p show plays at 4K

Track: Display · Status: active · Needs: 0079 (met) · Spec: display.md, slideshow.md, programs.md, testing.md

## Why

A show played only on a screen of the size it was made for
([slideshow.md](../spec/slideshow.md#on-a-4k-monitor)). Once one driver
serves the desktop and shows ([0079](0079-one-pi5-display-driver.md)), a
desktop at 3840×2160 still opens no show made for 1920×1080, and
`hdmi=boot`, the way round it today, takes a restart.

Its photographs could be shown already: the driver scales an `nv12` buffer
up to twice its size, which is exactly what is needed. Its captions, its
slideshows screen and its menu could not, as they are packed pixels, which
the driver refuses to scale, nor could its clips, whose columns it
refuses to scale too.

Packed pixels scaled would also make a view of all windows, each drawn
small, with nothing painted.

## Done when

- A show made for 1920×1080 plays on a Pi 5 at 3840×2160, captions,
  slideshows screen, menu and clips included, without a restart.

## Steps

- [x] A scaled packed plane's 18 words and its line buffer, as Linux's
  `vc4_plane.c` has them (`scaled.l0`).
- [x] `hvs` plans one in a stack, premultiplied or not and cut by the
  screen's edge, scales pictures in columns too, clips' among them, from
  2/3 to four times, and lists `enlarge`.
- [x] The fullest screens of a 1080p show at 4K, a pan with its caption and
  then a fade from it, fit the UPM and the line buffer beside the list
  still read, on the bench.
- [x] `showoff` plays a show on a screen twice its size, where the display
  lists `enlarge`.
- [ ] On a Pi 5 at 3840×2160: a packed layer enlarged, looked at closely;
  then the sample show and one of ShowOff's from the desktop, with
  captions, a pan, a zoom, a clip, the slideshows screen and the menu, and
  the longest gap between frames the player says.

## Spec changes

Made: display.md has `enlarge`, the plane and what it takes; slideshow.md
the two sizes of screen; both say in their Limits that no board has shown
it. The last step takes those out, and says what `hdmi=boot` is still for.

## Log

- 2026-12-29: all but the board. Three things to look for there: the order
  of the plane's words, which only Linux's source vouches for; whether the
  HVS keeps up at 60 Hz with two photographs and a caption enlarged; and
  clips, whose columns no board has been seen to scale.
- 2026-12-29: a filtered photograph now takes line buffer for no more than
  its own width, 121 units for one of 1,920 at 4K and not 361, which is
  what leaves captions room. The show's color is enlarged from a quarter
  of its pixels for the same reason.

- 2026-12-29: written from 0079, which leaves it out.
