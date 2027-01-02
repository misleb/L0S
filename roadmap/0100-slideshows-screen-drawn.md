# 0100: The slideshows screen, drawn from each show's cover and title, and scrolled

Track: Display · Status: done · Needs: 0097 (met) · Spec: slideshow.md, programs.md, testing.md

## Why

The slideshows screen is a picture of the whole screen, made by whatever
made the bundle, and the player only lays a gold box over it. So a show
added, taken away or renamed needs every page drawn again elsewhere, and a
show cannot be a thing of its own, as
[0099](0099-one-show-one-file.md) wants. More shows than one page holds are
on another page, which takes the place of the first all at once.

The pages were pictures because the player had no letters fit for a title.
It has them now ([0097](0097-player-text-from-font.md)).

## Done when

- A show names its own title, a small picture of each of its slides, and
  which of them is its cover. The player draws the screen from title and
  cover: covers in rows, each with its title over its foot, as many rows as
  the shows need.
- It looks as the pages do now: four covers across, in the catalog's order,
  each title over its cover's darkened foot. Where there are more rows, the top of the
  next one shows at the bottom edge, and a small faint triangle, up or down,
  says there is more that way. There is no scroll bar.
- Moving the box past the last row seen scrolls the rows smoothly, by the
  display moving what is already drawn. What is near the screen is read and
  drawn ahead of it; the shows further off cost no memory for pictures.
- The box, the keys, the reading ahead of the show it rests on, `Loading`
  and the way back from a show are as they are now.
- A cover that is missing, damaged or still to be read leaves its place
  plain with its title, and holds nothing up. A title too long is cut short.
- With no strike from `font`, titles are in the player's own letters.
- A bundle made for the pages there are now still shows them, unchanged.
- A show can be played small, in its cover's place, without this screen
  being made again: a cover is a place on the screen, which a layer of its
  own can be laid over and which the scrolling carries along.
- Host tests cover where everything goes for 0, 1, 12, 13 and 1,000 shows,
  the scroll's path, what is read and let go as it moves, and each bad
  cover. On a Pi 5 at 3840×2160 the rows scroll with no frame missed, by
  the player's own count.

## A small picture of each slide

Each item of `show.json` may name one: the whole photograph, or a video's
still, as large as fits 768 by 432 in its own shape, NV12, without its
caption. That is a cover's size on a 4K screen, and twice it at 1080p. The
cover is the small picture of the slide the show names, or of its first, so
it needs no file of its own.

One takes at most half a megabyte, where the photograph it is of takes 9 to
12 for a 4K screen: some 5 in 100 more for the show. A show without them
plays as it does now, and its place on the screen has its title alone, or
the catalog's `thumb`.

Every slide has one, not a chosen few, since this screen is not their only
use: a show played small in its cover's place (below), a strip of slides to
go to one by, and something to show at once while the photograph is read, in
place of `Loading`.

## Known

- `catalog.json` may already carry a `title` and a `thumb` for each show,
  which are passed over. The one bundle looked at has both for all of its 13
  shows, the covers 384 by 216, packed. A 4K page shows a cover at 768 by
  432, so there they would be enlarged, and softer than the page's.
- The screen cannot be many layers at 4K: crowded lines are
  [0050](0050-hvs-crowded-lines.md)'s. A row painted into one buffer is one
  layer, and three or four of them cover the screen.
- A row is a buffer the display reads, so it is painted only once it is off
  the screen and given back.
- QEMU's display serves no `stack`, so what is drawn is seen on a Pi 5, or
  painted on the host and looked at there.

## Left for later: a show played in its cover's place

[0103](0103-favorites-and-order.md) has this, with favorites and other
orders.

The box resting on a show, or a key, would play it there, quickly and small:
a few slides, half a second or so each. The photographs as they are will not
do for it, as one for a 4K screen takes a third of a second or more to read
from a Pi 5's card. The small ones should take some 30 ms at the same rate,
and the player would lay them over the cover one after another.

## Steps

- [x] **What a show says of itself**: its title, its slides' small pictures
  and its cover in `show.json`, or the catalog's title and `thumb` for a
  show that has none, read and checked.
- [x] **The layout**, pure: the rows, the covers, the titles, the box and
  the scroll, for any number of shows and both sizes of screen.
- [x] **A row painted**: its covers and titles into a buffer, on the host
  first.
- [x] **The screen**: rows read, painted, shown and given back as the box
  moves, in place of the pages where the bundle has none.
- [x] **The scroll**, by the display.
- [x] The Pi 5.

## Spec changes

None left.

## Log

- 2027-01-01: reviewed. The box turned round while the rows were on their
  way could ask for more rows than there are strips, and the scroll then
  never began; it now waits. A title of spaces alone ended the player.
- 2027-01-01: on a Pi 5 at 3840×2160 with 15 shows, each with its title,
  cover and small pictures: four scrolls of 16 frames in 249 ms, none
  missed, and the box where it was after each of four shows.
- 2027-01-01: done. Some dozens of shows were to be scrolled on a Pi 5, and
  13 were. What a frame of a scroll has to decide takes the same 3 µs on a
  Mac for 13, 100 and 1,000 shows, and no more rows are painted or kept for
  more shows, so the run was left out. The sample show keeps its pages,
  which are then still tried; one drawn is
  [0104](0104-sample-show-of-photographs.md)'s.
- 2027-01-01: the scroll on a Pi 5 at 3840×2160, 13 shows: right to look
  at, but each of its 7 scrolls was 9 frames in some 257 ms, 33 ms apart,
  every other frame missed, as each was asked for only once the one before
  was told of. Now one is asked for ahead, as a pan's are. Run there, it
  said nothing of its scrolls: the rows were taken to be at rest before a
  scroll's last frame was told of. That mended, each of 9 scrolls there was
  16 frames in 250 ms, none missed.
- 2027-01-01: the scroll, on the host only. It is a curve from the place
  and speed the rows have, so that moving on does not begin it again. Rows
  are painted 24 lines at a time, none over 2.5 ms on a Mac, to fit between
  frames: clearing a whole row at once took 6.
- 2027-01-01: run on a Pi 5 at 3840×2160 with the 13 shows, their catalog's
  `grid` made `{}`: the rows, the triangles and the box were as meant by
  eye, the box went from the first row to the last and back, and the shows
  it rested on were read ahead. No cover, manifest or screen was refused,
  and every buffer was given back.
- 2027-01-01: the first four steps. The fields are `title` and `cover` in
  `show.json` and `small` in each item, and a `grid` with no `pages` is
  drawn. Titles are over the covers' feet, as on the pages, not beneath
  them as this goal first said. Painted on a Mac from 13 shows' thumbs, a
  4K row takes some 80 ms, in pieces of 2 or 3; QEMU cannot show it. The rows jump. With more than three
  rows, they are 80 pixels apart in place of 48, so that only the top of the
  next shows.
- 2027-01-01: the look settled: as now, scrolled, the next row just seen
  and a triangle for more.
- 2026-12-31: written. Nothing tried. Read times are a Pi 5's, from the
  player's own lines: 9.3 MB in 0.56 s.
