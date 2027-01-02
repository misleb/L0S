# 0094: Network data stays bytes, in shared memory, from the card to the program

Track: Network · Status: active · Needs: – · Spec: network.md, syscalls.md, programs.md, testing.md, storage.md, kernel.md

## Why

When this goal was written, a file sent to a Pi 5 over SSH came at 1.3
MB/s, and went back at 0.9; plain TCP to a program that throws the data
away came at 2.2 to 3 MB/s, with `inet` 80 to 86% of a CPU. The cable, the
adapter and the board carry 106 MB/s under Raspberry Pi OS, and L0S's own
encryption does some 30 MB/s there. A show of 2.6 GB took over half an hour
([0088](0088-shows-over-the-network.md)). The first four steps brought the
file to 5.4 to 5.7 MB/s and plain TCP to 10; the Log has each run.

Most of the time went in lists. `inet` made each segment's data a
`(list int)`, a cons cell a byte, and turned it back into bytes to put it in
its owner's ring. For a segment of 1460 bytes, timed on a Pi 5 then:

| Step | Time |
|---|---|
| Read the segment, its data made a list (`tcp_of`; its checksum is 5 µs of it) | 41 µs |
| Take it in (`tcp_arrive`) | 273 µs |
| Make its data bytes again, for the ring (`tcp_got`) | 40 µs |
| Build the acknowledgement | 14 µs |

That was some 370 µs, so 4 MB/s at the most. `bytes_slice` of the same data
takes 0.1 µs.

The rest was in how the data travelled. Only one step was shared memory:

| Step | When this goal was written |
|---|---|
| The card's driver to `inet` | the whole frame in a message, `frm` |
| `inet` to the connection's owner | shared: a ring of 64 KB each |
| The owner to `inet` | the data in a message, `write` |
| `inet` to the card's driver | the whole frame in a message, `send` |

## Done when

- No message between a network driver, `inet` and a connection's owner
  holds a TCP connection's data: messages say where in shared memory it
  is, how much, and when it is done with. Host tests pin the messages.
- `inet` holds no segment's data as a list, received, held out of order or
  waiting to be sent.
- On a Pi 5, plain TCP comes at 20 MB/s or more, and a file by `sftp` at
  10 MB/s or more, read back identical. Timed after the first four steps,
  they come at 10 and 5.4 to 5.7; both aims stand, for the steps left.
- What works today still does: the network's e2e cases pass on QEMU, a
  client that knows only today's requests among them.

## Steps

- [x] **What comes is bytes in `inet`.** A segment's body, what is held out
  of order and what goes in the ring are bytes and ranges of them
  (`segment.l0`, `tcp.l0`, `tcpstack.l0`), with no change to any protocol.
- [x] **An interrupt's notice is never dropped.** The kernel queues it on
  its driver's port though that is full (`irq_queue_limit`, `ipc.l0`).
- [x] **A window the queues hold.** `inet` offers 32 KB, 23 segments, where
  it offered 64 KB, 45, and `gem`'s ring and a port hold 32.
- [x] **Timed on a Pi 5 again**: a segment's steps, plain TCP and a file.
- [x] **What is sent is bytes in `inet`**: the send queue, and the datagram
  and frame built from it, as pieces joined only where they are written.
- [x] **Frames received in shared pages.** `nic` takes a `share`, which
  shares its pages of frames with its sender: a notice names a frame's
  place and length, and the sharer says when it is done with it. Served
  by `gem` and `virtio-net`. `inet` copies each frame out once before it
  checks it, and its data once more, into the owner's ring.
- [x] **Data sent in shared pages.** A connection's owner puts what it
  writes in two pages shared with `inet` (`sending`, `put`), and `inet`
  builds frames in pages shared with the driver.
- [x] **`gem` keeps up.** It waits for no frame it sends, but gives the GEM
  what there is in batches, and `inet` acknowledges every second segment,
  not every one. It has 64 receive buffers.
