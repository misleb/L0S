# 0076: USB input that holds up: a lost answer, and keys on two keyboards

Track: Pi 5 · Status: done · Needs: – · Spec: devices.md, programs.md, demo.md, testing.md

## Why

One `usb-hid` serves every USB keyboard and mouse, so what stops it stops
them all. Reviews of [0075](0075-hid-report-descriptors.md) found these by
reading it and `xhci` ([devices.md](../spec/devices.md#usb)). Each was
there before 0075, and none had been seen to happen. This is how it was.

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

## Steps

- [x] `xhci` ends a control transfer a device does not answer after 5 s:
  its endpoint stopped, its place in the ring passed, its client told.
- [x] `usb-hid` takes answers on a port of their own, apart from reports,
  its requests and its notices on others, all in one set.
- [x] A listener whose port is full is owed the keys let go meanwhile, and
  told them as it has room (`ears.l0`).
- [x] Keys and modifiers are counted over every keyboard.
- [x] `xhci` lets a claim go: asked to, by `release`, as `usb-hid` does
  when an open fails, and by itself when the device is unplugged.
- [x] Only setting 0 of an interface is taken.

## Spec changes

Made: devices.md has the requests, the time limit, the four ports, the
keys shared and the releases owed; programs.md the new file; demo.md the
ports; testing.md the tests.

## Log

- 2026-12-29: done. Host tests play a full report port, a device that never
  answers, a full listener, two keyboards and an unplugged device;
  `tests/usb.sh` passes on QEMU. **Not seen on a device**: QEMU has none
  that never answers, so the 5 s limit is tested by scripted events alone,
  and none of this has run on a Pi 5.
- 2026-12-29: found on the way, and fixed: after a stalled control
  transfer, a client's next request could be queued before the ring's place
  was moved past the stall, was skipped, and was never answered. A request
  now waits until the endpoint is mended.
- 2026-12-29: the same loss of a key let go is in `virtio-input` and `wm`,
  left to [0092](0092-key-releases-not-lost.md).
