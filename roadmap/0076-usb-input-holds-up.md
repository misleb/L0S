# 0076: USB input that holds up: a lost answer, and keys on two keyboards

Track: Pi 5 · Status: idea · Needs: – · Spec: devices.md

## Why

One `usb-hid` serves every USB keyboard and mouse, so what stops it stops
them all. Reviews of [0075](0075-hid-report-descriptors.md) found these by
reading it and `xhci` ([devices.md](../spec/devices.md#usb)). Each was
there before 0075, and none has been seen to happen.

- **A lost answer stops it for good.** While it takes a device it asks
  `xhci` for the configuration, a claim and an open, and waits for each
  answer on the port its reports come to. A port holds 32 messages. If
  reports of a device already open fill it, `xhci` drops the answer
  (`port_tell`, whose send is `SendFull`), and `usb-hid` waits for it for
  ever. So it does if a device never answers a control transfer, for
  which `xhci` has no time limit. 0075 asks one thing more of a keyboard
  that is not a boot interface, a report descriptor.
- **A full listener loses keys let go.** A listener's port holds 32
  messages, and one that finds it full is lost, so a key can stay held
  for a slow listener. A keyboard that reports a bit a key can fill it
  with one report, if more than 32 keys are let go at once.
- **Two keyboards share their keys' state.** The modifiers held are one
  set, so Shift let go on one keyboard, or unplugged with it, is let go
  though another holds it; and a key let go on one stops the repeat of
  the same key held on another.
- **A claim outlives its use.** An interface claimed whose endpoint then
  does not open stays claimed, and so does one whose device is unplugged,
  in `xhci`'s list, until `usb-hid` ends.
- **Alternate settings count as interfaces.** A boot interface's setting
  other than 0 would be claimed and opened as if it were another.

## Done when

- With `usb-hid`'s port kept full of reports while a device is attached,
  or a device that never answers, it goes on serving, shown by a test.
- A listener that was full learns which keys are no longer held.
- A modifier or a key held on two keyboards is let go once neither holds
  it, by host tests.
- `xhci`'s claims are those of devices present and in use, by host tests.
- Only an interface's setting 0 is taken.
