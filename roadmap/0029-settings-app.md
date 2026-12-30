# 0029: Settings, an app for the system's configuration

Track: Desktop · Status: idea · Needs: 0028, 0008, 0020 · Spec: programs.md, desktop.md, toolkit.md, network.md, boot.md, pi5.md, testing.md

## Why

Everything about L0S's configuration is fixed when it is built, or
changed by hand in a file or at the shell:

- The desktop's wallpaper is `wm`'s `/etc/splash.ppm`, which 0028 makes
  the wallpaper's image. Nothing chooses another.
- The look is fixed. `ui_style` is `UiDark` in `theme.l0`, "the one
  place a light/dark setting will be read", but no setting exists. The
  fonts are the ones built in (0019's font service, 0020's proportional
  text), and the cursor set is the one `fonts/cursors.paths` holds
  (0008).
- Boot options are `cmdline.txt`'s words on a Pi 5's card (`root=`,
  which `install --boot --root` writes) and `inittab`/`/etc/system`
  lines, edited by hand.
- The Pi 5's bootloader settings are read and changed with `eeprom`
  at the shell ([pi5.md](../spec/pi5.md)), and only an expert knows
  what `BOOT_ORDER=0xf21` means.
- The network is whatever `inet`'s arguments in the inittab say, `dhcp`
  or a fixed address ([network.md](../spec/network.md)), set only by
  editing that line and booting again.
- The time zone is US Pacific, fixed in `rtc clock` (0056).

GNOME's answer is Settings: one app, a sidebar of panels, each panel
changing one thing and saying what it changed.

## Done when

- To be written. What it will at least hold:
  - A Settings app in the launcher, and opened by the top bar's status
    menu's gear, its settings button (both done,
    [desktop.md](../spec/desktop.md)), GNOME's layout (a sidebar of
    panels, each a page of rows), with these panels:
    - **Appearance:** the desktop's wallpaper, chosen from images on
      the system (the boot splash, 0028's driver frame, stays fixed);
      dark or light style; the default fonts; the cursor set.
    - **Network:** DHCP or a fixed address, netmask, gateway and name
      server, what `inet info` and `dns` say now, applied without
      booting again where `inet` can take it.
    - **Date & Time:** the time zone. `rtc clock` serves it, fixed at
      US Pacific time by 0056 until this panel can change it, in
      `clock_zone_at` (`user/sbin/rtc/zone.l0`), the one place every
      client asks; other zones' rules are 0057's.
    - **Sound:** the default output and input, and each device's volume
      or gain, kept in `/etc/audio` (done,
      [sound.md](../spec/sound.md#the-settings)); and still to do the
      volume the status menu's slider sets kept there too, so that it
      holds across boots; and what is playing moved to a new default,
      which now is only for what opens next.
    - **Boot:** the boot volume's `cmdline.txt` words (the root, and
      others), and what `/etc/system` starts.
    - **Raspberry Pi** (only on a Pi 5): the bootloader's settings
      `eeprom` changes, `BOOT_ORDER` above all, named in words ("SD
      card, then network"), with the update and its reboot said before
      they happen.
  - Settings kept in files on the system volume, read by the programs
    that use them, so a setting holds across boots and is the same
    whether the app or a shell wrote it.
  - Each change seen at once by the programs it concerns where it can
    be (`wm`'s wallpaper, every window's style), else said to need a
    restart.

## To decide

- Where settings live and in what form: one file per area under
  `/etc` (`/etc/settings/appearance`...), or one store. Who writes it:
  the app itself, or a settings service that programs ask and that
  tells them of a change (a `settings` protocol, as `font` is served).
- How a running window learns of a style change. `ui_style` is a
  constant; it would become a value the toolkit is told and repaints
  every window for.
- What `wm` accepts as a wallpaper: only PPMs `tools/` made, or
  anything `svg.l0` draws, rendered on the board (slow: seconds for a
  full screen).
- Whether the network panel needs `inet` to take new settings while
  running, a new request, or restarts it.
- Whether boot options and `/etc/system` edits are this app's job or
  0027's installer's, which writes `cmdline.txt` first.
- Settings with no GUI: a `settings` shell command, so e2e cases can
  set and read them.

## Steps

None yet: an `idea` until Done when is written.

## Spec changes

To be written with the steps.

## Log

- 2026-10-28: written. It needs 0028 for the wallpaper as an image,
  0008 for a cursor set to choose from, and 0020 for fonts to choose
  among; the Network and Raspberry Pi panels need none of these and
  could come first.
- 2026-10-30: a Date & Time panel, for the time zone 0056 fixed at US
  Pacific in `rtc clock`; any other zone needs 0057's rules.
- 2026-11-06: the top bar's status menu has a settings button that does
  nothing yet: Settings is what it will open. A Sound panel, since the
  menu's volume slider sets the server's volume only until a reload or
  a boot.
- 2026-12-28: [0086](0086-settings-startup.md) is the first step toward
  this goal. It added Settings with one panel, Startup, which covers what
  `/etc/system` starts, plus `/bin/startup`, the `settings` command this
  goal asked for, though only for that one file. The Boot panel's
  `cmdline.txt` words are still to do. New panels go beside Startup in
  its sidebar.
- 2026-12-29: the status menu's settings button opens Settings, and the
  Sound panel chooses the default output and input: the audio server's
  new `default ID` makes it so at once, without the volumes a `reload`
  would reset, and the panel keeps it in `/etc/audio`.
- 2026-12-30: the Sound panel shows each device by a label, the monitor's
  name for HDMI and what a USB device calls itself, which the drivers
  give the audio server as they attach; `/etc/audio` keeps the names it
  did. Each output has a volume slider and each input one of its gain,
  in decibels, to +12, kept in `/etc/audio` too; each input a live meter;
  and each output a button that plays a test sound, left then right.
  Recording that sound showed the server losing frames its driver had no
  room for, some 0.1 s or more early in anything played, which it now
  keeps. Tried on a Pi 5, installed with `install --net`.
