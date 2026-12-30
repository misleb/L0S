# 0009: Alpha layers: shadows and smooth corners

Track: Display · Status: blocked · Needs: 0079 (its step 6: met), 0007 (its steps 1 to 3) · Spec: display.md, desktop.md, toolkit.md, testing.md

Step 1 needs neither, and can be done now.

## Why

No layer blends on virtio-gpu, so window corners are cut in whole pixels
and windows have no shadows ([toolkit.md, Limits](../spec/toolkit.md#limits)).
The toolkit's former "Later" list, item 4: alpha layers, small strips
composed by the driver. `hvs` already rounds the Pi 5's corners with
pixel alpha, but only 0 or all of it, so they are as jagged there.

## What `hvs` gives

- **`premult`**, a buffer whose pixels have alpha, shown through by a
  stack: a shadow is one, and the HVS blends it as it fetches, with
  nothing for the CPU to do. Captions are shown so today.
- **A layer's opacity**, for a menu or a dialog that fades in, and for
  dimming: a black buffer at half opacity is what the screenshot's outside
  area wants ([0070](0070-screenshots.md)).
- **Parts of buffers**, so one picture of a shadow, painted once, serves
  every window at every size.

QEMU has none of this in hardware, so there the driver blends small
strips itself, and says so by another word: listing `alpha` would have
`showoff` ask it to fade whole screens.

## What a shadow costs the HVS

A plane takes one of 32 handles, and line memory (of 1,024 units) by its
width, whatever its height. Screens of the desktop, the bar and N windows,
each 1000 by 700 with a shadow reaching 24, planned by `stack_planned` on
the host, the pointer left out; at 4K everything is twice the size:

| Shadows | 1080p, 5 windows | 4K, 5 windows | The most that fit, of 8 tried, 1080p / 4K |
|---|---|---|---|
| none | 7 handles, 282 units | 7, 557 | 8 or more / 8 or more |
| one plane under each window | 12, 447 | 12, 887 | 8 or more / 6 |
| four strips round each | 27, 622 | refused | 6 / 3 |
| four strips round the front one | 11, 350 | 11, 693 | 8 or more / 8 or more |

One plane under a window is fetched on every line, hidden or not, which
doubles what 4K already fails to fetch in time
([0050](0050-hvs-crowded-lines.md)); a strip down each side adds 48
pixels a line. So the front window alone has a shadow, in strips. It is
also the one whose edge has to be seen over the others.

The strips come from one shared picture: the top and the bottom each two
layers, the left half from its left end and the right half from its right,
and a layer for each side: six handles where the table's four strips
take four, and the same line memory but for rounding. A resize then paints nothing and
shares nothing. The top and bottom strips reach under the window by its
corners' radius, or a corner's notch would show no shadow.

## Done when

- On the Pi 5 and on QEMU, windows have antialiased corners, and the
  window in front Adwaita's shadow.
- On QEMU a window's drag is no more than a quarter slower than before,
  by the restack's time in display.md's Limits.
- On a Pi 5 at 3840×2160, five windows dragged and resized have no list
  that leaves out a window for a shadow, and no frame over 25 ms by `hvs
  watch`.

## Steps

- [ ] **Smooth corners on the Pi 5**: `corners.l0` writes, for the pixels
  the corner's circle crosses, how much of each is inside as its alpha, 1
  to 254, beside the 0 of those it cuts. The coverage is a function beside
  `render.l0`'s `corner_cut`, tested against it. The planes do not change:
  `layer_cover` already leaves out a square as wide as the radius, so what
  is beneath is fetched there. Seen on a board.
- [ ] **What QEMU's blending costs**, measured before it is built: the
  shadow of a 1000 by 700 window, some 108,000 pixels, blended in L0 on
  the board under QEMU at scales 1 and 2, against the 9 ms a restack takes.
  If it is over a quarter of that, a shadow that is dropped while a window
  is dragged, or narrower; settled here.
- [ ] **Strips in `virtio-gpu`**: `premult` buffers taken, and a stack's
  layer of one shown at full opacity if one of its sides is at most 128 of
  the screen's pixels, listed as the ability `strips`, which `hvs` lists
  too. The driver blends each over what is beneath, from the clients'
  pages, into pages of its own, which 2D's backing names and 3D's textures
  hold; and again, only where they meet, after a `damage` beneath. A
  rounded corner's edge pixels go the same way. The plan is pure and
  tested on the host; `capture` gives the same pixels.
- [ ] **What may be left out**: a buffer marked as decoration, whose layers
  `stackfit` (0007) leaves out before any window's.
- [ ] **`wm`'s shadow**: libadwaita's, for the window in front, painted
  once at each scale into one buffer from its style sheet's numbers, and
  placed as above where the display lists `strips`; none round a maximized
  window. A press on it falls through but for the 6-pixel border. The
  screen tests that look beside a window change, each looked at.
- [ ] **On a Pi 5** at 1920×1080 and 3840×2160: "Done when"'s third point,
  and the corners and the shadow looked at over a light window and a dark
  one.

## Spec changes

- display.md: `strips`, how `virtio-gpu` composes them, decoration, and
  what a corner's alpha is on the Pi 5.
- desktop.md: the shadow, and which window has it.
- toolkit.md and desktop.md: the "no shadows" and square-pixel corner
  limits go; that a window behind has no shadow comes in.

## Log

- 2026-10-26: written from the toolkit README's "Later" list.
- 2026-12-29: steps written, over 0079's driver. The table's numbers are
  from a scratch test on the host; each screen was then planned again with
  its windows moved 10 pixels, beside itself, and took as many. No shadow
  has been on a board. Done when now has the shadow round the front window
  alone, on both boards, where it had every window's on QEMU.
