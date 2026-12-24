# 0082: The Pi 5's card read faster

Track: Storage · Status: done · Needs: – · Spec: storage.md, pi5.md, programs.md, testing.md

## Why

`sdhci` moves every word of a card's sectors itself, on one data line at
25 MHz ([storage.md's Limits](../spec/storage.md#limits)), and `fs` asks
for a file one cluster at a time. That bus carries at most 3.1 MB/s. A
photograph is late in a show whose slides are short, and a clip
([0084](0084-slideshow-clips.md)) can need more than that a second.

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

- [x] `fs` reads ahead: runs of neighbouring clusters, dropped when the
  file is written, all handles together keeping a bounded amount. No
  change to a driver.
- [x] `sdhci` reads by ADMA2 where the controller lists it, into pages of
  its own, and by words otherwise. Writes stay as they are.
- [x] `sdhci` takes four lines, then High Speed, at 3.3 V, each kept only
  if a read gives the same bytes after it as before, and goes down again
  on errors.
- [x] A write is answered once the card says it is down. A failed one is
  stopped and the card seen ready before the card is reset, and the slot
  goes out of use if it is not.
- [x] A Pi 5 reads: photographs with the card served read-only, then sums
  of files, and the speeds.
- [x] A Pi 5 writes, on a spare card with nothing of value on it.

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

- 2026-12-23: written. To follow L0's part of 0083.
- 2026-12-23: step 1, on the host: a file of 65,537 bytes on neighbouring
  clusters of 512 bytes takes 3 disk requests, from 129, and one whose
  clusters are scattered as many as before.
- 2026-12-23: step 1, on a Pi 5, `sdhci` unchanged: the same twelve
  photographs of 1.0 to 9.8 MB each load in 9 to 13% less time, at 2.5 to
  2.8 MB/s from 2.3 to 2.5. The bus, 3.1 MB/s at most, is what is left.
- 2026-12-23: step 5, on a Pi 5, the card read-only on four lines at
  50 MHz by ADMA2: twelve photographs of the same shows load in 0.10 to
  0.71 s, at 11 to 14 MB/s from 2.5 to 2.8, and look right.
- 2026-12-23: steps 2 to 4, on QEMU: `tests/sdhci.sh`, seven modes and
  the timing client. Neither recovery, from a read by DMA gone wrong or
  from a failed write, has been seen on a board: unit tests decide them.
- 2026-12-23: step 6, on the same Pi 5 and a spare card, on four lines at
  50 MHz: `write-bench` wrote six files of 1 byte to 9.8 MB, one replaced,
  one added to, and removed a seventh; then wrote runs of 1 to 128
  sectors, 4.2 MB, outside the volume, and put back what was there. All
  read back the same, by DMA, and the files again after the power was cut. On a Mac
  the files were what `check_written.py` works out, the shows beside them
  had not changed, and `fsck_msdos` found nothing wrong. 9.8 MB took
  1.11 s to write, 8.9 MB/s, and 0.53 to 0.57 s to read, 17 to 18.5. The
  board was not asked to read by words for comparison: the driver does
  that itself before it keeps a mode. Reviews found, and tests now hold,
  that a write's answer waits for the card's own word, both the stop's and
  CMD13's, and that recovery takes no other card for the one it had.
  Neither recovery has yet had an error to run on, on a board.
- 2026-12-23: with photographs read in a fifth of the time, a slide that
  moves held one frame too long as the next came in: `hvs-show` looked up
  all 10,240 pages of a buffer it had mapped already, 13 ms, and cleaned
  them all, 6 ms. It now looks up none and cleans those the photograph is
  in. On the same Pi 5 six slides then moved for 9 s each with a new frame
  at every refresh, 540 of 540, where each had missed one, and looked
  smooth.
