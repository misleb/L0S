# Devices

## Randomness

`virtio-rng` ([user/sbin/virtio-rng](../user/sbin/virtio-rng/virtio-rng.l0))
drives QEMU's virtio-rng, which every boot gives the board
(`tools/qemu-boot.sh`, the Makefile's `DEVICES`, `tests/e2e.sh`), and
which reads the host's `/dev/urandom`. It serves **the random protocol**
([user/lib/proto/random.l0](../user/lib/proto/random.l0)) as `random`:

| Request | Does |
|---|---|
| `bytes N` | `random HEX`: N bytes, 1 to 1024, that the device gave, as 2N lowercase hex digits |

`random_bytes` asks for some, at once with no waiting, and says why
there are none when no driver has registered `random`, so its clients do
without on a board with no device: `fs`, which makes the noise of a new
partition's UUID of it (see [Volumes](storage.md#volumes)), falling back to the
clock's mixer, and `inet`, which keys TCP's first sequence numbers with
a word of it (see [The network](network.md#the-network)), falling back to the
clock alone, and TLS, which has no such fallback and refuses to connect
(see [TLS](network.md#tls)). `run random [N]` writes N bytes.

On a Raspberry Pi 5, `rng200` ([user/sbin/rng200](../user/sbin/rng200/rng200.l0))
serves the same protocol from the BCM2712's own generator, an RNG200
(`brcm,bcm2711-rng200`, at 0x107D208000, 0x28 bytes, no interrupt), set
up and read as Linux's `iproc-rng200.c` does that model: if it is off,
it is told to throw away its first 0x40000 bits, to fill its FIFO to 2
words, and turned on, sampling at 1 MHz (`CTRL` 0x7FFF); a request
waits until it has made more than 16 bits, then takes the FIFO's words
as they come, each least significant byte first, sleeping 50 us while
the FIFO is empty. A failed health test (`INT_STATUS`'s NIST or lockout
bit) restarts it once, as Linux's restart does; a second, or a FIFO
empty for a second, refuses the request. L0 gives the generator as a
region on the Pi 5 (its roadmap 0151, from
`probes/driver/REQUEST-pi5-rng.md`); on QEMU's board there is none, and
`rng200` says so and exits 0. On a Pi 5 it has run, serving `inet` and
`https://`.

## USB

USB is how a keyboard, a mouse and a microphone reach a Raspberry Pi 5,
whose ports are on RP1, the southbridge behind PCIe: two Synopsys DWC3
controllers, each an xHCI in host mode. QEMU has no Pi 5, but its virt
board takes a `qemu-xhci` on PCIe, with a `usb-kbd` and a `usb-mouse` on
it (`QEMU_INPUT=usb` in `tools/qemu-boot.sh`), and its `usb-tablet`, as
the demo has, its `usb-audio`, a speaker, or a device of the host passed
through (`QEMU_USB`, which gives the controller 8 USB 2 ports, not
QEMU's 4, past which QEMU puts devices behind a hub of its own). So one
driver serves both, and only how it finds its controllers differs:

```
 usb-hid: keyboard and pointer, each on a port of its own --- wm, vt, keys,
                    |  usb (proto/usb.l0)                 as from virtio-input
 usb-audio ---------+------ audio (sound.md) ------ rec, speech
                    v
                  xhci (dev): every controller, rings, ports, enumeration,
                    |         control transfers, IN endpoints polled,
                    |         isochronous endpoints streamed
                    |  pci (proto/pci.l0), QEMU only
                  pcie (dev): the ECAM read, BARs put in the MMIO window
```

**It runs on QEMU** (`tests/e2e/usb`, `tests/usb.sh`): the keyboard
types in the shell, and the mouse and the tablet move the pointer and
click. L0's
runtime gives the regions it needs, QEMU's PCIe ECAM and MMIO window and
the Pi 5's RP1, and `frame_sync`, which `dma_sync` (call 293) offers
drivers, for the Pi's DMA, which does not see the CPU's caches; L0S
asked for them in [probes/usb](../probes/usb/REQUEST-pcie-rp1-cache.md).
Everything the stack decides is pure and tested on the host: `xhci`'s
`core.l0` is a state machine of one controller, driven in its tests
through usb-kbd's whole enumeration, a stall, an unplug and a full-speed
device, and its shell only carries out the writes, doorbells and
messages it says, cleaning each page of the controller's memory as it
writes it and cleaning and invalidating it before it reads it.

**The usb protocol** ([user/lib/proto/usb.l0](../user/lib/proto/usb.l0)),
which `xhci` serves as `usb`; a device is DEV, a number never given
twice, and numbers are decimal:

| Request | Answer |
|---|---|
| `listen` | `ok`; then to the reply port a notice `uat` of each device there and each plugged in later (DEV, vendor, product, speed), and `udt` of each unplugged |
| `devices` | a line `DEV VID PID SPEED` for each device |
| `descriptor DEV`, `config DEV` | its device descriptor's bytes, or its first configuration's, all of them, in hex |
| `claim DEV IFACE [PORT]` | `ok`, the interface PORT's, or the asker's reply port's if it names none, until it is released or that port or the device is gone; or `error: taken` |
| `release DEV IFACE [PORT]` | `ok`, the interface no longer that port's; or `error: not claimed` |
| `control DEV TYPE REQ VALUE INDEX LEN [BYTE...]` | a control transfer: for IN, the bytes the device gave, in hex; for OUT, `ok` once the BYTEs, LEN of them, are sent; `error: stall` if the device refused it, and `error: no answer` if it has not answered in 5 s |
| `open DEV EP [PORT]` | `ok`, and IN endpoint EP of an interface PORT, or the reply port, holds polled: each report a notice `uin` (DEV, EP, the bytes) to that port. An isochronous endpoint, IN or OUT, of the setting the asker chose (`SET_INTERFACE`, a `control`) streams instead: a packet each interval, and a `uin` for each 10 packets, or as many of the endpoint's largest as fit a message, an IN one's bytes joined, an OUT one's empty, its packets having gone as silence ([Isochronous endpoints](#isochronous-endpoints)) |
| `close DEV EP` | `ok` |

**The pci protocol** ([user/lib/proto/pci.l0](../user/lib/proto/pci.l0)),
which `pcie` serves as `pci`:

| Request | Answer |
|---|---|
| `devices` | a line for each function: `BDF VENDOR DEVICE CLASS IRQ` and each of its six BARs' base and size; IRQ is its INTx line's interrupt, 35 to 38, shared by every fourth slot, or its MSI once it has one |
| `find CLASS` | the lines of those of the 24-bit class CLASS, an xHCI's 787248 (0x0C0330) |
| `msi BDF` | the function given an MSI, the next of the GICv2m frame's 80 to 143, through its MSI capability or else the first entry of its MSI-X table, which `pcie` reaches through the function's BAR, and its INTx turned off: the interrupt, the same one if asked again, or `error: it can signal no MSI` (QEMU's `sdhci-pci`) or `error: no MSI left`. Only a function whose driver asks is given one, so `pcie` changes nothing of a device no driver drives |

`xhci` and `sdhci` ask for an MSI first, through `pci_interrupt`, and
bind their INTx line if refused. QEMU's `qemu-xhci` has MSI-X only, so it
is given entry 0 of its table, which serves interrupter 0. A board given
no network of its own, as `l0 boot` gives the e2e cases and
`tools/qemu-boot.sh` without `QEMU_NET`, gets QEMU's default network
card, a virtio-net-pci, at 00:01.0, which moves the other functions down
a slot, and so their INTx lines; the demo, on QEMU's user network, has
none.

`xhci` brings each device up alone: a USB 2 port is reset, 100 ms after
the device is seen (USB 2's debounce), until it is enabled; after 50 ms
of the reset's recovery, Enable Slot gives it a slot, Address Device its
address, and 10 ms more SET_ADDRESS's recovery; then
GET_DESCRIPTOR reads 8 bytes, whose packet size Evaluate Context gives the
default endpoint if it differs, then all 18, then 9 of the configuration
and all wTotalLength (2 KB at most), and SET_CONFIGURATION chooses the
first. Commands go one at a time, and a stalled default endpoint is
reset and sent past the transfer. A control transfer not done in 5 s
(`control_ms`, Linux's limit) is given up: the endpoint is stopped, or
reset if it had just stalled, and sent past it, so a device that never
answers holds up neither its client nor the ports waiting to be brought
up. Until the endpoint is sent past a transfer, no other is put on its
ring. The time is kept by the kernel's alarm (`ActWatch`). Each ring is a DMA page, 127 TRBs a
pass and its buffer in the second half, and a TD never straddles the
Link TRB. A device costs 3 pages, an endpoint opened 1, from each
controller's 64. After each interrupt `xhci` writes ERDP with Event
Handler Busy cleared, even when it read no event, as Linux's `xhci_irq`
does: an event read before interrupt moderation set its IP leaves EHB
set with nothing new to read, and while EHB is set the controller
raises no interrupt. On the Pi 5, RP1's vectors for the two controllers
are routed level-triggered, as a DWC3's line is, and acknowledged in
RP1 after each interrupt and once as each is bound: one RP1 sent before
then, for what the firmware left pending, reached no one, and RP1 sent
none again until acknowledged. Either left both devices hung after
their ports' resets.

One `usb-hid` serves both names, started with no argument: it claims
every boot keyboard and every boot mouse the usb server tells it of,
every HID keyboard that is not a boot interface (class 3, subclass 0,
protocol 1), and QEMU's tablet,
and waits on four ports at once, a set (`port_set`): its own, where
the usb server's answers come and its notices of devices, and the
kernel's alarms, which time a held key's repeats; one for every
endpoint's reports, each naming its device and endpoint; and one each
for `keyboard` and `pointer`, where their clients ask to `listen`, told
apart by the port they came on. The reports have a port of their own so
that no number of them takes the room of an answer, and while it waits
for one it goes on with reports, alarms and requests. It takes an
interface at its setting 0 only, and releases one whose endpoint does
not open.

The keys held are those any of its keyboards holds: a key pressed on a
second is not told again, and is let go, and stops repeating, once none
holds it. A listener whose port is full misses a press, but is owed a
release (`ears.l0`): it is told as soon as there is room, tried again
every 50 ms, before any later key.

A boot keyboard is put in the boot protocol and SET_IDLE(0). Its
8-byte reports are compared with the last to find what was pressed and
let go (Linux's key codes, then `keymap.l0`'s characters). A keyboard
that is not a boot interface stays in the report protocol. `usb-hid`
reads its report descriptor (GET_DESCRIPTOR, report, from the
interface; `report.l0`) before claiming it. When the descriptor can be used it sets
SET_IDLE(0), opens the interrupt endpoint, and serves `keyboard`. The
descriptor's input reports name the keys. A keyboard-page usage or
modifier is the boot keyboard's code. A consumer-page usage is Linux's
`hid-input` code for the ones a remote sends: menu pick 0x041 is 353,
AC home 0x223 is 172, AC back 0x224 is 158, mute 0x0E2 is 113, volume
up 0x0E9 is 115, volume down 0x0EA is 114, play/pause 0x0CD is 164,
next 0x0B5 is 163, previous 0x0B6 is 165, and voice command 0x0CF is
582. Generic desktop system power 0x81 is 116 and system sleep 0x82 is
142. Any other usage is dropped. Presses and releases are the change
in the keys all of its reports hold, each as it last said, in the order
a boot report's are: keys let go, then modifiers, then keys pressed. A held key
repeats in the driver, 500 ms then every 33 ms. Listeners of
`keyboard` get these keys as any other key.

A descriptor it cannot use is refused, the reason said in the log, and
the interface left unclaimed. That is an empty descriptor, one past
2048 bytes, a transfer shorter than the length the configuration gave,
even when the bytes that arrived parse, an item past its end, a long
item, a collection not ended or ended with none open, a report id of 0
or past one byte, a report id mixed with a report that has none, an
input of size 0 or of count 0, a field wider than the endpoint's
packet, a report longer than that packet, or no keyboard, consumer or
system-power key it has a code for. So are a usage range with one end,
or a usage before its second, one upside down or across two pages, a
key's field of more than 32 bits or with an empty logical range, and a
descriptor whose fields come to more than 1024 keys and array slots,
so that no report costs much to read. Push and Pop keep a stack of
four global states (the usage page, the logical range, the report
size, count and id); a further push, or a pop with nothing pushed, is
refused. A reserved item of any type, or a delimiter, is refused,
since ignoring it could place a field somewhere else. Physical minimum
and maximum, the unit and its exponent, designators and string indices
do not move a field, and are skipped. An output or a feature only ends
the local usages.

A field's usages are its usage items and ranges in the order given,
each of the page at the input, or of its own if it is 32 bits. A
variable field has a control for each, the last standing for any past
them. An array slot's value counts them from the logical minimum.
Values are signed if that minimum is below 0, and one outside the
logical range is no key. A key two of a keyboard's reports hold is let
go once neither does. A relative field's key, as a volume knob's, is
pressed and let go by each report that says it. A rollover error, in
any array of keys held, leaves what was held. Buffered bytes are
passed over, as a constant field is.

A boot mouse is put in the boot protocol too, and its reports give its
buttons, movement and wheel. Beside them it takes QEMU's `usb-tablet`, a HID interface of no boot subclass
on a device of QEMU's vendor, 0627: its reports, laid out as QEMU's
report descriptor says, the buttons, x and y from 0 to 32767, and the
wheel, are sent on `pointer` as a `PointerEvent`, after a `WheelEvent`
if the wheel turned, as `virtio-input`'s tablet sends them. So the
demo's window passes the host's pointer on with no grab, the tablet
taking the host's moves and the mouse left for QMP's relative ones. A
mouse that is not a boot mouse, an air mouse, a key the keyboard page's
table has no code for, and anything behind a hub are not seen.

### Isochronous endpoints

An isochronous endpoint, a microphone's or a speaker's, moves a packet
every interval, a frame (1 ms) at full speed, never retried. `xhci`
opens one as `open` asks (`core.l0`'s `iso_queued`): Configure Endpoint
gives it its context, its CErr 0 as xHCI requires; it takes three
pages, its ring's and two for its buffer, cut into slots of the
endpoint's largest packet (1024 bytes at most), 42 of a speaker's 192
and 26 of the Yeti Nano's 294; and every slot is a TD of one Isoch TRB,
Start Isoch ASAP, interrupting when done or, IN, short. Each packet's
event takes the oldest slot (`iso_event`): an IN packet's bytes are read
from it (`iso_want`), a packet missed (Missed Service) or failed is done
with none, and the slot is queued again at once; a ring found empty
(Ring Underrun or Overrun) takes no slot. Every 10 packets, or as many
of its largest as fit a message, its opener is told them, a `uin`. On
QEMU's `usb-audio` (`tests/e2e/usbaudio`) half a second of silence is
500 packets.

`usb-audio` (`user/sbin/usb-audio`) is the class driver of USB Audio
Class 1.0 devices, one process for every one: it reads each device's
configuration as its audio function (`format/uac.l0`): its terminals and
units, linked one to the next, and each streaming interface's setting
that moves sound, its isochronous endpoint, channels, bytes and bits a
sample, and rates; and names each stream by the terminal at its far end
(`microphone`, `speaker`, `headset`...), the input terminal a stream in
comes from, the output terminal a stream out reaches. It is a driver of
the audio server ([sound.md](sound.md#usb-devices)): each stream, in or
out, is attached as a device of the server's, set going when the server
asks, heard for it or fed from it, and detached when its device is
unplugged. It claims an interface only to use it: a stream is set going
by SET_INTERFACE to its setting, SET_CUR of its endpoint's sampling
frequency (a device that takes one rate may refuse it, which is let
be), and `open`, a stream out then `feed` of a ring it shares with
`xhci`; and stopped by `close` and SET_INTERFACE to setting 0. It waits
on two ports, a set: its own, for the usb server's answers and notices,
and the one the server asks on.

**Fed OUT endpoints.** `feed DEV EP VA PAGES RATE FB` gives an
isochronous OUT pipe a ring (`core.l0`'s `Feed`): the class driver's
pages shared with `xhci`, a header of two u32s, the bytes written and
the bytes read, then the ring. From then on each slot queued is filled
first (`ActFill`) with the next packet's bytes from the ring, its share
of RATE frames a second of FB bytes (`feed_share`: 48 at 48 kHz, 44 or
45 at 44.1 kHz, 441 in 10), and its TD is that long; the shell copies
them and moves the read count (`ring_taken`), silence past what the
ring holds, so the packets never stop. `close`, the opener gone, or
the device unplugged let the ring go (`ActUnfeed`).

**On the Pi 5** (`xhci rp1`, which `pi5/etc/inittab` starts; see
[The Raspberry Pi 5](pi5.md#the-raspberry-pi-5)): the
firmware must leave RP1 set up (`pciex4_reset=0` in `config.txt`); the
DWC3s are put in host mode, their PHYs kept from suspending, as RP1's
device tree's quirks say; and a device reaches memory at the CPU's own
address (the firmware's PCIe controller maps PCI 0 to 64 GB onto RAM; the
0x10_0000_0000 of Linux's `dma-ranges` did not work for `gem` on a
board). Both controllers take their interrupts as RP1 MSI-X vectors 31
and 36 (interrupts 191 and 196). A boot keyboard and a boot mouse on
its root ports work there: each controller's line comes on the serial
line, then a `device` line for each, then `usb-hid`'s, and the keys
reach the shell and the windows and the mouse moves the pointer.

## Limits

- **USB has run on QEMU and the Pi 5** (see [USB](#usb)): boot keyboards
  and mice, a USB Audio Class microphone, the Yeti Nano, and on QEMU
  its `usb-tablet` and `usb-audio` speaker, only, on root ports only,
  no hubs. Of HID keyboards that are not boot interfaces, only the G20S
  Pro remote's dongle, 4842:0001, has run, on the Pi 5; QEMU has none.
  One is taken only if its interface says protocol 1, a keyboard's; HID
  gives the protocol a meaning on boot interfaces alone, so a keyboard
  that is not one may say 0, and is not seen.
  Isochronous IN endpoints have run on the Pi 5 and QEMU, from
  the Yeti; OUT on QEMU only, to its `usb-audio`, fed from a ring, so
  its sound was heard on the host, and not yet to a speaker on a
  board. An OUT endpoint not fed sends its largest packet of silence.
  A high-speed endpoint's extra packets a microframe are not
  used. USB Audio Class 2.0 is not read. A control
  transfer moves 2 KB at most, an endpoint's report 2 KB; and each
  controller has 64 pages for its devices, about 3 a device and 1 an
  endpoint opened.
