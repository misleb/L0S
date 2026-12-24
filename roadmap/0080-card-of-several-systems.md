# 0080: A Pi 5 card of several systems, and the way back between them

Track: Pi 5 · Status: ready · Needs: – · Spec: pi5.md, slideshow.md, programs.md, testing.md

## Why

A card can hold L0S beside Raspberry Pi OS, each on a boot partition of
its own, and the Pi's firmware chooses between them. The slideshow
player's menu has Back to Raspberry Pi OS, which sets the firmware's
try-once flag and restarts
([slideshow.md](../spec/slideshow.md)). It does not look for a system to
go back to first. On a card with none, as `make pi5-card` makes it, the
board then boots nothing until its power is cut, as seen on a Pi 5
([slideshow.md's Limits](../spec/slideshow.md#limits)).

What the try-once flag starts is set in one of two ways, by files on the
card:

- **`autoboot.txt`**, on the first FAT partition, says which partition
  boots. With `tryboot_a_b=1` the flag starts the partition its
  `[tryboot]` section names, by that one's own `config.txt`:

  ```
  [all]
  tryboot_a_b=1
  boot_partition=2
  [tryboot]
  boot_partition=1
  ```

- **`tryboot.txt`**, on the partition that boots, read in place of its
  `config.txt`, where there is no `tryboot_a_b=1`.

So the menu cannot look for `tryboot.txt` alone: a card of the first kind
has none, and there the way back works.

The first kind has run on one Pi 5, with the bootloader of 2026-12-02, in
the project the player came from. Its card was GPT: Raspberry Pi OS's
`bootfs` and `rootfs`, three FAT32 partitions of 64 MB for L0S's systems,
and one named `data` for what they share. A plain start and Restart gave
the player, and Back to Raspberry Pi OS gave that. On GPT the firmware
counts only the partitions of FAT's type, so the card's third, after
`rootfs`, is its 2; a `boot_partition=3` there found an empty partition,
and the firmware fell back to partition 1.

`install` writes a card of one system
([pi5.md](../spec/pi5.md)), and [0068](0068-first-stage-everywhere.md) is
about what its initramfs holds, not about which system boots.

## Done when

- The spec says how a card of several systems is laid out, which one
  starts, how the flag chooses the other, and how the firmware counts
  partitions.
- Such a card can be made by following the spec, on a blank card, without
  touching a card that holds something.
- Back to Raspberry Pi OS is offered where the card has a system for the
  flag to start, by either file, and where it has none the menu says so
  and nothing restarts. The reading of both files is tested on the host.
- On a Pi 5, with a card of each kind and one with neither: the choice
  goes to Raspberry Pi OS and a plain restart comes back, or it is not
  offered.

## Steps

- [ ] **What the flag would start**: a pure reader of `autoboot.txt` and
  `tryboot.txt`, in a file of its own with its tests: the partition the
  flag starts, or that there is none, or that the files do not say. Its
  sections and defaults are taken from Raspberry Pi's documentation.
- [ ] **The menu asks it**: `showoff` reads the two files from the card's
  mounted volumes. How it knows which volume the firmware reads them from
  is settled here, as is what it does when that volume is not mounted: the
  choice stays, with a warning, or goes. The limit in slideshow.md goes.
- [ ] **The card**: the layout, and a way to make it on a blank card.
  Whether that is `install`'s, a tool's under `tools/`, or steps in
  pi5.md is for L0S's maintainer to say first, as `install` lays out cards
  of its own.
- [ ] **Run on a Pi 5**, on a spare card, with the serial line kept.

## Spec changes

- pi5.md: a card of several systems: its partitions, `autoboot.txt`, the
  try-once flag, and how the firmware counts partitions.
- slideshow.md: when the menu offers Back to Raspberry Pi OS; the limit
  goes.
- programs.md: `showoff`'s row, and the tool's if there is one.
- testing.md: the reader's tests.

## Log

- 2026-12-23: written, from a step of [0078](0078-hvs-stacks.md) that
  looked for `tryboot.txt` alone, which would have hidden the choice on a
  card that goes by `autoboot.txt`.