- [x] **On the Pi 5**: `gem`'s sharing and batches seen to work there, and
  plain TCP and a file timed again.
- [x] **`fs` writes faster**: a RAM volume's sectors in place, 64 KB a
  disk request, a write answered before the disk has it, and `sshd`
  delivering 64 KB at a time.
- [x] **CPU 0 shared out**: the kernel hands a process that computes while
  a device waits to another CPU, as `sshd` does deciphering a file.
- [x] **The card written by DMA**: `sdhci` writes by ADMA2, as it reads,
  and reads its first writes back. On a Pi 5 it takes a tenth of the CPU
  time, and the card no less of its own.
- [x] **A file at 10 MB/s, each way, on the card's volume too.** 10.7 to
  11.0 onto the card of a Pi 5 and 13.2 to 13.6 off it, with no frame
  lost: RP1's DMA has its priority in memory, a connection holds 32 KB
  unacknowledged, and the CPU is set to 2.4 GHz.
- [ ] **A show sent** to the Pi 5, and timed.

## Settled before frames were shared: two segments

The question was whether the data is to be in one segment of memory all
the way from the driver through `inet` to the program, with no copy at
all, or in two, the driver's frames shared with `inet` alone and a ring
for each connection. One segment saves a copy, but a program given the
driver's frames could read every other program's. Two keep connections
apart, and that is what was built. On a Pi 5 a copy of a segment's 1460 bytes within `inet`'s own
memory takes 0.1 µs or less, next to the 9.5 `inet` takes to read a segment
and take it in, which speaks for two. Still to time is the copy out of a
page shared with the driver, which may be slower memory to read.

## Spec changes

- network.md: the Pi 5's figures, as they change. The rest is in the spec.

## Log

- 2026-12-31: written from timings on a Pi 5 of 8 GB, wired to a Mac by a
  USB adapter that carried 106 MB/s to the same board under Raspberry Pi
  OS. Shared memory from the driver through `inet` to the program, with no
  raw data in messages, as asked.
- 2026-12-31: what comes is bytes in `inet`, sending as it was. On a Mac a
  segment of 1460 bytes takes `inet` 7.5 µs, where it took 78: read 2.6
  (10.3), taken in 1.9 (55), made bytes again no more (9.9), acknowledged
  3.0 (3.0). A length a peer made up cannot ask for bytes that are not
  there (`bytes_cut`), which would end `inet`. The code before and after
  gave the same answers to 400,000 random events on 7,500 connections and
  to 375,000 segments of random bytes.
- 2026-12-31: on a Pi 5, a segment read in 4.5 µs and taken in 5.0, and
  plain TCP at 10 MB/s, but a file over SSH at 0.2 to 0.5, and pings of an
  idle board at up to 0.5 s, `gem`'s look at the link. The kernel dropped
  an interrupt's notice when the port it is bound to was full, and as its
  driver never acknowledged it, the interrupt never came again; seen so
  on QEMU with the clock's interrupt, and taken to be what `gem` met once
  `inet` was fast enough to fill its queue. Now the notice has room of its
  own. To be timed on the Pi again.
- 2026-12-31: on the Pi with the notice kept, pings stay under 1 ms after
  transfers and plain TCP comes at 9.9 MB/s, but a file over SSH at 0.5 to
  0.6: a burst past what the queues hold is lost, and is sent again a
  segment every 230 ms. With the Mac held to 16 to 40 KB unacknowledged,
  the same file came at 3.7 to 4.0 MB/s, five times of five.
- 2026-12-31: on the Pi with the window of 32 KB, an 8 MB file over SSH
  comes at 5.4 to 5.7 MB/s, three times of three, read back identical,
  where it came at 1.3 before this goal. Plain TCP comes at 10 MB/s with
  nothing sent again, as the Mac counts it, `inet` at 9% of a CPU by `ps`
  where it was at 80 to 86, and pings stay under 1 ms before and after. The
  file goes back at 1.1 MB/s: sending is as it was, 129 µs of `inet`'s a
  full segment.
