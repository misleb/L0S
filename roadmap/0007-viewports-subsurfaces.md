# 0007: Source viewports and subsurfaces

Track: Display · Status: ready · Needs: 0079 (its step 6: met) · Spec: display.md, desktop.md, toolkit.md, slideshow.md, testing.md

## Why

The toolkit's former "Later" list, item 1 (`wp_viewporter`,
`wl_subsurface`). With them, a grid's body could scroll under a header
that stays still, with nothing painted but the rows that come in, by
pixels and not by whole rows
([toolkit.md, Limits](../spec/toolkit.md#limits)). At 4K a scroll of a
large view is what [0040](0040-paint-at-scale-2.md) still finds choppy.

## What `hvs` gives

**The viewport is there.** Each layer of a `stack` names the part of its
buffer it shows ([display.md](../spec/display.md#placing-fading-and-scaling)),
and `stack.l0` plans it. So this goal needs no new request of the display
for a part of a buffer, only a driver of the desktop's that serves
`stack`: [0079](0079-one-pi5-display-driver.md) on the Pi 5, and step 1
here on QEMU. What the stack lacks for windows:

- **Corners.** `hvs` rounds a buffer's own corners in a stack, not those
  of the part a layer shows.
- **Leaving out.** A stack is whole or refused. A desktop must go on.
- **A ring.** It has no `TOP`. Two layers of one buffer do it, or a body
  buffer taller than its view, moved by its part alone, which is one
  plane where a ring is two.

A picture comes with it: an `nv12` buffer or a clip's frame as a child
surface is a photograph scaled, or a video, in a window, with no pixel of
it painted. How `wm` passes such buffers and clips on is 0079's seventh
step, for a show full screen.

**One title bar buffer is not the way to more windows.** The 64 regions
that cap `wm` go one to each window whose title bar and frame it draws. A
buffer shared by all would do away with them, and with a frame as large as
the window; but each window is then five planes, its title bar, three
edges and its content, where it is two now, and the HVS has 32 for the
screen: with the desktop, the bar and the pointer, five windows take 28. A
window that draws its own header bar, as Files, Terminal and Fonts do, is
one plane, with no region or buffer of `wm`'s. So the limit is lifted by
having the toolkit's other apps do the same.

## Done when

- A layer can show a source rectangle of its buffer, on QEMU and the
  Pi 5, and `wm` draws the desktop so, looking as it did: every screen
  test's pixels unchanged.
- A client can place a child surface within its window, moved and changed
  in the same frame as the window's own damage.
- A grid's body scrolls by pixels under a still header, a wheel's step
  painting only the rows that come in; at 4K on a Pi 5 within a frame.
- `wm` can have more than 60 windows of the toolkit's open.

## Steps

- [ ] **`virtio-gpu` serves `stack`**, whole pixels and opaque: in 2D a
  row's runs start at the part's column and row, in 3D a copy's source
  does. It lists `can stack`; an opacity but 0 and 4095, or a part of
  another size, is refused as the protocol says. `showoff` opens its
  slideshows screen by `stack` alone but draws its box with alpha
  (`browse_why`), so it asks for `alpha` there too, and
  `tests/showoff.sh` stays as it is.
- [ ] **A stack for a desktop**: `shape` read by a stack, its corners
  those of the part a layer shows; and `stackfit`, a `stack` that leaves
  out what does not fit, as `layers` does, both listed as an ability,
  `desktop`. In both drivers, with host tests of two layers of one buffer.
- [ ] **`wm` on it**: its screen asked by `stackfit` where it is listed,
  whole buffers still. The pixels of `make e2e`'s screen tests are the
  same. A request is at most 4,096 bytes, some 90 layers in words, so `wm`
  leaves out windows wholly hidden past that, or the stack gets a form in
  bytes; settled here by a count.
- [ ] **Child surfaces**: `wm`'s `child`, a buffer of the client's placed
  in its window over the content and cut to it, with the part it shows;
  changes to it wait for the window's next `damage`, as a synchronized
  `wl_subsurface`'s do. The pointer goes to the window as before, `windows`
  and `capture` see it, and a child at a rounded corner is cut by it.
- [ ] **A scroller's body as a child**, for the grid first, in the window
  in front alone, as each costs a plane as wide as it is: a body buffer
  taller than its view, its part moved a pixel at a time, the rows that
  come in painted ahead. Any other window, and a display without
  `desktop`, paints as now.
- [ ] **The toolkit's apps draw their own header bars**: `ui_run`'s apps
  and Disks as `ui_run_csd`'s, so each window is one layer and none of
  `wm`'s regions. `draw` keeps `wm`'s. A test opens 70 windows.
- [ ] **On a Pi 5** at 1920×1080 and 3840×2160: five windows, a grid of
  1,000 rows scrolled by the wheel, its paints by `slow step` against
  0040's; and `hvs watch` with no frame over 25 ms.

## Spec changes

- display.md: `virtio-gpu`'s `stack`, `stackfit`, `shape` in a stack.
- desktop.md: `child`; the window limit, raised.
- toolkit.md: how a scroller scrolls; its whole-row limit gone for the
  grid; which apps draw their own header bars.
- testing.md: the tests above.

## Log

- 2026-10-26: written from the toolkit README's "Later" list.
- 2026-12-29: steps written, over 0079's driver and 0073's `stack`. "The
  title bars share one buffer" is taken out of Done when, and more than 60
  windows put in its place, for the planes it would take (above), counted
  from the layers and not run. That two or more layers can show parts of
  one buffer was tried on the host: three strips of one, planned and then
  planned again in another order, took three handles and 96 units of line
  memory both times.
