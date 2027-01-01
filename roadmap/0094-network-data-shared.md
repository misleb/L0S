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
- [ ] **A file at 10 MB/s, each way, on the card's volume too.** In memory
  it is; on the card it comes at 5.6 to 7.8 and goes at 5.8 to 8, where a
  program on the board writes the card at 9 to 11.8. What is left is most
  of it the card's own time: see what reading it costs, and whether its
  driver can go faster, or settle for less.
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
