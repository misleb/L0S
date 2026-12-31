# 0095: A show starts from the slideshows screen, not from black

Track: Display · Status: done · Needs: 0074 (met) · Spec: slideshow.md

## Why

A show chosen on the slideshows screen starts with a black screen.
`browse_enter` empties the screen and waits for its buffers, and only then
opens the show and reads its first photograph. On a Pi 5 at 3840×2160 that
photograph, a zoom's of 5120×3620, took 2,020 ms to read, black all the
while. Nothing says that the show was chosen, or that it is loading.

The slides' buffers are not the slideshows screen's (`sets_made`), so the
first photograph can be read while that screen stays up.

The first slide was also seen to stutter as it began. The player's own
count for it shows none: 899 frames in 14,984 ms, the longest gap 17 ms.
So what was seen is not yet known.

## Done when

- The slideshows screen stays up from Enter until the first slide's first
  stack takes its place, with no black between.
- A show whose first slide is not ready 250 ms after Enter has `Loading`
  over its picture until it is; one ready sooner never shows it.
- The first photograph of the show the box rests on is read before Enter,
  once the screen's own pictures are in, so that a show chosen after it is
  read starts at once. Moving the box is no slower for it, and a show left
  for another gives its reading up.
- Esc while it loads goes back to the slideshows screen, on the same show.
  A show that cannot be opened, or has no slide that can be shown, leaves
  that screen up and usable, without the message.
- Every buffer of the slideshows screen is given back or used again, as
  now, by the player's own count.
- Host tests cover each of these; QEMU's display serves no `stack`, so it
  never shows the slideshows screen, and what is seen is seen on a Pi 5.
- On a Pi 5 at 3840×2160 a show of zooms starts so, and its first second
  has been looked at for the stutter, with the times of its stacks.

## Steps

- [x] **The screen kept**: the show is opened and its first photograph read
  before anything is cleared; its first stack replaces the slideshows
  screen, whose buffers' releases the show takes in and hands back.
- [x] **Read ahead**: once the box has rested on a show for a moment, and no
  page is being read, that show is opened and its first photograph read
  into a slide's buffer, which Enter takes over, read or still being read.
- [x] **The message**, drawn once as the menu's text is, over the chosen
  show's picture from 250 ms on.
- [x] **Leaving early**: Esc, a refused show and a show with no slide left.
- [x] **The first second**: the times of a first slide's first stacks said,
  and the stutter found or ruled out.
- [x] The Pi 5.

## Spec changes

Made: slideshow.md says what is on the screen while a show loads, what is
read before Enter, the lines said, and in its Limits that one show's first
photograph is kept.

## Log

- 2026-12-31: written, from a show started on a Pi 5 with a BenQ PD2705UA
  at 3840×2160.
- 2026-12-31: the first four steps, by host tests alone. The first slide is
  cut to: a fade would have begun with the page gone. The times of the
  first second's stacks are said at a show's end; no board has said them.
- 2026-12-31: by a review, no page is opened while many replies nobody wants
  are to come, the serial line is asked again after a show that cannot be
  opened, and the message goes at once when Esc leaves for a page not read.
- 2026-12-31: done, on the Pi 5 at 3840×2160: ten shows begun from the
  screen, by a person who saw no black and no stutter. Six had their first
  photograph read in time, and four said `loading` first; every buffer was
  given back after each. In the first second of the zooms the second stack
  was asked with the first, the third 18 to 31 ms after, and the rest 17 ms apart, and the
  longest gap between frames shown was 22 ms, but for one frame missed as a
  slide ended. So the stutter seen before was not seen again, nor its cause
  found. Esc while `Loading` was up was not tried there: host tests alone
  cover it.
