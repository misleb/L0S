# 0077: HDMI sound when the firmware's mode is already the monitor's

Track: Pi 5 · Status: active · Needs: – · Spec: sound.md, display.md, pi5.md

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

## The clocks alone are enough

Tried on that board and monitor on 2026-12-23, the desktop showing and
M2MC off since boot, with nothing changed but what was typed at the shell:

- `run hvs hdmi` turned M2MC on at 648 MHz and PIXEL_BVB at 324 MHz, and
  set no mode. Its read of HDMI0 after gave the values 0063 records
  (HORZA `0x0058c780`, VERTA0 `0x05000438`, SCHEDULER_CONTROL
  `0x000cb00b`). The user, watching, saw the picture stay steady.
- `run hdmi-audio` 20 s later attached `hdmi0` at 48 kHz, and the chime
  was heard. The picture stayed steady then too.

## Not known

- Whether another monitor stays as steady: this is one run on one.
- Why the firmware left M2MC off. These cards had `uart_2ndstage=1`, with
  which 0063's boots had it on.

## Done when

- A Pi 5 on a 1920x1080 monitor, its mode the firmware's, plays the chime
  over HDMI, with no boot argument.
- The picture does not blink, or the spec says that it does.
- A monitor whose mode `hvs` sets has its picture and sound as before.
- A boot whose M2MC cannot be turned on still says why there is no sound,
  and stalls nothing.

## Steps

- [x] The clocks turned on by themselves on that monitor, to learn whether
      they are enough for sound, and whether the picture blinks.
- [x] Decide who turns them on when no mode is set: `hvs`, before it
      serves `display`, which `hdmi-audio` waits for, as it does so
      already for a mode.
- [x] That change, and a run on a board with a monitor that prefers the
      firmware's mode.
- [ ] A run with a monitor whose mode `hvs` sets, as 0063's 4K one.

## Spec changes

- **sound.md**, **display.md**: that HDMI0's clocks run whenever `hvs`
  serves HDMI0, whether or not it set the mode.
- **pi5.md**: what a card boot with `uart_2ndstage=1` was seen to leave
  off.

## Log

- 2026-12-23: found on the boot that finished
  [0072](0072-hvs-bring-up.md), and seen again on two later builds.
  Written up; no code changed.
- 2026-12-23: the clocks turned on by hand, beside the running desktop:
  no blink, and the chime heard. No code changed.
- 2026-12-23: `hvs` turns them on in `taken_over`, whatever set the mode.
  A cold boot from a card on that board and monitor, with nothing typed:
  M2MC and PIXEL_BVB off, then on at their rates, 0.33 to 0.35 s after the
  kernel started; `hdmi0` attached at 0.37 s; the chime at 3.4 s, heard,
  and no blink seen. What the two clocks cost in power was not measured;
  they stay on, as they do where `hvs` sets a mode. A firmware that
  answered for CORE and DISP and then not at all for these would hold the
  screen back by some 14 s, by reading the code; none has been seen to.
