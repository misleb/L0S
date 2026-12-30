# 0091: A side-scroller, a small demo game

Track: Display · Status: idea · Needs: 0079 (met) · Spec: programs.md, display.md, testing.md

## Why

L0S has no game, and nothing that draws a new screen from what is pressed
at every refresh. A simple 2D side-scroller, full screen, one level, would
show what the display can do, and try what a slideshow does not: input,
motion and sound together, each within a frame.

Most of what it needs of the display came with
[0079](0079-one-pi5-display-driver.md), so that on a Pi 5 the HVS would
compose each frame and the game paint almost nothing:

| The game needs | What there is |
|---|---|
| The whole screen, and the desktop back after | `wm`'s `fullscreen` ([desktop.md](../spec/desktop.md)); F11 leaves a game that hangs |
| A level that scrolls | a `stack` layer shows a part of its buffer: a strip wider than the screen is drawn once, and each frame moves the part |
| Hills behind that move slower | more such layers, `premult` where they are seen through |
| A player, foes and coins | small `premult` layers placed anywhere, off the edges too; an animation's frames are parts of one buffer |
| Fades between screens | a layer's opacity |
| One screen a refresh, never torn | `stackdone`, which tells when each was shown |
| Keys held | a `KeyEvent` says pressed, released and repeated |
| Music and effects | `audio` mixes every stream open |

What is missing, or to be designed around:

- **QEMU.** `virtio-gpu` serves no `stack`, and nothing there blends. The
  game would paint its frames itself there, into buffers shown by
  `layers`, perhaps at a lower rate. [0007](0007-viewports-subsurfaces.md)'s
  first step gives it opaque stacks, enough for the level, not for sprites
  with clear edges.
- **Few layers.** The HVS has 32 handles and 1,024 units of line memory
  for the screen shown and the next, and a stack that does not fit is
  refused whole ([display.md, Limits](../spec/display.md#limits)). A row
  1920 wide takes 61 units, so a sky, two rows of hills and the level take
  244. Tiles must be painted into the strip, not be layers, and the
  sprites on the screen need a limit, those past it painted or left out.
- **No scaling of packed pixels.** Pixel art must be enlarged as it is
  loaded, until [0090](0090-hvs-scales-packed-pixels.md), which would also
  help at 4K. Nor is there a mirrored layer: a sprite that faces both ways
  is drawn both ways.
- **Whole pixels.** Only `nv12` layers start within a pixel, so slow hills
  move in steps of one.
- **The rate is not told.** `hvs` says `hz 0`, so the game moves by the
  clock, in steps of a fixed time, and not by counting frames.
- **Keys let go can be lost** if the game's port fills
  ([0076](0076-usb-input-holds-up.md)), so it must empty it every frame.
  There is no gamepad driver: the keyboard is the controller.
- **Sound's delay is not known.** How long after a jump its sound is heard
  has not been measured, and a stream has no volume of its own.

## Done when

- The game starts from the desktop, full screen, and gives the desktop
  back at its end: one level that scrolls, with something to run and jump
  on, something to avoid, something to collect, and an end.
- On a Pi 5 at 1920×1080 it shows a new screen at every refresh through
  the whole level, by its own count of tickets, with music and effects.
- On QEMU it can be played, if at a lower rate, and a screen test starts
  it, moves the player by the keyboard, and ends it.
- Its rules (motion, collisions, the level's reading, what is on the
  screen at a moment) are pure, with host tests: the same keys at the same
  times always give the same game.

## Steps

To be written. Two things to find out first: on a Pi 5, how many sprites
fit over a level and two rows of hills, and the time from a key to the
screen and to the speaker; and on QEMU, what rate frames painted by the
CPU reach.

## Spec changes

- programs.md: the game, and its app.
- display.md: a second program that asks for `stack`; what a board shows
  of many small layers.
- testing.md: its screen test.

## Log

- 2026-12-29: written, from the spec's account of `hvs` after 0079.
  Nothing of it is built or measured.
