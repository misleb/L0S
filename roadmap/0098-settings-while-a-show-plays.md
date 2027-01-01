# 0098: Settings changed while a show plays

Track: Display · Status: done · Needs: 0097 (met) · Spec: slideshow.md, programs.md, testing.md

## Why

A show plays as it was made. Whoever watches can pause it and move through
it, but cannot leave its captions out, slow it down, or see how the board is
doing, without making the show again or reaching the board from another
machine.

## What can be changed

Each setting has a number key, which works at any time in a show. The key 0
opens a list of the keys, and how each setting is, over the slide while the
show goes on.

| Key | Setting | What it does |
|---|---|---|
| 1 | Captions | shown, or left out |
| 2, 3 | Slide time | shorter, longer, in a few steps from half the show's to three times it; a pan or zoom is stretched with its slide, and a clip keeps its own length |
| 4 | Transitions | as the show says, or every one a cut |
| 5 | Pans and zooms | moving, or the fitted photograph, still |
| 6 | Shuffle | the show's order, or another, each slide once a round |
| 7 | Repeat | the show goes round, or ends after its last slide; it starts as the show's `loop` says |
| 8 | Readout | the board's temperature, how busy its CPUs are, the memory in use, and the frames missed, in a corner |
| 0 | The list | every key and how each setting is, or nothing |

They last until the player ends, for every show it plays, and nothing is
written to the show or the card. Repeat alone starts again with each show,
as its `loop` says.

Left for later: the slide's number and the time left, going to a slide by
its number, a dimmer picture, a time to stop, a clock, the sound's volume
once shows have sound, and settings kept from one start to the next.

## Done when

- Each key does what the table says, on a keyboard and on the remote, and a
  short line over the slide says what it did (`Captions off`) and goes by
  itself.
- The key 0 opens the list and closes it, and Esc or Back closes it. While
  it is open the show goes on beneath, every other key does what it does
  without it, and a setting changed is seen in the list.
- A change is seen at once where it can be: a caption goes or comes, the
  slide's time left is reckoned again. A transition or a pan under way is
  finished as it began.
- Slides joined into one long zoom
  ([0096](0096-one-long-zoom.md)) stay joined when the time is changed, and
  stay together and in order when shuffled.
- With everything as it starts, a show is what it is now, stack for stack.
- The readout is renewed about once a second, and neither it nor the list
  costs a show a frame, by the player's own count of those missed.
- A reading that cannot be had is left out of the readout, and the rest is
  shown. With no `stack` there is no list, line or readout, and the keys
  still do what they do.
- Host tests cover each setting, the order shuffled, the times stretched,
  the list's keys and the readout's text. What is drawn is seen on a Pi 5,
  since QEMU's display serves no `stack`.

## Known

- The keys a show uses now leave the digits and Menu free, and `usb-hid`
  passes on both. The remote's Menu button is the Keyboard page's usage
  0x65, code 127, and its digits the page's own, codes 2 to 9 for 1 to 8.
- `ps` has how busy the CPUs are from the kernel, `mem_info` gives the
  memory, and `tally.l0` counts the frames missed.
- Nothing in L0S reads the temperature. The Pi 5's firmware answers for it
  on the mailbox, which the player may reach already for its menu's way
  back: property tag 0x00030006, in thousandths of a degree. `mailbox_ask`
  sleeps a millisecond before it looks for the answer again, and each of
  150 asked on a Pi 5 took one such sleep, 1.0 ms, so the player can ask
  once a second itself. It waits up to a second for a firmware that does
  not answer, so after one such the player asks no more.
- A buffer the display reads is not to be painted, so the readout needs two,
  in turn.

## Steps

- [x] **The remote's Menu button and the temperature**: what the one sends
  and how long the other takes, on a Pi 5.
- [x] **Settings in the player**: a record of them, the number keys and the
  same as typed words, captions and repeat by it, and the line that says
  what was done.
- [x] **Slide time**, its pans, zooms and joined slides with it.
- [x] **Transitions, and pans and zooms**, left out.
- [x] **Shuffle**.
- [x] **The list**, by the key 0.
- [x] **The readout**: the four numbers in a corner.
- [x] The whole of it on a Pi 5 at 3840×2160, by the remote.