- 2027-01-01: the four steps of sending and sharing, on QEMU and the host's
  tests alone. No message holds a connection's data now, but where there
  are no pages for it: a connection with no ring, a client that asks for no
  sending pages, and a frame sent when every shared slot is taken. Two
  things differ from what was planned. `inet` does not read a frame where
  it lies: it copies it out first, so that a driver that wrote to it
  meanwhile could not change what had been checked. And what an owner sends
  goes in two pages it fills anew each time, not a ring, as `inet` takes its
  copy before it answers. `gem` starts a batch only once the last is over,
  as its descriptors share cache lines the GEM writes to, and sends nothing
  between the two; whether that gap shows is for the Pi to say. A temporary
  `inet` that would not share passed the same network cases by messages.
  The window is still 32 KB: a larger one wants more than 32 messages'
  room in a port, or more frames a notice, and `virtio-net` has 16 buffers.
- 2027-01-01: on a Pi 5 running the release with all of it, wired to a
  Linux machine, `inet` says its card's frames are shared. Plain TCP of 32
  MB comes at 24.4 to 24.6 MB/s to a program that throws it away, and goes
  at 17.5, three times of three each way with nothing sent again; `net echo`
  carries 11.3 each way at once, identical. So the aim of 20 is met. Pings
  are 0.11 to 0.22 ms before and after, and `gem` never restarted. By
  `sftp`, less the 0.1 s of logging in, every copy identical:

  | Volume | File | To the Pi, MB/s | Back, MB/s |
  |---|---|---|---|
  | `tmp`, in memory | 8 MB | 5.4 to 6.6 | 8.2 to 8.3 |
  | `tmp`, in memory | 16 MB | 3.9 to 5.1 | 8.2 |
  | `data`, on the card | 8 MB | 2.6 to 3.3 | 5.8 |

  Back was 1.1. To the Pi is no better than it was, short of the aim of 10:
  as 16 MB went to `tmp`, `fs` had 84% of a CPU, `sshd` 11, `inet` 6.5 and
  `gem` 3.8, and the sender spent 99% of its time waiting for the window
  to open. Six segments of it were sent again.
- 2027-01-01: `fs`'s writes. On `tmp` each copied the whole map of the RAM
  store's sectors, so a file slowed as it grew: 32 KB took 340 to 600 µs on
  the host, and now 21 to 37, whatever the file's size. The card takes 3.9
  ms to write 16 KB or 32, and 5.5 to 7.2 for 64, so `fs` now asks for 64 KB
  at once and answers a write before the disk has it; a write that then
  fails is said by the next or by the close. On the Pi 5 a program there
  writes the card at 9 to 11.8 MB/s in 64 KB pieces, where it was 7.2 to
  8.4, and one that pauses 4 ms between them loses little by it: 6.3 to 7
  ms a piece. By `sftp`, less the 0.1 s of logging in, every copy
  identical:

  | Volume | File | To the Pi, MB/s | Back, MB/s |
  |---|---|---|---|
  | `tmp`, in memory | 8 MB | 16 | 12 to 13 |
  | `data`, on the card | 8 MB | 4.4 to 6.2 | 7.9 |
  | `data`, on the card | 32 MB | 5.7 to 6.6 | 5.8 to 6.8 |

  A file too big for `tmp` is refused, by a write and by the close. Onto
  the card 64 KB takes some 10.5 ms, where the card needs 5.7 and `tmp`'s
  whole path 4.4: `ps` has `sshd` at 35% of a CPU, `fs` 28, `inet` 19 and
  `sdhci` 19, mostly on CPU 0, which is about all of it. That they wait
  for each other there is a guess, not yet tested.
