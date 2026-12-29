# 0088: Shows sent to a Pi 5 over the network

Track: Pi 5 · Status: active · Needs: 0087 (its server is in; its Pi 5 run is left) · Spec: slideshow.md, network.md, programs.md, pi5.md, testing.md

## Why

A show bundle reaches a Pi 5 only on its card
([slideshow.md](../spec/slideshow.md)): the card is taken out, the
folder written on another machine, and the card put back. With the
network up and an SSH server (0087), a show can be sent to the board
where it stands, and played without a reboot.

A bundle names each asset by its digest (`assets/xx/DIGEST.raw`), so an
asset already on the board need not be sent again. Only the manifests
and the new assets cross the network, and a show that differs by a slide
costs that slide.

## Done when

- From the host, one command sends a show bundle to a board by its
  address. It sends only the assets the board lacks, then the shows'
  manifests, then `catalog.json` last, each written to a `.new` name and
  renamed in. A board that is playing never reads half a file, and a
  send that stops partway leaves the old show playable.
- `showoff` plays what was sent without a restart: a request on its
  port, or the slideshows screen read again when it is next shown.
- Assets no show names are removed, on request.
- An e2e case sends a show to QEMU, then a second that differs by a
  slide, and counts the bytes sent. On a Pi 5, a show sent over Ethernet
  plays.

## Steps

- [x] **Files over SSH**: `sshd` takes OpenSSH's file transfers, the
      `sftp` subsystem, which `scp` uses by default since OpenSSH 9:
      reading, writing, renaming, listing and making folders
      (`proto/sftp.l0`, `sshd/files.l0`, the e2e case `sftp`).
- [ ] **The sender**, `tools/showpush HOST DIR`: lists the board's
      `assets/`, sends what is missing, then the manifests and the
      catalog by `.new` and rename. It is written over OpenSSH's `sftp`,
      so it needs nothing on the host beyond it.
- [ ] **Played without a restart**: `showoff` registers a name and takes
      `reload`, which reads the catalog again and goes back to the
      slideshows screen, or to the first show with `browse=no`.
      `showpush` asks for it once the catalog is in.
- [ ] **Unused assets removed**: `showpush --prune`, or `showoff prune
      DIR` at the shell, removes every asset no show names.
- [ ] **The e2e case** and the Pi 5 run.

## Spec changes

- slideshow.md: sending a show, and `reload`.
- network.md: the SSH server's file transfers. (In.)
- programs.md: `showpush`, and `showoff`'s name and requests.
- pi5.md: a slideshow card updated over Ethernet.
- testing.md: the case.

## Log

- 2026-12-28: written. It needs 0087's server. The card's own FAT32
  partition holds the show (`SHOW`), so the board writes there through
  `fs`'s FAT32. A show of photographs of some megabytes each crosses
  inet's TCP, whose speed on a Pi 5 has not been measured.
- 2026-12-28: step 1 done, before 0087's Pi 5 run, as the user asked:
  `sshd` serves SFTP, and OpenSSH 10.6's `scp` and `sftp` copy both ways
  on QEMU, to L0FS and FAT32. `sftp`'s `rename` replaces in one step,
  which the sender needs. A file is only written in order, which is how
  OpenSSH sends one. On QEMU about 0.3 to 0.4 MB/s, the same as `cat` over
  `ssh`; not timed on a Pi 5, where it decides how long a show takes to
  send. `scp -O`'s protocol was not written: nothing here needs it.
  `fs.l0`'s `fs_stat`, `fs_list`, `fs_mkdir` and `fs_chmod` each made a
  reply port that is never given back, so each has an `_on` that takes
  one, which `sshd` uses.
