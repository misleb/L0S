# 0077: HDMI sound when the firmware's mode is already the monitor's

Track: Pi 5 · Status: idea · Needs: – · Spec: sound.md, display.md, pi5.md

## Why

On a monitor whose preferred mode is 1920x1080 at 60 Hz, the desktop
comes up and HDMI sound does not:

    hdmi-audio: M2MC is off, so HDMI0 is not up: no sound

Seen on 2026-12-23 on each of three builds booted from a card on an 8 GB
Pi 5, with a monitor that names itself HG556J02. The logs show the rest:
the firmware's `Select resolution HDMI0/2 hotplug 1`; the monitor's
preferred mode, 1920x1080 at 60 Hz; `hvs` turning on CORE and DISP; and no
line of it bringing HDMI0's clocks up.

From the code, that is because of the mode:

- The firmware always sets HDMI0 to 1920x1080, and on these boots left
  M2MC off, as [0063](0063-card-boot-display.md) saw on some of its own.
- `hvs` turns M2MC and PIXEL_BVB on (`hdmi_clocks_ready`) only on its way
  to setting a mode. `mode_preferred` in `edid.l0` returns before that when
  the channel is already of the preferred size.
- `hdmi-audio` asks whether M2MC runs, turns nothing on, and exits.

0063's monitor preferred 3840x2160, so `hvs` always had a mode to set, and
its card boots had sound. By the same code a boot with `hdmi=boot`, with
no EDID, or with no timing `hvs` can set would have none either, if the
firmware left M2MC off; none of these has been tried.

## Not known

- Whether turning the clocks on is enough. 0063 read HDMI0 on such a boot
  and found everything but the clocks set up, but `hvs` then set a mode
  before any sound played. `hdmi-audio` also needs HDMI0 to send HDMI and
  not DVI, which it cannot read until M2MC runs.
- Whether turning them on under a picture already showing disturbs it.
- Why the firmware left M2MC off. These cards had `uart_2ndstage=1`, with
  which 0063's boots had it on.
- Whether this monitor plays sound over HDMI at all. Its EDID as `hvs`
  says it does not tell.

A boot with `hdmi=60` would answer much of this with no change: a rate
asked for makes `hvs` set the mode, and so the clocks, even at the size
the firmware chose. It has not been tried.

## Done when

- A Pi 5 on a 1920x1080 monitor, its mode the firmware's, plays the chime
  over HDMI, with no boot argument.
- The picture does not blink, or the spec says that it does.
- A monitor whose mode `hvs` sets has its picture and sound as before.
- A boot whose M2MC cannot be turned on still says why there is no sound,
  and stalls nothing.

## Steps

- [ ] Boot with `hdmi=60` on that monitor, to learn whether the clocks and
      a mode set are enough for sound.
- [ ] Decide who turns the clocks on when no mode is set: `hvs`, before it
      serves `display`, which `hdmi-audio` waits for, is the likely one,
      as it does so already for a mode.
- [ ] That change, and a run of each kind of monitor on a board.

## Spec changes

- **sound.md**, **display.md**: that HDMI0's clocks run whenever `hvs`
  serves HDMI0, whether or not it set the mode.
- **pi5.md**: what a card boot with `uart_2ndstage=1` was seen to leave
  off.

## Log

- 2026-12-23: found on the boot that finished
  [0072](0072-hvs-bring-up.md), and seen again on two later builds.
  Written up; no code changed.