- 2027-01-01: CPU 0. As a file went to the card, `uptime` had CPU 0 84 to
  94% busy, the kernel's own share with it, and CPUs 1 to 3 at 16% or
  less: every process whose last run is brief runs on CPU 0, and `sshd`,
  which deciphers 32 KB in 1.6 ms, was never seen to run longer, as only a
  turn the timer ends is timed. Now one whose turn there a device
  interrupts 1 ms or more in is heavy for 50 ms, and runs elsewhere. Tried
  first on QEMU with `tools/cputimes`, four CPUs, medians: making every
  turn of 1 ms heavy took `t-install` from 3.04 s to 3.84, `t-boot` from
  5.75 to 8.16 and `t-spin` from 0.59 to 1.59; an interrupt 500 µs in, 3.24,
  6.25 and 0.59; 1 ms in, 3.04 and 5.85 (`t-spin` and `t-ping` not timed
  again). On the Pi 5, less the 0.1 s of logging in, three of each, every
  copy identical:

  | Volume | File | To the Pi, MB/s | Back, MB/s |
  |---|---|---|---|
  | `tmp`, in memory | 8 and 25 MB | 22.5 to 26 | 12.9 to 13.3 |
  | `data`, on the card | 8 and 25 MB | 5.6 to 7.8 | 5.8 to 8 |

  CPU 0 is then 55 to 58% busy and the kernel 12, CPU 1 52 to 59 and CPU 2
  35 to 37.
- 2027-01-01: where the card's time goes, by a program on the Pi 5 that
  asks `sdhci` and `fs` directly. Reads are at the bus's limit: 64 KB in
  2.97 ms, 22 MB/s of the 25 that four lines at 50 MHz carry, with 0.16 ms
  of `sdhci`'s CPU. Through `fs` a file is read at 18.2. A file is written
  at 10.7 to 11.3, 64 KB in 5.8 to 6.1 ms, of which `sdhci` computes for
  2.06, moving each word to the controller, and `fs` for 0.81; the bus
  needs 2.6. So writing by ADMA2, as reading does, frees up to 2 ms; how
  much of it overlaps the bus is not known until it is tried. A file sent
  from the card, 5.8 to 8 MB/s, is what 18.2 off the card and then 13 over
  SSH give one after the other, 7.6: `fs` reading the next piece while the
  last is sent would gain there, not a faster driver. 1.8 V, for up to 104
  MB/s, needs `gio_aon`'s pin 3, which L0 gives no region for.
- 2027-01-01: `sdhci` writes by ADMA2. The client's bytes are copied into
  the driver's own pages, as a read's are copied out. Until one of more
  than a page is found right, each write is read back and compared before
  it is answered; one that differs is made again by PIO, and one that
  fails is reported and the driver goes on by PIO. `tests/sdhci.sh` has
  two modes more, writing by 32-bit descriptors and by words. Both ways
  out were seen once on QEMU, with drivers made to fail: the card held
  what was written and nothing else had changed. Not yet run on a board.
- 2027-01-01: writes by ADMA2 on the Pi 5, with the same program as
  before. 64 KB of a file takes 5.6 to 6.4 ms, 10.3 to 11.8 MB/s, where by
  PIO it took 5.8 to 6.1: no faster. `sdhci` computes for 0.15 to 0.21 ms
  of it, from 2.06. So moving the words overlapped the bus, and what is
  left beside the bus's 2.6 ms and `fs`'s 0.5 is the card's own, some 3 ms
  a command. Over SSH files of 8 and 25 MB reach the card at 7.4 to 8.1
  MB/s, from 5.6 to 7.8, and come back at 7.9 to 8. Seven copies were
  identical, and the log has no failed transfer.
