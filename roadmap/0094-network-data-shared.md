# 0094: Network data stays bytes, in shared memory, from the card to the program

Track: Network · Status: ready · Needs: – · Spec: network.md, programs.md, testing.md

## Why

A file sent to a Pi 5 over SSH comes at 1.3 MB/s, and goes back at 0.9;
plain TCP to a program that throws the data away comes at 2.2 to 3 MB/s,
with `inet` 80 to 86% of a CPU. The cable, the adapter and the board carry
106 MB/s under Raspberry Pi OS, and L0S's own encryption does some 30 MB/s
there. A show of 2.6 GB takes over half an hour
([0088](0088-shows-over-the-network.md)).

Most of the time goes in lists. `inet` makes each segment's data a
`(list int)`, a cons cell a byte, and turns it back into bytes to put it in
its owner's ring. For a segment of 1460 bytes, timed on a Pi 5:

| Step | Time |
|---|---|
| Read the segment, its data made a list (`tcp_of`; its checksum is 5 µs of it) | 41 µs |
| Take it in (`tcp_arrive`) | 273 µs |
| Make its data bytes again, for the ring (`tcp_got`) | 40 µs |
| Build the acknowledgement | 14 µs |

That is some 370 µs, so 4 MB/s at the most. `bytes_slice` of the same data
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
  10 MB/s or more, read back identical. Both are aims, to be set again by
  what step 1 measures.
- What works today still does: the network's e2e cases pass on QEMU, a
  client that knows only today's requests among them.

## Steps

- [ ] **Bytes in `inet`.** A segment's body, what is held out of order and
  the send queue are bytes and ranges of them (`segment.l0`, `tcp.l0`,
  `tcpstack.l0`), with no change to any protocol. Timed on a Pi 5 again.
- [ ] **Frames received in shared pages.** `nic` takes a `listen` that
  shares a pool of frames with its listener: a notice names a frame's
  place and length, and the listener says when it is done with it. Served
  by `gem` and `virtio-net`; `inet` reads each frame where it lies, and
  copies its data once, into the owner's ring.
- [ ] **Data sent in shared pages.** A connection's owner puts what it
  writes in a ring shared with `inet`, as what it reads already comes, and
  `inet` builds frames in pages shared with the driver.
- [ ] **`gem` keeps up.** It does not wait out each frame it sends, 100 µs
  at a time; it has receive buffers for a whole window, 45 segments where
  it has 32; and `inet` acknowledges every second segment, not every one.
- [ ] **The Pi 5**: each figure above timed again, and a show sent.

## To settle before step 2

Whether the data is to be in one segment of memory all the way from the
driver through `inet` to the program, with no copy at all, or in two, the
driver's frames shared with `inet` alone and a ring for each connection.
One segment saves a copy, but a program given the driver's frames could
read every other program's. Two keep connections apart, as the rings do
now, for one copy of each segment. Step 1 times that copy on a Pi 5, which
says what it is worth. Kept apart is what the steps above assume.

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
