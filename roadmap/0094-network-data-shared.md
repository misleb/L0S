# 0094: Network data stays bytes, in shared memory, from the card to the program

Track: Network · Status: active · Needs: – · Spec: network.md, syscalls.md, programs.md, testing.md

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

The rest is in how the data travels. Only its last step is shared memory:

| Step | Now |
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
- [ ] **What is sent is bytes in `inet`**: the send queue, and the datagram
  and frame built from it.
- [ ] **Frames received in shared pages.** `nic` takes a `listen` that
  shares a pool of frames with its listener: a notice names a frame's
  place and length, and the listener says when it is done with it. Served
  by `gem` and `virtio-net`; `inet` reads each frame where it lies, and
  copies its data once, into the owner's ring.
- [ ] **Data sent in shared pages.** A connection's owner puts what it
  writes in a ring shared with `inet`, as what it reads already comes, and
  `inet` builds frames in pages shared with the driver.
- [ ] **`gem` keeps up.** It does not wait out each frame it sends, 100 µs
  at a time, and `inet` acknowledges every second segment, not every one.
  Its 32 receive buffers hold today's window of 23 segments; a larger
  window needs more of them, and more room in the port to `inet`.
- [ ] **The Pi 5**: each figure above timed again, and a show sent.

## To settle before frames are shared

Whether the data is to be in one segment of memory all the way from the
driver through `inet` to the program, with no copy at all, or in two, the
driver's frames shared with `inet` alone and a ring for each connection.
One segment saves a copy, but a program given the driver's frames could
read every other program's. Two keep connections apart, as the rings do
now, for one copy of each segment. Kept apart is what the steps above
assume. On a Pi 5 a copy of a segment's 1460 bytes within `inet`'s own
memory takes 0.1 µs or less, next to the 9.5 `inet` takes to read a segment
and take it in, which speaks for two. Still to time is the copy out of a
page shared with the driver, which may be slower memory to read.

## Spec changes

- network.md: `nic`'s shared frames, the inet protocol's sending ring, how
  `inet` holds data, and `gem`'s buffers and sending; in its Limits, what
  is left.
- programs.md: `nic.l0` and `inet.l0`, for what they gain.
- testing.md: any new case.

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