- 2027-01-01: larger writes and reading ahead in `fs`, on the Pi 5. `fs`
  holds a handle's writes back and makes up to 256 KB of them as one. A
  program there writes a file at 12.5 to 14.3 MB/s, from 10.3 to 11.8,
  but a file over SSH came at 2.8 to 6.5, from 7.4 to 8.1, where the
  same path carries 14 into memory: `fs` served nothing for the 20 ms the
  card takes over 256 KB, and `inet`'s window is 32 KB, so the network
  waited for the card instead of overlapping it. Now `fs` goes on taking
  the handle's writes while the disk is at the last. Files sent back were
  no faster, 8.1: the file's clusters had a break in them, after which
  runs ended inside each 64 KB read, and `fs` reads ahead only where the
  two end together. Runs now end at multiples of 32 KB in the file. Every
  copy was identical and no transfer failed. Both changes are still to be
  timed on the board.
- 2027-01-01: for 1.8 V, read on the Pi 5 and changed nowhere: `gio_aon`'s
  pin 4, the card's power, is an output and high; pin 3, which chooses
  1.8 V, is an output and low; and the controller's second capabilities
  word is 0x8000A527, so it offers SDR50, tuned first.
- 2027-01-01: the fixed `fs` timed on the Pi 5. A program writes a file at
  13.7 to 15.2 MB/s and reads it at 20, but one over SSH comes at 1.3 to
  3.9, where into memory it still comes at 14. Frames go missing before
  `gem` sees them while the card is busy: 94 of 6900 sent as UDP in one
  stretch as a file was written, none in the others nor with the card
  idle. Each loss held a connection up for 200 ms or more: `inet` held 16
  segments past a gap where 23 may come, dropped the rest, and told
  nothing of what it held, so Linux took the order to be loose, no longer
  sent again early and waited for its timer. `inet` now holds 64 and tells
  of them (SACK). With QEMU on a Linux tap that loses 2% of what goes in,
  3 MB there and back takes 1.85 s, from 6.30 with 15 timeouts, and 1.86
  with no loss, before or after. Why the frames go missing is not known;
  `gem` now logs what the GEM's own statistics say. Files go back at 7.9
  MB/s from memory as from the card, so the card no longer limits that
  way: `sshd`, `inet` and `gem` take turns, a connection holding 16 KB
  unacknowledged at most. SACK is still to be timed on the board.
- 2027-01-01: SACK timed on the Pi 5. Files come onto the card at 8.2 to
  9.3 MB/s over SSH, from 1.3 to 3.9, with no timeout, and go at 7.8 to
  8.1. The GEM's statistics say every lost frame overran its receive
  buffer, so memory took frames too slowly while the card's controller
  used it, 4 to 47 in each half second of writing; none lacked a
  descriptor. `gem` had never set how many writes the GEM may have under
  way, `cdns,aw2w-max-pipe`, which Linux sets to 8: it does now. If
  frames are still lost, the PCIe controller's `brcm,vdm-qos-map` is
  next, which Linux sets for RP1 and L0S does not.
- 2027-01-01: 1.8 V and SDR50 in `sdhci`, when asked by the disk request
  `uhs`, so that a board starts as before until it has been seen to
  work. QEMU's card offers neither, so a driver made to pretend the
  answers ran the steps after the switch: the mode was kept with 66
  reads right, and given up, with the card served at 3.3 V, when the
  tuning block did not come and when the reads differed. The switch
  itself, and the way back through the card's power, are still to be
  tried on the board.
- 2027-01-01: 8 writes at once in `gem`, on the Pi 5. Files of 16 and 64
  MB come onto the card at 9.0 to 11.0 MB/s over SSH, from 8.2 to 9.3,
  and go at 10.3 to 10.7, from 7.8 to 8.1; into memory 21, from 14, and
  out of it 12, from 7.9. Every copy was identical and nothing timed
  out, but 552 frames still overran as the card was written. Then `uhs`
  was asked: the card took 1.8 V and chose SDR50, and the driver gave up
  at tuning, waiting for data lines the controller calls busy between
  tuning blocks. The card's power was cut and it was served at 3.3 V
  again 1.4 s after the request, a file read back the same. Linux does
  not wait for those lines, and goes on untuned if tuning fails; `sdhci`
  now does both, still to be tried there.
