# Feature request: the Raspberry Pi 5's H.265 decoder as regions, and its interrupt

Status: landed (L0 commit 3050d5b): the three regions and interrupt 130 as
asked, on which a Pi 5 decodes clips (L0S roadmap 0083)
Project: L0S, a microkernel in L0, running on QEMU's virt board and on a
Raspberry Pi 5 (L0S roadmap 0083, which 0084 needs)

L0S has a slideshow player, and on a Pi 5 a display driver for it,
`hvs-show`, that shows photographs by the HVS with no pixel copied. A
slideshow has short clips too. The BCM2712 decodes H.265 in hardware, into
a layout the HVS reads as it is, so a clip can be shown the same way. L0
gives no region over the decoder.

This asks for three regions and one interrupt.

## What could not be written

A driver that decodes a frame. It writes the decoder's registers, waits
for its interrupt, and maps the pages the decoder reads and writes, which
are scattered, one after another in an aperture of the IOMMU in front of
it, as `hvs` does with `iommu4`.

`probes/media/want.l0` opens what such a driver needs. L0's list of the
Pi 5's devices, `runtime/board/pi5-aarch64.devices` at d47d7cd, has none
of them, so each is refused there, as it is on the host:

```
regions: 0
```

And `l0_board_irq_exists` does not have interrupt 130, so nothing can wait
for the decoder to finish.

## The workaround actually used

None in L0S: a slide with a clip shows its still picture. Decoding H.265
on the CPU, in L0, has not been tried.

The change below has been tried, as a private patch over L0 d47d7cd, in
the project the slideshow player came from. On one Pi 5 (D0 silicon) the
regions opened, interrupt 130 arrived within 8 microseconds of each of
eight jobs' starts, and the 12 frames of a small clip, decoded through
`iommu2`, had every sample as `ffmpeg` gives it.

## Smallest change that would help

**Three regions on the Raspberry Pi 5**, device memory like the others:

| Base | Bytes | Device |
| --- | --- | --- |
| 0x1000800000 | 0x10000 | the H.265 decoder, `brcm,bcm2712-hevc-dec` |
| 0x1000840000 | 0x1000 | its interrupt control |
| 0x1000005100 | 0x80 | `iommu2`, the IOMMU in front of it |

**And one interrupt**, 130, the decoder's: the GIC's SPI 98, level, high.
The driver ends it at the device before `interrupt_done`, as `disp_intr`'s
does.

These are the places in Raspberry Pi's Linux, `rpi-6.18.y`,
`bcm2712-ds.dtsi`: `codec@800000`, whose `reg` is the first two and whose
`interrupts` is `GIC_SPI 98`, and `iommu@5100`. All three are in the boot
map's block 64, where `sdio1` and `iommu4` already are. `iommuc`, the
cache `iommu2` shares, is a region already, and so is the mailbox, by
which the driver turns the decoder's clock on.

The host sets nothing up. What the registers mean, which bits say a job is
done, and the clock are the driver's to know, and need no place in L0's
spec.

Two of L0's tests say that these are not given, and change with it:
`tests/virt/pi5/hvs.l0` opens `iommu2` as a range that is no region, where
`iommu5` can stand alone, and `tests/virt/pi5/hvs_eof.l0` takes 130 as an
interrupt that is none, where 131 can.

## Which deliberate restriction this breaks

None that the HVS and `dma40`'s channel do not already. The decoder
reaches memory by DMA, at the addresses `iommu2` is given, so a program
that opens the two can have any memory read or written, as one that opens
the HVS and `iommu4` can. The kernel says who opens them: in L0S, a
program its inittab flags `dev`.

`iommu2` also stands in front of the camera's image processor,
`pisp_be`, which is no region and which L0S does not use.

## Alternatives considered

- **The decoder without `iommu2`.** Then its buffers must each be one run
  of physical memory, and a frame's number says nothing of where it is.
  That was the reason for `iommu4` too.
- **Polling, with no interrupt.** It would work. But a decoder and the
  display share one program, whose one wait is a message; a poll would
  wake it many times a frame for nothing.
- **Devices from the device tree**, rather than a list in L0. A larger
  change, and one for L0 to choose. This asks only for the list as it is.

## How it will be checked

On a Pi 5: `want.l0`'s three opens give `regions: 3`, a range past each
one's end is refused, and interrupt 130 can be bound. That it arrives, and
that the frames are right, is for the driver's own steps (L0S roadmap
0083).
