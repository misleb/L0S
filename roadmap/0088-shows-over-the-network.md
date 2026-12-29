# 0088: Shows sent to a Pi 5 over the network

Track: Pi 5 · Status: blocked · Needs: 0087 · Spec: slideshow.md, network.md, programs.md, pi5.md, testing.md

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

- [ ] **Files over SSH**: `sshd` takes OpenSSH's file transfers. That is
      the `sftp` subsystem, which `scp` uses by default since OpenSSH 9,
      reading, writing, renaming, listing and making folders. Or, before
      that, `scp -O`'s legacy protocol, the sink and source sides of
      0071's `scp`.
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
- network.md: the SSH server's file transfers.
- programs.md: `showpush`, and `showoff`'s name and requests.
- pi5.md: a slideshow card updated over Ethernet.
- testing.md: the case.

## Log

- 2026-12-28: written. It needs 0087's server. The card's own FAT32
  partition holds the show (`SHOW`), so the board writes there through
  `fs`'s FAT32. A show of photographs of some megabytes each crosses
  inet's TCP, whose speed on a Pi 5 has not been measured.
