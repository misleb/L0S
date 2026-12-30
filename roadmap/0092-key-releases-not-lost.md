# 0092: No key release is lost between the keyboard and a program

Track: Desktop · Status: idea · Needs: 0076 (met) · Spec: devices.md, desktop.md, sound.md

## Why

A port holds 32 messages, and a notice sent to a full one is lost. For a
key let go, the program then takes it as held until it is pressed again.
[0076](0076-usb-input-holds-up.md) made `usb-hid` owe a full listener its
releases, and tell them once there is room. The other places on a key's way
do not:

- **`wm`** passes each key on to the front window's client, whatever
  comes of the send. So on the desktop a slow program can still miss one,
  with a USB keyboard too. It matters most to a game, which acts on what is
  held ([0091](0091-side-scroller.md)).
- **`virtio-input`**, QEMU's keyboard, tells its listeners by
  `listeners_tell`, which keeps a full one and loses the notice.

Beside them, `usb-audio` still takes the answers to its requests on the
port its notices and sound come to, as `usb-hid` did before 0076, and could
wait for one that was dropped.

## Done when

- A client of `wm`'s whose port was full learns which keys are no longer
  held, by host tests, and so does a listener of `virtio-input`'s.
- `usb-audio` goes on serving with its notices' port kept full, by a test.

## Steps

To be written. `usb-hid`'s `ears.l0` may serve all three as a library.

## Log

- 2026-12-29: written from 0076. Found by reading; none seen to happen.
