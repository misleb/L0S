# 0089: L0FS version 3: volumes of up to 256 GB, and version 2's upgraded in place

Track: Storage · Status: done · Needs: – · Spec: storage.md, fat32.md, demo.md, programs.md, testing.md

## Why

L0FS's version 2 marked clusters of 4 KB with 16 bits, so a volume held
256 MB at most ([storage.md's Limits](../spec/storage.md#limits)), on
disks and cards hundreds of times that. A volume already in use, a
Pi 5's System among them, should not have to be emptied to be given the
new format.

## Done when

- A volume of up to 256 GB is made, served, written and mounted again on
  the board: `tests/big-volume.sh`.
- A volume of version 2 is still served, and is made version 3 in place,
  its files kept, from Disks and from the shell, the system volume too:
  the `upgrade` e2e case and `tests/disks.sh`.
- An upgrade stopped before its last write leaves the version 2 volume
  whole: `l0fs_test.l0`.

## Steps

- [x] The format: versions 2 and 3 in `l0fs.l0`, marks of 32 bits,
  clusters of 4 to 32 KB by the volume's size, names of up to 95 bytes,
  and the pieces that upgrade a volume.
- [x] `fs` serves both, reads a table in parts, and answers `upgrade`;
  `mkfs` makes version 3, and version 2 when asked.
- [x] Disks' Upgrade Volume..., and the shell's `upgrade`.

## Spec changes

All made: storage.md's Volumes and Limits, fat32.md's requests, demo.md's
commands, programs.md and testing.md.

## Log

- 2026-12-28: done, on QEMU. Volumes of 64 and 256 GB, on sparse disks,
  made in 2 and 3 s, and served 3 and 8 s after the board was started
  again. A disk upgraded while booted from was booted from again. Not yet
  run on a Pi 5.