## Spec changes

- slideshow.md: the keys, the list, what each setting does to a show and
  how long it lasts, the readout, and the typed words.
- programs.md: `showoff`'s files, and what it asks the kernel and the
  firmware for.
- testing.md: the tests above.

## Log

- 2026-12-31: written. Nothing tried.
- 2026-12-31: on a Pi 5, by a build that said each report and is not kept:
  a G20S Pro's Menu button sends 0x65, which `usb-hid` named already, and
  its digits 1 to 8 the usages 0x1E to 0x25. The firmware gave the
  temperature 150 times of 150, 1,008 to 1,010 us each, 41.7 degrees, with
  the slideshows screen up.
- 2026-12-31: captions and repeat, by key and by word, and the line that
  says what was done, tested on the host and, but for the line, on QEMU.
- 2026-12-31: on a Pi 5 at 3840×2160 both keys do what they say, the line
  keeps up with quick presses, and captions left out stay out for the next
  show. In a slide that zooms by 64ths, with the line shown seven times,
  its buffers made the first, 898 frames came in 14,967 ms, the longest gap
  18 ms: none missed.
- 2026-12-31: slide time, by key and by word, tested on the host and, for
  the key, the word and what is said, on QEMU.
- 2026-12-31: on a Pi 5 at 3840×2160 the slide time was changed 23 times in
  a show of joined zooms, from 50 to 300 hundredths and back. By eye it
  stayed smooth and joined. Of the zooms the log has whole, at 50 to 200
  hundredths, the longest gap between frames was 20 ms: none missed.
- 2026-12-31: in that run a pause was followed by 350 ms with no frame, and
  `hvs` said that no end of frame came in 50 ms and polled from then on.
  The player says what joined slides held back, up to 4,000 characters, at
  its first pause; that many take 347 ms on the serial line at 115,200
  baud, which is likely the cause and has not been tried.
- 2026-12-31: transitions, and pans and zooms, left out by key and by word,
  tested on the host and, for the key, the word and what is said, on QEMU.
  Not seen on a Pi 5 yet.
- 2026-12-31: on a Pi 5 at 3840×2160 both keys do what they say, and what
  was set carried from a show of fades to one of joined zooms. A fade had
  its 30 frames in 500 ms again once transitions were back. With pans left
  out the photographs were read at 3840×2160, in about 0.95 s and not 1.9,
  and the key pressed twice within a slide had the next one read again each
  time and still shown within 34 ms of its time. Of the zooms that ran
  whole after that, the longest gap was 20 ms: none missed.
  Leaving the joined show after its second round, `hvs` said again that no
  end of frame came in 50 ms, as what was held back was said.
- 2026-12-31: what was a panel opened by the remote's Menu button, with a
  line to move to and change, is a list opened by the key 0, as the number
  keys change each setting themselves and the other keys go on as they are.
  The Menu button does nothing.
- 2026-12-31: shuffle, the list and the readout, tested on the host and, for
  the keys and what is said, on QEMU. What is held back to be said now goes
  a line at a time, and a key's move no longer waits for much of it. The
  frames missed are counted only while a slide moves, so the log no longer
  has a pause as frames missed. None of it seen on a Pi 5 yet.
- 2026-12-31: on a Pi 5 at 3840×2160 the list, shuffle and the readout were
  each turned on and off in a shuffled show of zooms and clips. Of 21 zooms
  one missed a frame, its last, after 29 ms; the longest gap in the others
  was 18 ms. `hvs` no longer said that an end of frame did not come.
- 2027-01-01: the readout's temperature in F too, tested on the host.
- 2027-01-01: the list becomes a menu, with more choices, that are kept, in
  [0102](0102-settings-menu-in-a-show.md), which takes the keys 4 to 8 away
  again.
- 2027-01-01: done. By the remote, on a Pi 5 at 3840×2160: captions, slide
  time, transitions, pans and zooms, shuffle and the readout.
