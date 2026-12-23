# 0075: Keyboards that describe their reports: remotes and media keys

Track: Pi 5 · Status: active · Needs: – · Spec: devices.md, pi5.md, programs.md, testing.md

## Why

L0S's USB stack ([devices.md](../spec/devices.md#usb)) drives boot
keyboards and mice only, in the boot protocol, and never reads a report
descriptor. Many keyboards are not boot keyboards: a TV-style remote's
dongle, a media keyboard, a combined keyboard, mouse and microphone. Their
keys come in reports that the device describes, with report IDs, and their
media keys (OK, Back, Home, play and pause, volume) on the consumer page,
which a boot keyboard has no place for.

The one at hand is a G20S Pro air-mouse remote, whose 2.4 GHz dongle
(4842:0001) is audio, a keyboard, a mouse and a vendor interface, none of
them a boot interface. Every button it has is a standard usage: keyboard
page for arrows, digits and paging, consumer page for Select, Back, Home,
volume and media, generic desktop for power. So nothing here is
device-specific: one parser and the standard usage table serve them all.

The dongle, as Raspberry Pi OS read it on the Pi 5 (2026-12-15), and what
this goal does with each interface:

| Interface | What it is | Here |
|---|---|---|
| 0, 1 | USB Audio: the voice button's microphone | not this goal; `usb-audio` may attach it as a microphone |
| 2 | HID keyboard, not boot: report 1 keys and modifiers, report 3 one consumer usage of 16 bits, report 5 system power and sleep | taken (step 1) |
| 3 | HID mouse, not boot: report 2, three buttons, x, y, wheel | step 3 |
| 4 | HID, vendor page, 64-byte reports | left alone |

With its air mouse on, the remote sends OK and Back as interface 3's
buttons instead of interface 2's keys.

## Done when

- `usb-hid` takes a HID interface whose protocol is a keyboard's and that
  is not a boot interface: it reads the report descriptor, leaves the
  interface in the report protocol, and opens its interrupt endpoint.
- A pure parser reads a descriptor's input reports: usage pages, usages
  and their ranges, logical ranges, report size and count, report IDs,
  array and variable inputs, collections. A descriptor it cannot use is
  refused with why, and the interface left alone.
- Keyboard-page usages reach listeners of `keyboard` as a boot
  keyboard's keys do. Consumer and system usages reach them as the Linux
  key codes Linux's `hid-input` gives them. Unknown usages are dropped.
- Boot keyboards and mice work as before.
- Host tests of the parser and the mapping, with the remote's own
  descriptor, a boot keyboard's, and malformed ones; the remote's keys
  seen on a Pi 5.

## Steps

- [x] `usb-hid` reads report descriptors, and keyboards' and consumer
  controls' reports by them.
- [x] The remote's keys seen by a program on a Pi 5.
- [ ] A mouse that is not a boot mouse (the remote's air mouse, whose OK
  and Back become its buttons) read by its descriptor too, and a
  keyboard whose interface names no protocol, which only its descriptor
  tells from a mouse.

## Spec changes

- **devices.md**, USB: `usb-hid` takes boot keyboards and mice, and HID
  keyboards that are not boot keyboards, by their report descriptors;
  what it sends for consumer and system usages; what a descriptor it
  refuses looks like.
- **devices.md** names the device tested, as it names the Yeti Nano: the
  G20S Pro's dongle, 4842:0001, its keyboard interface taken.
- **testing.md**: `report_test.l0`, whose remote's descriptor is Linux's
  `report_descriptor` for 4842:0001, read on the Pi 5.
- **programs.md** and **pi5.md**: `usb-hid`'s rows.

## Log

- 2026-12-15: written for the G20S Pro remote. Its buttons were read on
  the Pi 5's Raspberry Pi OS first: every one a standard usage, none on a
  boot interface.
- 2026-12-15: step 1. `usb-hid` takes a keyboard that is not a boot
  interface by its report descriptor; consumer and system usages reach
  `keyboard` as Linux's key codes. Host tests: `hid_test` 49,
  `usb-hid_test` 21, `usbdesc_test` 20.
- 2026-12-15: a review's finding. A transfer shorter than the configuration's
  length is refused, and so are an input of no bits, a report id past
  one byte, a long item, a delimiter and a reserved item. Push and pop
  keep a stack of four global states. The remote and a boot keyboard
  still give the same keys. Host tests: `hid_test` 60, `usb-hid_test`
  21, `usbdesc_test` 20.
- 2026-12-15: run on a Pi 5 (a build with this change), the G20S Pro's
  dongle in: `usb-hid` served interface 2 as a keyboard, and every
  button reached the program reading keys.
- 2026-12-23: brought to `main` after 0072, numbered 0075 as 0073 and
  0074 were written meanwhile. An array's value now counts usages from
  the logical minimum, as `hid-input` counts them; it was taken as the
  usage itself, right only where the two minimums are the same, as the
  remote's and a boot keyboard's are. Host tests: `hid_test` 61,
  `usb-hid_test` 21, `usbdesc_test` 20.
- 2026-12-23: this version run on a Pi 5, its desktop up, the dongle and
  a boot keyboard and mouse's receiver in: `usb-hid` served interface 2
  as a keyboard, and all 29 buttons that send a key gave their codes to a
  program listening to `keyboard`, a held one repeating and the boot
  keyboard typing beside them. Up, OK and Back were missing from the
  first pass and came each time in the second, and the boot mouse did
  not move the pointer in the first; why is not known. Started again
  from power off, the mouse moved it throughout, the remote's keys
  pressed and held meanwhile.
- 2026-12-23: two reviews of the change, by ChatGPT and by Gemini, each on
  its own, found valid descriptors misread (32-bit usages, listed arrays,
  mixed usages, signed and upper logical ranges), a value that means
  nothing taken for a rollover, which left a key held, a report that took
  0.4 s to read, and the driver's side of it hardly tested. The reading
  is now `report.l0`, a file of its own, `hid.l0` again as it was before
  this goal, and the same report takes 0.3 ms, both on the host. Host
  tests: `report_test` 65, `hid_test` 25, `usb-hid_test` 25. What they
  found that was there before is [0076](0076-usb-input-holds-up.md).
- 2026-12-23: the same two looked again at the fixes. ChatGPT found a
  descriptor that took 0.8 s to read, a rollover in an array of its own
  passed over, buffered bytes read as keys, and arrays and class
  descriptors judged by what they could not say. Gemini found a volume
  knob's turn read as a key held, which then repeated for ever, another
  setting's descriptor length taken, and ranges cut short accepted. Each
  is fixed, with a test but for the time.
- 2026-12-23: the fixed version ran on the Pi 5: all 29 buttons gave their
  codes, volume up held repeated until let go, none stayed held, and the
  boot keyboard typed. One of the first three presses of Up was not seen;
  the next five were. Why is not known.
