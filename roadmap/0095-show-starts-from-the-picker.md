# 0095: A show starts from the slideshows screen, not from black

Track: Display · Status: ready · Needs: 0074 (met) · Spec: slideshow.md, testing.md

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
  stack takes its place, with no black between, by a screen test.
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
- On a Pi 5 at 3840×2160 a show of zooms starts so, and its first second
  has been looked at for the stutter, with the times of its stacks.

## Steps

- [ ] **The screen kept**: the show is opened and its first photograph read
  before anything is cleared; its first stack replaces the slideshows
  screen, whose buffers' releases the show takes in and hands back.
- [ ] **Read ahead**: once the box has rested on a show for a moment, and no
  page is being read, that show is opened and its first photograph read
  into a slide's buffer, which Enter takes over, read or still being read.
- [ ] **The message**, drawn once as the menu's text is, over the chosen
  show's picture from 250 ms on.
- [ ] **Leaving early**: Esc, a refused show and a show with no slide left.
- [ ] **The first second**: the times of a first slide's first stacks said,
  and the stutter found or ruled out.
- [ ] The screen test, and the Pi 5.

## Spec changes

- slideshow.md: what is on the screen while a show loads, and its keys.
- testing.md: what the screen test checks.

## Log

- 2026-12-31: written, from a show started on a Pi 5 with a BenQ PD2705UA
  at 3840×2160.
