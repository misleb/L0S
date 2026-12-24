# 0083: L0 gives the Pi 5's HEVC decoder to a program

Track: Pi 5 · Status: ready · Needs: – · Spec: pi5.md

## Why

The Pi 5 decodes H.265 in hardware. A driver for it
([0084](0084-hevc-decoder.md)) needs the decoder's registers, its
interrupt, and the IOMMU through which it reaches memory. L0 gives none
of them: opening them fails with `no device there`. L0 is changed in its
own repository, by a request from here, as it was for the random number
generator
([REQUEST-pi5-rng.md](../probes/driver/REQUEST-pi5-rng.md)).

The project the slideshow player came from has the change as two private
patches over L0 `d47d7cd`:

| What | Address | Bytes |
|---|---|---|
| the decoder's registers | 0x1000800000 | 0x10000 |
| its interrupt control | 0x1000840000 | 0x1000 |
| `iommu2` | 0x1000005100 | 0x80 |
| its interrupt | 130 | |

With them a program on a Pi 5 opened the regions, bound the interrupt and
decoded a clip whose every sample was right.

## Done when

- `probes/media/REQUEST-pi5-hevc.md` says what could not be written and
  the smallest change that would help, and L0 has landed it.
- On a Pi 5, with that L0, a program opens the three regions and binds
  the interrupt, and the ranges beside them are refused.

## Steps

- [ ] The request. It asks for the regions and the interrupt alone: how
  the decoder is driven is L0S's to know, not L0's. It says that a
  program given the decoder and its IOMMU can reach memory by DMA, as
  one given the HVS's can.
- [ ] The change in L0, in L0's repository and by its own process, with a
  roadmap number that is free there.
- [ ] The three opened on a Pi 5 by L0S, built with that L0.

## Spec changes

- pi5.md: the decoder, its interrupt and its IOMMU among the devices L0
  gives.

## Log

- 2026-12-23: written.
