# 0103: Favorites, other orders, and a show played small on the slideshows screen

Track: Display · Status: idea · Needs: 0100 (met) · Spec: slideshow.md, programs.md, testing.md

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
  name, by the show's date, last played first, most played first, or
  favorites first; each either way round. And it shows every show, or those
  of one category.
- These are chosen in a bar over the rows, dark and seen through: `Sort by:`
  and the order in a box, a small button for which way round, `Category:`
  and the category in a box. The box the keys are on has a white edge. Up
  from the first row brings it, Down or Esc puts it away, and it is there at
  no other time.
- The cover the box is on, and no other, has a small heart, filled for a
  favorite, and a small eye. One key of a remote turns the heart, another
  plays the show in its cover's place, quickly, from its small pictures.
- Where there is a pointer, resting it on a cover moves the box there, a
  click on the heart or the eye does what the keys do, and one on the cover
  plays the show.
- A show counts as played once it has been up for a minute, and a preview
  never does.
- A file that is missing or damaged loses the counts and never a show.

## Known

- The player takes keys alone: on the bare display it listens to no pointer
  and draws none. A remote has no pointer, so each thing needs a key first.
- A board with no network and no battery does not know the time, so what was
  played last is kept as an order, and a date only where there is one.
- A show is known by its catalog ID. One exported again under another ID
  would begin anew.

- A catalog from ShowOff has each show's `categories`, `slideshowDate` and
  `eventDate` already; `spec/slideshow.md` does not say so, and the player
  reads none of them.

## To be settled

- Whether a box opens into a list, as the settings menu does, or Left and
  Right go through what it can say, which draws less.
- The keys for the heart and the eye.
- What is shown where a category, or favorites, has no show in it.

## Steps

To be written.

## Log

- 2027-01-01: written. Nothing tried.
- 2027-01-01: a bar with the order, which way round, and the category, in
  place of one key that goes through the orders.
