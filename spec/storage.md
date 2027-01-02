# Storage

## The disk

A disk is served by its driver under a name of its own, `disk0`,
`disk1` and so on: the first number free when the driver registers it,
so the first disk found is `disk0`. In the demo `virtio-blk` serves its
disk as `disk0`, and `sdhci` the SD card as `disk1`. A driver of
several disks registers each one's name, and may do so on one port, since
every request names its disk first. Once a driver has registered a disk,
it tells `fs`, which takes it on (`attach`, under
[Volumes](#volumes)).

`virtio-blk` ([user/sbin/virtio-blk](../user/sbin/virtio-blk/virtio-blk.l0)) drives
QEMU's virtio-blk: the demo's `build/disk.img`, 2048 sectors of 512
bytes. It serves raw sectors to clients, `fs` above all, through **the
disk protocol** ([user/lib/proto/disk.l0](../user/lib/proto/disk.l0)). As with the display, no sector
travels in a message. A client shares a buffer of its own pages with the
driver (`shm_share`), and the device reads or writes those pages itself,
by DMA, from a chain of descriptors the driver builds over them. The
driver makes one request of the device at a time, and waits for the
device's interrupt, which the kernel sends to a port of the driver's
own, so that the requests waiting on its other port stay there. A
request that takes more than 30 seconds fails, and so does every later
one, since the device may still be working on it: the disk has stopped
answering. It takes two of the device's features, if it offers them: `VIRTIO_BLK_F_FLUSH`,
so that `flush` empties the disk's write cache, and `VIRTIO_BLK_F_RO`,
so that it knows a disk is read-only (QEMU's `readonly=on`) and refuses
its writes itself.

| Request | Does |
|---|---|
| `NAME info` | `disk SECTORS 512`: the disk's size in sectors, and a sector's in bytes; `disk SECTORS 512 ro` for a read-only disk |
| `NAME read SECTOR COUNT VA` | COUNT sectors from SECTOR, 1 to 512, put into the client's pages shared with the driver at VA |
| `NAME write SECTOR COUNT VA` | the same, taken from those pages and written to the disk |
| `NAME flush` | `ok` once every write answered before it is on the disk itself, not only in its cache; at once for a disk with no cache, which writes through |

NAME is the disk's, `disk0` say. The reply is `ok`, `disk SECTORS 512`
for `info`, or `error: WHY`: no such disk, a count out of range, sectors
past the disk's end, a write to a read-only disk, a buffer not shared
with the driver, or the device's own failure.

`run disk list` lists the disks there are; `run disk [NAME] info`, `run
disk [NAME] read SECTOR [COUNT]` (shown as `hexdump -C` shows bytes),
`run disk [NAME] write SECTOR WORDS...` (one sector) and `run disk
[NAME] zero SECTOR [COUNT]` (COUNT sectors of zeros in one request) use
one from a shell, `disk0` unless NAME is given. Sectors 1 to 7 of a disk `tools/mkdisk` makes
belong to no volume, so a `disk write` there harms no file.

**The SD card.** `sdhci` ([user/sbin/sdhci](../user/sbin/sdhci/sdhci.l0))
drives SD cards behind SD Host Controllers: with `pci`, those `pcie`
finds; with `pi5`, the Raspberry Pi 5's microSD slot, behind the
BCM2712's own `sdio1` at 0x1000FFF000, whose card detect it points at
the slot (its `cfg` block's pin select, as Linux's `sdhci-brcmstb`
does), whose base clock is 200 MHz should its capabilities not say,
and whose interrupt is 305; it has read and written a 64 GB card
there. The QEMU one is `sdhci-pci` (the demo's `build/sd.img`, a blank 256 MB, made once and
kept; `QEMU_SD` in `tools/qemu-boot.sh`). It brings each card up as the
SD specifications say, at up to 400 kHz then up to 25 MHz: CMD0,
CMD8, ACMD41 until the card is ready, CMD2, CMD3 for its address, CMD9,
whose CSD gives its size, of either version, and CMD7 to select it
(`sd.l0`). At 3.3 V it tries four data lines if the SCR offers them,
then High Speed at up to 50 MHz if the host and CMD6 offer it. It reads
the first and last sectors repeatedly by PIO before changing modes
and after each change, checking the bytes against the originals. It
also reads up to 128 contiguous sectors by PIO at the default settings
and compares them with a multi-block read through the selected ADMA2
or PIO path after each change. A
failed change resets the host and card and verifies the last usable
mode before serving. On one line, where no change was kept, it compares
one request by ADMA2 with the same by PIO, and uses PIO alone if they
differ. The optional `slow` argument keeps one line at up
to 25 MHz. The startup line gives the width, actual divided clock,
timing and read path, with reasons for skipped modes and PIO reads.

Reads and writes use ADMA2 when the controller and the allocated pages support it.
The driver gives the controller the frame address of each private page.
The descriptors use the 32-bit or 64-bit format advertised for pre-v4
host mode. The driver cleans the table and receive pages before launch.
It invalidates the receive pages after completion and copies the bytes
to the client's pages. For a write it copies the client's bytes into the
same pages and cleans them before launch. Until a write of more than one
page has been found right, it reads each write by ADMA2 back before
answering, and compares: one that differs is made again by PIO, and the
driver stays on PIO. On a transfer error the driver resets the host
and card to one line and Default Speed and confirms the card is ready.
Recovery gives up SDR50 and 1.8 V first, then High Speed, reapplying four lines only if it can
verify them again. An error at four-line Default Speed drops to one
line. A card whose CID is not the one brought up at boot, another put in
its place, is not served. The driver stays at the recovered mode. A failed DMA read can
retry by PIO after recovery. If recovery fails, the driver retains any
DMA pages and stops serving the slot.

By PIO, blocks move through the controller's buffer a word at a time. While requests are served, each wait for a command, the
buffer or a transfer's end has a two-second software deadline. After a
write's transfer ends, the answer to its Auto CMD12 and then CMD13 say
whether the card put the blocks down. The write is answered once they
do, and as failed if they cannot be read. A failed write is reported to the caller without retrying, and after one
by ADMA2 the driver stays on PIO. Recovery stops an unfinished data transfer with CMD12 and
waits up to two seconds for CMD13 to report ready in Transfer State
with DAT0 high before resetting the host and card. If readiness
cannot be confirmed, the slot goes offline without sending CMD0.
The driver opens the client's shared pages for each request.
The optional `pio` argument forces PIO, reads and writes. The optional `ro` argument
adds `ro` to the disk info reply and rejects writes before issuing a
write command. A standard card is addressed by byte. A high-capacity
card is addressed by block. A multi-block command ends with Auto CMD12.
The driver serves every card it finds
on one port, each under its own name. A command or a block not done at
once is waited for by the controller's interrupt, an MSI if `pcie` can
give it one and otherwise its INTx line (QEMU's `sdhci-pci` has no
MSI), bound to a port of the slot's own so that requests queue on the
other; it turns the controller's interrupt signals on only while it
waits. A slot with no interrupt, or one another driver has bound, is
polled, and so is every card while it is brought up.

## Volumes

A disk holds **volumes**, each a partition of it with a file system of
L0S's own, L0FS ([user/lib/format/l0fs.l0](../user/lib/format/l0fs.l0)), or FAT32 (see
[FAT32 volumes](fat32.md#fat32-volumes)), and a label.
`fs` mounts each at `/Volumes/LABEL`, as macOS mounts disks, and the
kernel sends every call on a file there to it, so every program reads
and writes them with the ordinary `open_in`, `open_out` and the rest:
`run cat /Volumes/data/notes` works as `run cat /etc/motd` does. A
program that must not wait for an answer, an app in its step, sends
the same requests itself, `open`, `read`, `close`, `rename` and
`remove` among them, and takes each reply as it comes
([proto/fs.l0](../user/lib/proto/fs.l0)'s bodies; the toolkit's
`ui_win_ask`), its handles its own as the kernel's would be: Files
reads a file's text and an app's icon so.

**`fs` serves in turn** ([user/sbin/fs/turns.l0](../user/sbin/fs/turns.l0)).
Each time round it takes every message waiting on its ports, `fs`'s and,
started `fs ram`, `tmpfs`'s, a set of ports, with `port_try_receive_set`
until none is, oldest first, into a list of its own (waiting with
`port_receive_set` when there is none), and serves
the notices from pid 0 first, the kernel's exit and window notices, so
that one never waits behind requests or finds the port's queue full.
An exit drops the requests its pid still has waiting. Then it serves
the requests, one each time round, by pid in turn, by bytes (deficit
round robin): each pid with requests waiting is given a budget of a run
of 64 KB a turn and is served its requests, in the order they came, while
their costs fit what it has left, so that a client moving 64 KB a
request and one asking `stat`s take turns, and a `stat` behind another
pid's writes waits for one of them. A request's cost is read from its
message in place: the N of `readw H N`, `writew H N` and `read H N`, a
`write H BYTES`'s length, 16 runs for one of a whole volume or disk
(`format`, `mkfs`, `partition`, `erase`, `attach`, `rescan`), so that other pids'
requests are served before it, and 512 bytes for any other. A pid's
own requests are never reordered. A pid has at most 8 requests
waiting: one more is answered at once, -5 and `too many requests
waiting from this process`, which the kernel gives the call as its -5
and `fs_ask` as its reply, and is not kept; a `close` is never
refused, since the kernel drops its stream whatever the answer. A
client that waits for each answer, as the kernel's file calls and
`fs_ask` do, has one waiting at most, so only one that sends without
waiting meets the bound.

**A data volume outlives a reinstall.** `install VOLUME` writes onto
the system volume it is given and copies nothing of `/Volumes`, and a
reinstall formats that volume first, so any other volume is left as it
was. The agent's home is on one for this, `/Volumes/data/agent` unless
`/etc/agent/config` says otherwise ([agent.md](agent.md#the-home)),
`make sysdisk`'s `data` and a Pi 5 card's `data` partition beside
`bootfs` and `System`.

**The data volume's layout** is fixed by its label, `/Volumes/data`:
`agent`, the agent's home; `speech`, Whistle's model,
`speech/whistle.cact`, which `listen` reads by default; and `user`, the
person's own files. The installer makes the three and fills the first
two from the release ([Installing from the
proxy](boot.md#installing-from-the-proxy)), and a fresh install never
formats it, nor writes over an agent's file there.

The disk, as [tools/mkdisk](../tools/mkdisk) makes it with
[tools/mkfs](../tools/mkfs/mkfs.l0) (`mkfs OUT SECTORS MS
LABEL:START:COUNT[:ARCHIVE[:UUID]]...`, a host program, built into
`build/mkfs`; MS is the Unix time in milliseconds, which mkdisk gives it
from `date`, since a host program has no clock that is a date). An
ARCHIVE, a newc cpio such as `build/initramfs.cpio`, fills its volume,
its directories, files, and which are programs; a UUID is its
partition's, in place of one made from MS; mkfs says each volume's
label and UUID. `tools/mkdisk OUT SECTORS SPEC...` makes such a disk,
and with only OUT this one:

| Sectors | What |
|---|---|
| 0 | a protective MBR, one partition of type `EE` over the whole disk, so that what knows only MBRs leaves it be |
| 1–33 | the GPT: its header, and 128 entries of 128 bytes (below) |
| 34–39 | nothing |
| 40–1535 | the volume `data`, 1496 sectors: 186 clusters of data, 744 KB, the root directory's one of them |
| 1536–2014 | the volume `scratch`, 479 sectors: 58 clusters, 232 KB |
| 2015–2047 | the GPT's backup: its entries, and its header in the last sector |

A `build/disk.img` made before the disk had a GPT has an MBR, which
nothing reads now: `fs` finds no table on it. `rm build/disk.img`, or
`make clean`, and the next `make demo` makes a disk of GPT.

**Partitions.** A disk's partitions are in a **GPT**, UEFI's GUID partition table
([user/lib/format/gpt.l0](../user/lib/format/gpt.l0)), so each has a **UUID** of its
own, which it is given when it is made and keeps: a request names a
partition by it, not by where it is, which another partition made or
removed could change, nor by the label of its volume, which a format
could. The disk has one too. An entry holds the partition's type's
UUID, its own, its first and last sectors, and a name of 36 characters,
its volume's label for one `mkfs` or `tools/mkfs` made. L0FS's type is
`4c304653-0001-4000-8000-4c30534c3046`, `L0FS` in its first field, and
in an MBR, which only a disk made elsewhere has, `7F` (see [FAT32
volumes](fat32.md#fat32-volumes)). The
header and its entries are checked by CRC-32
([user/lib/format/crc32.l0](../user/lib/format/crc32.l0)), and copied in the disk's last
33 sectors, which `fs` reads if the first copy is bad; it writes both,
and never over a table it found bad.

The UUIDs are of **version 7** ([user/lib/format/uuid.l0](../user/lib/format/uuid.l0),
RFC 9562): the time in Unix milliseconds in their first 48 bits, so they
sort in the order they were made, then noise. `fs` asks `rtc clock` the
time, which the board's clock counts in UTC, as a UUID's time is
(see [The desktop](desktop.md#the-desktop)); with no clock, the time is 0. The
noise is `random`'s, the entropy device's bytes (see
[Randomness](devices.md#randomness)); on a board without the device it is
splitmix64's, seeded from the clock, which tells apart UUIDs made apart
but can be guessed.

```
l0s> partition 400
01a1474e-dca3-7a16-8dac-ed4ff93e46f2
l0s> mkfs 01a1474e-dca3-7a16-8dac-ed4ff93e46f2 made
l0s> ls /Volumes
  data/
  made/
  scratch/
```

On the demo's disk, whose only room is the 6 sectors before data, that
`partition 400` is refused; [tests/partitions.sh](../tests/partitions.sh)'s
disk has room.

A volume, L0FS's version 3, its sectors counted from its partition's
first, in clusters of 4 KB below 8 GB, 8 KB below 16 GB, 16 KB below 32
GB, and 32 KB from there up:

| Where | What |
|---|---|
| sector 0 | the superblock: `L0FS`, version 3, the label (1 to 15 letters, digits, `-`, `_`) in 16 bytes from 8, its sectors, a u64 at 24, then u32s from 32: the sectors of a cluster, its clusters, the table's first sector and sectors, and the root directory's first cluster |
| sector 1 on, in a volume made so | the cluster table, a u32 a cluster, a sector for each 128: 0 free, `FFFFFFFF` a chain's last, `FFFFFFFE` the metadata's, else the next cluster, so each file and each directory is a chain, as in FAT |
| from the first cluster after these | the root directory's first cluster, then the files' data and the other directories' clusters |

A **directory** is a chain of clusters like a file's, of entries of 128
bytes each, 32 in 4 KB: a name of 1 to 95 printable bytes with no space
or `/`, nor `.` or `..`, NUL padded in 96; the size, a u64 at 96; the
first cluster at 104 (0 for an empty file); and flags at 108: 1 in use,
2 a directory, 4 a program. A directory with every entry in use grows by a cluster, and
never shrinks. A path is a walk from the root, a directory at a time.
A volume of version 1, whose one directory was flat, is not read: `fs`
says so (`L0FS version 1, not 2 or 3; format makes it 3`), and `mkfs` on
its partition makes it anew.

The superblock and table, rounded up to whole clusters, are the
metadata: for these volumes cluster 0. A volume has at most 8,388,608
clusters, so 256 GB; a larger partition's volume uses that much of it.
`fs` reads the table 64 sectors at a time, and checks all of it, the layout
against the size, every mark of the table, and every directory from the
root down, each entry's name and every file's chain against its size,
and refuses a directory met twice, before it serves a volume, so a
damaged disk is refused rather than followed.

**Version 2**, which L0S made before, is read and written as it was: u16
marks, so at most 65534 clusters of 4 KB, 256 MB, and entries of 64
bytes, with names of at most 55. `upgrade VOLUME`, a request of the fs
protocol ([FAT32 volumes](fat32.md#fat32-volumes)), which the shell's
`upgrade` and Disks' Upgrade Volume... ask, makes one version 3 in place:

- No file's data moves. A new table, in one run of free clusters or, if
  the partition goes on past the old volume's end, there, and new, larger
  copies of every directory, in free clusters, are written first; then
  the disk is flushed, the superblock written, which alone makes the
  volume version 3, and the disk flushed again. Stopped before the
  superblock, by a crash or a failed write, the volume is still the
  version 2 it was. The old table and directories are then free.
- It is refused, the volume unchanged, while a file on it is open, and if
  it has no room for the new table and directories, which it says. The
  system volume can be upgraded while it is `/`.
- It keeps clusters of 4 KB, so it can be of at most 32 GB, and an L0S
  from before version 3 cannot read it. There is no way back.

`format` and `mkfs` always make version 3.

## Limits

- **The SD card is at 3.3 V unless `uhs` is asked**, so at 50 MHz on
  four data lines at most, 25 MB/s. Started with `uhs`, as the Pi 5's
  desktop and its slideshow start it, or asked `NAME uhs`, `sdhci` tries
  1.8 V and SDR50, 100 MHz ([uhs.l0](../user/sbin/sdhci/uhs.l0)): CMD11,
  the slot's signalling pin and the controller switched, the controller
  tuned, or left at its fixed clock if it cannot be, and 64 KB read 65 times and compared with what was read at 3.3
  V. If any of it fails, or a transfer does later, the card's power is
  taken off for 50 ms and it is brought up at 3.3 V again. It is
  asked only where the Pi 5's two supply pins read as they should. On a
  Pi 5, asked so, the card is read at 45 MB/s where it was at 23, a file
  at 36.5 where it was at 21, and written at 16 to 22; an attempt that
  failed at tuning had it served at 3.3 V again within 1.4 s. A
  Pi restarted with its card at 1.8 V came up with it at 3.3 V, and one
  started with `uhs` served its card at SDR50 0.58 s after the kernel began. On another
  Pi 5, with a card of 63 GB, the slideshow player reads a photograph of
  26.2 MB in 1.26 s where it took 1.92, and one of 9.3 MB in 0.51 where it
  took 0.65: 18 to 21 MB/s, its CRCs and its copying among them. QEMU's
  card takes no 1.8 V, so only the refusal is tested. Faster modes, SDR104 and DDR50, are not tried. A file of
  9.8 MB on a FAT32 volume of 4 KB clusters was read at 17 to 18 MB/s on
  a Pi 5 and written at 8.9, by PIO (`write-bench`, 2026-12-23); on one line at
  25 MHz, as before, photographs were read at 2.5 to 2.8. By ADMA2, and
  in writes of up to 256 KB, a file is written there at 13.7 to 15.2 and
  read at 20, for a tenth of the driver's CPU time by PIO. Neither way out of a failed one has been needed
  on a board. `sdhci` polls while
  it brings a card up, and a card is found only at boot. At most 16
  disks, `disk0` to `disk15`, are named; a disk's name is its driver's
  place in the order they register, so a driver that registers late gets
  a later name.
- **The volumes are simple** (see [Volumes](#volumes)). Their
  directories hold names of at most 95 bytes with no spaces, and a
  program mark, but no other permissions, owners or times; a directory
  never shrinks; a volume has at most 8,388,608 clusters, 256 GB, or 32
  GB for one upgraded from version 2; its whole table and every directory
  are held in `fs`'s memory, and read before it is served, so that on
  QEMU a board with an empty volume of 256 GB served it 8 s after it was
  started (`tests/big-volume.sh`); and a disk has at most the GPT's 128
  volumes. FAT32 ([FAT32 volumes](fat32.md#fat32-volumes)) is read
  only with 512-byte sectors, clusters of up to 32 KB and at most 2M of
  them (64 GB of 32 KB clusters), the whole FAT and every directory held
  in `fs`'s memory, and no smaller than its 65525 clusters, 33 MB; not
  FAT12, FAT16 or exFAT, nor a disk that is one FAT volume with no
  table; a name with a space, or past ASCII, is kept but unreachable,
  since a path cannot hold one; it holds no programs; and an MBR is
  read, its extended partitions not followed, and written only to
  change a partition's type when `mkfs` makes a volume on it: L0S
  makes no partitions in one. One
  file server, `fs`, serves the first disk's volumes, one request at a
  time, each to its end, its disk requests included, so a small request
  may wait for one run of 64 KB (see [Volumes](#volumes)), and for the
  whole of a `format`, `mkfs` or `partition` once that has begun; and a
  read or a write moves at most 64 KB, what a client's file window holds
  (see [File windows](kernel.md#a-processs-memory)), which `fs` copies
  in and out of with L0's `region_get_bytes` and `region_set_bytes`, as
  it does its disk's buffer. In both L0FS and FAT32, reads that continue
  at the handle's cursor, including the first read from offset zero, can
  fetch consecutive disk clusters in runs up to 32 KB, each ending at a
  multiple of 32 KB in the file, reading only
  sectors that contain file data. Once a disk's file has been read in
  order past its first read, and nothing else waits, `fs` reads the next
  run, up to the file's next multiple of 64 KB, before it is asked for,
  if the read before ended where a run did and there is room to hold it.
  All handles together keep up to 1 MiB
  of file data. When room runs low, a read uses shorter runs or reads a
  cluster at a time, keeping only its chain position if the cluster
  cannot be held. A
  file's writes are written as data alone, its clusters one after
  another on the disk joined into requests of up to 256 KB, and the
  metadata they change, the file's size and chain, is kept in `fs`'s
  memory until the file is closed, or its client exits, when the disk is
  flushed and then the metadata written. So a crash while a file is
  open loses every write since it was opened, the data on the disk but
  nothing pointing at it, which a reader of the file sees in the
  meantime from `fs`'s memory. A write is answered once it has room and
  before the disk has its data, so that its client gets on with the next
  meanwhile. On a disk, writes to one handle that follow one another are
  held back, for 50 ms from the first or until there are 256 KB, and made
  as one, as a card takes some milliseconds over each request. While the
  disk is at them, `fs` goes on taking that handle's next writes, and
  holds them back in turn; any other
  request is served only once all of them are made. If the disk
  then fails them, `fs` logs why, the file stays as it was before the
  first of them, and every later write to the handle and its close are answered
  -5, so a client that looks at its close learns of it. A crash during
  the close, on a volume whose metadata is more than a cluster, between
  the table's sector and the directory's, leaves the two disagreeing, and
  `fs` refuses the volume rather than follow it; and nothing flushes the
  metadata after it, so a close answered may still be in the disk's cache. A file open
  cannot be removed or renamed over, where Unix would let it go once
  closed. Any process may mount a label no one has, as any may register
  a name. `unmount`, as a rescan, is refused while any file is open, on
  any volume, since a handle names its volume by where it is among
  `fs`'s; and the system volume is never unmounted, though a rescan no
  longer finds it. Nothing removes or resizes a partition.
- **A UUID's time needs a clock, and its noise the device.** Where no
  clock runs its seconds are 0, and only the milliseconds of `clock_ns`
  are left; on a Pi 5 with no battery it is 1970's until `ntp` sets the
  clock. Its noise is the
  entropy device's, but on a board with no virtio-rng a mixer's, seeded
  from the clock, which can be guessed.
- **The disk is one virtio-blk, one request at a time.** `virtio-blk`
  drives the first disk on the board and asks it for at most 128 sectors a
  request. It gives a request 30 seconds; one that takes longer fails,
  and the disk is then taken to have stopped answering, so every later
  request fails too, until the board is started again, since the
  request it gave up on may still be in the device's queue.