- 2027-01-01: SDR50 on the Pi 5, asked for with `uhs`: tuned, 65 reads
  of 64 KB right, and ready 0.36 s after the request. Raw reads of 256
  KB go at 45 MB/s, from 23; a program reads a file at 36.5, from 20.9,
  and writes one at 16.1 and 21.8, from 14.0 and 16.4. Over SSH files
  come at 9.8 to 11.0, as before, and go at 11.5 to 11.8, from 10.3 to
  10.7: the network's side is the limit now. 624 frames overran, no
  fewer, none timing out. Every copy was identical and no transfer
  failed. To be seen before it is asked for at the start: that the Pi
  starts again with its card left at 1.8 V.
- 2027-01-01: the Pi 5 was restarted with its card at 1.8 V and came up
  as ever, the supply pin low again and the card at 3.3 V, a file read
  back the same. So `pi5/etc/inittab` starts `sdhci pi5 uhs`; the
  slideshow's stays at 3.3 V. Starting this way is still to be seen there.
- 2027-01-01: the Pi 5 started with `uhs`: SDR50 tuned and kept, the
  card served 0.58 s after the kernel began, from 0.30, and the volumes
  mounted at 2.4 s, from 3.1. Raw reads 45 MB/s, files read at 36.7 and
  written at 16.8 and 20.4; over SSH 9.9 to 11.1 onto the card and 11.3
  to 12.5 off it. 575 frames overran, none timing out; every copy was
  identical.
- 2027-01-01: the slideshow with `uhs` on another Pi 5, its card of 63 GB:
  SDR50 kept, and no transfer failed. The player's own times, the median,
  beside those of runs at 3.3 V, whose `fs` and `sdhci` were those of
  before: 26.2 MB in 1.26 s from 1.92 (6 and 56 photographs), 12.4 MB in
  0.62 from 0.87 (4 and 74), 9.3 MB in 0.51 from 0.65 (5 and 287), 5.2 MB in
  0.30 from 0.37 (6 and 490). That is 17 to 21 MB/s where a file is read
  at 36.7, so the rest is likely the player's, its CRCs and copies; not
  measured. Restarted with its card at 1.8 V, L0S came up with it at SDR50
  again, and Raspberry Pi OS to its login. So `pi5/show/inittab` starts
  `sdhci pi5 uhs` too.
- 2027-01-02: why frames were lost as the card was written. Bursts of 23
  and 40 frames sent as UDP lost some whenever a program wrote to the
  card, and none while programs copied memory at 3.6 GB/s or wrote to
  `tmp`, nor while `sdhci` cleaned its pages 1000 times with the card
  left alone; cleaning fewer at once did not help. The PCIe controller's
  priorities for RP1's DMA were all 0. Set as Linux sets them, by a
  request made for the test, no burst lost any, and six files of 16 MB
  none, where six with them put back to 0 lost 74 to 87 each, twice
  over. `rp1_up` sets them now. Linux's AXI setting beside them
  (0x416C) changed nothing and was left alone.
- 2027-01-02: the speeds of 2027-01-01 did not come again: 9.1 to 9.2
  onto the card and 8.0 off it, minutes after a start. The firmware runs
  the CPU at 2.4 GHz at first but leaves it set to 1.5, and a loop of
  fixed length took 1.6 times as long by then, so the runs before were
  probably made soon after a restart. `hvs` sets it to its highest rate,
  and the loop takes the same time 20 s and 3.5 minutes after a start.
  With that, the priorities and 32 KB unacknowledged, 67 MB went onto
  the card four times at 10.7 to 11.0 MB/s and off it at 13.2 to 13.6,
  each copy identical and no frame lost. How much each of the last two
  gave was not timed apart.
