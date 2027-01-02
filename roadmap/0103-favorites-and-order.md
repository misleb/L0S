# 0103: Favorites, other orders, and a show played small on the slideshows screen

Track: Display · Status: done · Needs: 0100 (met) · Spec: slideshow.md, programs.md, testing.md

## Why

With some dozens of shows on the slideshows screen
([0100](0100-slideshows-screen-drawn.md)), the ones watched most are to be
found among the rest each time, and a cover and a title do not always say
what is in a show. The screen is to stay as plain as it is: nothing is added
to a cover but the one the box is on.

## Done when

- The player keeps, for each show, how often it was played, when it was last,
  and whether it is a favorite, in a file of its own on the card and never in
  the show, as [0102](0102-settings-menu-in-a-show.md) keeps what is set.
- The screen is in one of these orders, kept too: as the catalog has them, by
  name, last played first, most played first, or favorites first; each either
  way round. And it shows every show, or those of one category.
- These are chosen in a bar over the rows, dark and seen through: `Sort by:`
  and the order in a box, a small button for which way round, `Category:`
  and the category in a box. The box the keys are on has a white edge. Up
  from the first row brings it, Down or Esc puts it away, and it is there at
  no other time.
- The cover the box is on, and no other, has a small heart, filled for a
  favorite, and a small eye. One key of a remote turns the heart, another
  plays the show in its cover's place, quickly, from its small pictures.
- A show counts as played once it has been up for a minute, and a preview
  never does.
- A file that is missing or damaged loses the counts and never a show.

## Known

- The player takes keys alone; a pointer is
  [0105](0105-pointer-on-the-slideshows-screen.md)'s.
- A board with no network and no battery does not know the time, so what was
  played last is kept as an order, and a date only where there is one.
- A show is known by its catalog ID. One exported again under another ID
  would begin anew.
- A catalog from ShowOff has each show's `categories`, `slideshowDate` and
  `eventDate` already; `spec/slideshow.md` does not say so, and the player
  reads none of them. Few shows have a date, and many a name that begins
  with one, so there is no order by date.
- The rows are laid out by a show's place in the catalog (`shelves.l0`'s
  tiles), which is also how a show is chosen and come back to, so an order
  goes between the two in one place.

## The design

- **Kept.** A word `history=/PATH` names the file, as `settings=` does the
  settings': a first line that says what it is, then a line for each show
  with its ID, how often it was played, its place among the last played, and
  whether it is a favorite. It is written by a new name renamed over the
  old, and never while something on the screen moves. A show no longer in
  the catalog keeps its line, for when it comes back. The order, which way
  round and the category are in the same file: they are this screen's.
- **Ties** are in the catalog's order, either way round. A show never played
  is after those that were, and before them the other way round.
- **The bar.** Left and Right go between its three parts. Enter or a
  remote's OK opens a box's choices, as in the settings menu, or turns the
  order round. The rows change at once beneath it, from the top, with the
  box on the first show. The categories are those the catalog's shows have,
  after `All`, so none is ever empty; a category kept that is gone is `All`.
- **The heart and the eye** are in the corner of the cover the gold box is
  on. 1 on a keyboard or a remote, or F, turns the heart; 2, or P, begins and
  ends the preview. Neither key does anything on that screen today.
- **The preview** shows each slide's small picture for a second, cut to, in
  the cover's place and as it is read, round and round, until the box moves,
  the show is played or the key is pressed again. A slide with no small
  picture is passed over, and a show with fewer than two has no eye.

## Steps

- [x] What is kept of each show: read, written, and counted after a minute
  of a show.
- [x] The orders and the categories, pure, and the rows drawn by them.
- [x] The bar over the rows, its keys, and what it is set to kept.
- [x] The heart on the cover the box is on, and its key.
- [x] The preview in the cover's place, and its key.
- [x] The Pi 5: each of these seen, kept over a restart, and no frame of a
  scroll missed.

## Spec changes

- slideshow.md: the words and the file, the orders and the bar, the keys,
  the heart and the preview, and the catalog's `categories`.
- programs.md: `showoff`'s words. testing.md: the new tests.

## Log

- 2027-01-01: written. Nothing tried.
- 2027-01-01: a bar with the order, which way round, and the category, in
  place of one key that goes through the orders.
- 2027-01-01: the steps written. Order by date left out, and the pointer made
  an idea of its own, 0105.
- 2027-01-01: all but the board built, and tested on the host. A row given
  other shows keeps its strip on the screen until its own is painted, or the
  rows went black for a moment at each change; the pretended display found
  that with few spare strips a bare row had to be painted before those.
- 2027-01-01: read by an independent reviewer. Enter just after a sort could
  play a show other than the one still seen: it now waits for the rows. A
  preview's picture the display refused was shown anyway, a typed `enter` in
  the bar ended the serial line, and an ID no show may have could be kept as
  a favorite: each put right. `make check`, `make test` and `make e2e` run.
- 2027-01-01: seen on a Pi 5 at 3840×2160 with 15 shows in four rows: the
  five orders, a category, four favorites and previews of seven shows. Each
  scroll logged was 16 frames in 249 ms, the longest gap 16 ms, so none was
  missed. The order and the favorites were in the file on the card. Left: a
  show up for a minute and counted, and all of it there after a restart.
- 2027-01-01: a square cover was seen cut to little more than its upper half,
  on the screen and in the preview: every picture not taller than wide
  filled its place. Now one that would lose over three tenths is whole.
- 2027-01-01: on the Pi 5 a show up for over a minute was counted and came
  first by last played, one up for a moment was not, and the order, the
  favorites and the count were there after a restart. The square cover was
  seen whole. No scroll missed a frame. Done.
