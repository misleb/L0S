# 0091: A side-scroller, a small demo game

Track: Display · Status: ready · Needs: 0079 (met) · Spec: programs.md, boot.md, display.md, testing.md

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
- **Scaling blurs, and is not proven.** `hvs` now enlarges packed pixels
  up to four times ([0090](0090-hvs-scales-packed-pixels.md)), but between
  pixels, by a filter, so pixel art with sharp edges is enlarged as it is
  loaded. It takes line buffer too, 1,024 units for the screen shown and
  the next: 240 for a row of 1,920 seen through. No board has been seen to
  do it. At 4K it lets the game keep its 1920×1080 pixels, as a show does.
- **No mirrored layer.** A sprite that faces both ways is drawn both ways.
- **Whole pixels.** Only `nv12` layers start within a pixel, so slow hills
  move in steps of one.
- **The rate is not told.** `hvs` says `hz 0`, so the game moves by the
  clock, in steps of a fixed time, and not by counting frames.
- **Keys let go can be lost** if the game's port fills: `usb-hid` no
  longer loses one ([0076](0076-usb-input-holds-up.md)), but `wm`, which
  passes keys on, does ([0092](0092-key-releases-not-lost.md)). So the game
  empties its port every frame. There is no gamepad driver: the keyboard is
  the controller.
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

The game is an app, `user/apps/scroller`, each part a file with its tests.
The rules come first, as they need no display; QEMU can be played before
the Pi 5's layers are tried.

- [ ] **The level** (`level.l0`): a text file in the app's bundle, a
  character a tile, read into its size, its ground, where the player
  starts, the foes, the coins and the end; or why it is refused, with the
  line. The one level, checked by a host test as the bundles' manifests
  are.
- [ ] **The rules** (`rules.l0`): the state and one step of a fixed time,
  1/120 s, in whole 64ths of a pixel, from the keys held: run, jump, fall,
  stand, a foe touched, a coin taken, the end reached. The clock says how
  many steps are due, at most a few at once, so a stall slows the game and
  does not throw the player through a wall. Tests: a jump's height and
  length pinned; the same keys at the same steps give the same state; in
  some hundred runs of random keys the player is never inside the ground;
  and one list of keys plays the level to its end.
- [ ] **The screen at a moment** (`scene.l0`): the state as layers, bottom
  first: sky, two rows of hills each slower than the last, the level's
  strip, coins, foes, the player. A strip is at most 8,192 pixels wide, so
  a longer level is several, two of them on the screen at a time at most.
  Its line memory is added up, and sprites past the room are left out, the
  player never. Tests: the layers of a few moments as text, and the sum
  within bounds at every step of the run above.
- [ ] **Its pictures** (`art.l0`): tiles, hills and sprites, drawn for this
  and kept as text or images in the bundle, painted once into the strips
  and a sheet of sprites, enlarged and both ways round, `premult` where
  they are seen through. A `preview` of them on the host.
- [ ] **Playable on QEMU** (`scroller.l0`): the full-screen window, its
  keys, Esc to pause and to end, and the scene painted by the CPU into two
  buffers shown in turn by `layers`, only what changed if the whole is too
  slow. It says at its end how many screens it showed, how long that took
  and the longest gap. Measure the rate here, and write it in the Log.
- [ ] **By layers on the Pi 5**: where the display lists `stack`, `alpha`
  and `stackdone`, the scene is asked as a stack and nothing is painted,
  two screens on their way at a time as `showoff` has. If a stack is
  refused, that screen is asked again without its sprites, and it says so.
- [ ] **Sound** (`noise.l0`): a tune and four effects (jump, coin, hurt,
  end) made as samples, mixed by the game into one stream of `audio`'s, as
  a stream has no volume of its own, with as little queued as does not
  break up. No sound device is no failure.
- [ ] **The app and its test**: the bundle, its icon, the launcher, and
  `tests/scroller.sh`, which starts it, holds Right, sees the level move,
  jumps, and ends it with the desktop back.
- [ ] **A Pi 5 at 1920×1080**: the whole level at every refresh by its own
  count; how many sprites fit before a stack is refused; and, filmed, the
  time from a key to the screen and to the speaker. Then at 4K, enlarged,
  once 0090 has been seen there.

Not in it: more levels, a score kept, a gamepad, two players.

## Spec changes

- programs.md: the game's files; boot.md's Apps table: its bundle.
- display.md: a second program that asks for `stack`; what a board shows
  of many small layers.
- testing.md: its screen test.

## Log

- 2026-12-29: written, from the spec's account of `hvs` after 0079.
  Nothing of it is built or measured.
- 2026-12-29: its steps, after 0076 and all of 0090 but its board run.
  The two unknowns, how many sprites fit and the time from a key to the
  screen and the speaker, are measured by the last step, and the scene's
  limit on sprites is worked out from the driver's numbers until then.
