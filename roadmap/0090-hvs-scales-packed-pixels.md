# 0090: The HVS scales packed pixels, and a 1080p show plays at 4K

Track: Display · Status: idea · Needs: 0079 (met) · Spec: display.md, slideshow.md

## Why

A show plays only on a screen of the size it was made for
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

To be written, from what a packed plane needs of the filter's words and
the line buffer, and a board run of one.

## Log

- 2026-12-29: written from 0079, which leaves it out.
