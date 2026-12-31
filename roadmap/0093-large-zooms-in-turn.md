# 0093: Large zooms one after another at 4K, and a refused slide that does not end the show

Track: Display · Status: active · Needs: 0078 (met), 0074 (met) · Spec: display.md, slideshow.md

## Why

A show made for 3840×2160 of six zooms, across photographs 5120 and 6000
pixels wide, ended at its third slide on a Pi 5, each time it was played
from its start:

```
PLAYER result: FAIL: the display refused 3 of 6, …: the screen's NV12 layers are too wide for the HVS's line buffer
```

Started with `end=off`, the player then powered the board off. Two things
are wrong:

- **The line buffer had room, but in two pieces.** A slide is planned
  beside the one still read, and `hvs` gave each the lowest units free.
  Of 1,024, the first zoom took 0 to 321 and the second 321 to 682. The
  third needs 361 with the second still read, and there were 321 free
  below it and 342 above.
- **One slide the display refuses ends the show**, though a photograph
  that cannot be read, or a zoom the player knows it cannot show, is only
  left out.

## Done when

- Photographs shown in turn, each beside the one before alone, are never
  refused for the line buffer while each takes at most half of it, by a
  host test over many widths; and that show's own widths by another.
- A slide whose first screen the display refuses is shown without its pan,
  and one refused without a pan is left out, the show going on, by host
  tests.
- That show plays round on a Pi 5 at 3840×2160.

## Steps

- [x] `hvs` gives line buffer from the outer end of the smallest free
  piece that holds a layer, so that what is free stays in large pieces
  (`units.l0`).
- [x] `showoff` goes on after a slide's first screen is refused.
- [ ] On a Pi 5 at 3840×2160: the show above, twice round.

## Spec changes

Made: display.md says which units of the line buffer a layer is given;
slideshow.md what a refused slide does, and in its Limits that a screen
refused later in a slide still ends the show.

## Log

- 2026-12-31: found on a Pi 5 with a BenQ PD2705UA at 3840×2160 and 60 Hz,
  the reason read from its serial line. `units.l0`'s own functions, given
  the widths, refuse the third at the same place. The two zooms before it
  showed 899 frames each in 15 s, the longest gap 18 ms.
- 2026-12-31: steps 1 and 2. Of 2,000 photographs in turn, of 1 to 512
  units each by a seed, the lowest units free refused 108 and the smallest
  piece none. Of 8,000 made-up shows at 4K, of zooms, fades and clips, a
  model of the two refused some screen of 881 and of 64, and 29 of those 64
  only as they are now. The first of a free piece's two ends alone, tried
  before it, refused 196. A refused slide goes back to the player as it was before it was
  asked for, as a refused stack leaves the screen unchanged, so its buffer
  is used again.
- 2026-12-31: by a review, a first stack refused with the last frame of the
  clip before in it is asked for again without at once: refused twice, it
  ended the show.
- 2026-12-31: on the Pi 5 at 3840×2160 the show played all six slides, the
  third among them, and began again: 93 s, 5,611 frames, no screen refused
  and every buffer given back. It was left 3 s into its second round, so
  the last step, twice round, is still to do.
