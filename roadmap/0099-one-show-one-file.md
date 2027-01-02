# 0099: One show as one file, to give and to take in

Track: Display · Status: idea · Needs: 0100 (met) · Spec: slideshow.md, programs.md, testing.md

## Why

A show lives in a bundle with every other show: its manifest and pictures
in the bundle's folder, its place on the slideshows screen in
`catalog.json` and in pages drawn for all of them together. So a show
cannot be handed to someone else alone, or added to a board that has shows
of its own, without the program that made them all writing the whole bundle
again. With one file a show, any program that builds slideshows could write
one and anybody with L0S could play it.

## Done when

- One file holds one show: its manifest, every picture and clip it names,
  its title, its cover, the screen it is for, and who its pictures are to
  be credited to. slideshow.md says what is in it well enough for another
  program to write one.
- A command makes that file from a show in a bundle, on the host and on the
  board.
- Another takes one in: what it says it holds is checked against what it
  does, a damaged or cut short one is refused, and no name in it leads out
  of the bundle. Only the pictures the bundle lacks are written, and
  `catalog.json` last, by a new name renamed over the old, so a stop
  partway leaves the shows there as they were.
- A show taken in is on the slideshows screen with the others, and one
  taken in twice is there once.
- A show whose screen is not the board's is taken in, or not, by a rule
  slideshow.md gives, and never fails without saying why.
- Host tests cover both ways and every refusal. An e2e case takes in the
  sample show's `ramp` on QEMU, and a large show is taken in on a Pi 5.

## Known

- **The slideshows screen** is what stands in the way. A grid's `pages` are
  whole pictures, drawn by whatever made the bundle, so a show added to the
  catalog is on none. [0100](0100-slideshows-screen-drawn.md) has the
  player draw the screen itself, from each show's own cover and title, and
  comes first.
- **Names**: an asset is named by its digest, so two shows that share a
  picture share its file. L0S does not check that a file has the digest it
  is named by; taking in a stranger's file, it would have to.
- **Size**: a 4K show of twelve joined zooms is 270 MB, its pictures NV12
  and not compressed, and 153 MB through zstd at its highest. So the file
  is read and written in pieces, never held whole. A show that large does
  not belong in a source repository: it can be attached to a release there,
  with this page or slideshow.md saying where it is.
- **Sending**: [0088](0088-shows-over-the-network.md) sends a whole bundle
  to a board; one of these files could be sent in its place.

## To be settled

- The container: an archive L0S reads already, the initramfs's cpio, or one
  made for this.
- Whether it is compressed, by something the board can undo as fast as it
  writes its card. L0S has DEFLATE's decoder (`inflate.l0`).
- Whether its photographs may be JPEGs, made NV12 as they are taken in: an
  experiment for some time. A guess, not measured, is 30 to 60 MB for that
  4K show, with little loss to be seen. L0S has no JPEG decoder, so it
  would need one, or a show could be taken in on the host alone; and a
  picture made again is not the bytes its digest names.
- What becomes of a show's pictures when it is taken out of a bundle.

## Steps

To be written.

## Log

- 2026-12-31: written. Nothing tried but the sizes above, measured on a
  host.
- 2026-12-31: the slideshows screen drawn by the player made a goal of its
  own, 0100, which this waits for.
- 2027-01-01: JPEGs in the file noted as something to try.
