# 0082: The Pi 5's card read faster

Track: Storage · Status: ready · Needs: – · Spec: storage.md, pi5.md, programs.md, testing.md

## Why

`sdhci` moves every word of a card's sectors itself, on one data line at
25 MHz ([storage.md's Limits](../spec/storage.md#limits)), and `fs` asks
for a file one cluster at a time. That bus carries at most 3.1 MB/s. A
photograph is late in a show whose slides are short, and a clip
([0085](0085-slideshow-clips.md)) can need more than that a second.

The project the slideshow player came from changed both, and measured
them on one Pi 5. By DMA, raw reads went from 3.07 MB/s on one line at
25 MHz to 17.5 and 22.4 MB/s, in two runs, on four at 50 MHz. That alone
left a file of 9.8 MB, on clusters of 512 bytes, at 6.15 s; with `fs`
reading ahead too it took 1.07 s.
Its card was served read-only, so its writes have run on QEMU alone.

A fault in a driver's writes can damage a card's files. So reads and
writes land apart, and nothing here writes to a card that holds
something until a spare one has been written and read back.

## Done when

- A Pi 5 reads the same bytes as before by DMA, on four lines and at High
  Speed where the card and the controller offer them, and falls back to
  a slower way where they do not or where a read goes wrong.
- `fs` reads a file in order by runs of neighbouring clusters, and a
  write to the file is seen by every handle that read ahead of it.
- Files written to a spare card on a Pi 5 in the new modes read back
  the same, there and on another machine.
- The spec gives the speeds before and after, and how they were measured.

## Steps

- [ ] `fs` reads ahead: runs of neighbouring clusters, dropped when the
  file is written, all handles together keeping a bounded amount. No
  change to a driver.
- [ ] `sdhci` reads by ADMA2 where the controller lists it, into pages of
  its own, and by words otherwise. Writes stay as they are.
- [ ] `sdhci` takes four lines, then High Speed, at 3.3 V, each kept only
  if a read gives the same bytes after it as before, and goes down again
  on errors.
- [ ] A failed write is stopped and the card seen ready before any reset,
  and the slot goes out of use if it is not.
- [ ] A Pi 5 reads: sums of the same sectors both ways, and the speeds,
  with the card served read-only.
- [ ] A Pi 5 writes, on a spare card with nothing on it.

## Spec changes

- storage.md: how `sdhci` reads and which modes it takes, `fs`'s reading
  ahead, and the Limit on the card's slowness.
- pi5.md: `sdhci`'s row and its log lines.
- programs.md: `sdhci`'s row.
- testing.md: the new modules' tests and the QEMU cases.

## Not here

- 1.8 V and the faster modes it allows.
- `fs` serving others while the disk works
  ([0037](0037-fs-serves-during-disk.md)).

## Log

- 2026-12-23: written. To follow 0083's request to L0.
