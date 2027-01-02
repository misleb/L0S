# Feature request: the Raspberry Pi 5's own GPIO controllers as regions

Status: landed (L0 roadmap 0153, commit 66730f8): `gio_aon`,
0x107D517C00, and `gio`, 0x107D508500, 0x40 bytes each, no interrupt; not
yet opened on a Pi 5. `pinctrl_aon` and `pinctrl` are not given: on D0
they are 0x1C and 0x20 bytes, and laid out differently
Project: L0S, a microkernel in L0, running on QEMU's virt board and on a
Raspberry Pi 5 (L0S roadmap 0094, whose card step this would take further)

The BCM2712 has two GPIO controllers of its own, apart from RP1's. They
switch what is soldered to the board: the microSD card's supply and its
signalling voltage, the activity LED, RP1's RUN line. L0 gives no region
over either. The pins of the 40-pin header are RP1's, and already in
reach through RP1's region.

This asks for two regions, and two more for the pins' functions and
pulls if they are as easy. It asks for no interrupt.

## What could not be written

**The microSD card past 25 MB/s.** L0S's `sdhci` runs the card at 3.3 V,
four lines at 50 MHz, and reads 64 KB at 22 MB/s of the 25 that bus
carries. `sdio1`'s capabilities (0x55EEC832) offer 1.8 V, and Linux runs
the slot at up to SDR104, 104 MB/s. The switch is made between the card's
CMD11 and its clock's return: the host takes the card's I/O supply from
3.3 V to 1.8, which on this board is a GPIO. The driver cannot write it.

**A card that does not answer, power cycled.** A card once switched to
1.8 V goes back to 3.3 V signalling only when its power is taken away, so
a driver that tries the faster modes needs the supply's pin as well, to
start again after a failure. Without it a failed switch is a card lost
until the board is unplugged.

**The activity LED**, and anything else on these pins later.

From `bcm2712.dtsi`, `bcm2712-ds.dtsi` and `bcm2712-rpi-5-b.dts`
(raspberrypi/linux, rpi-6.12.y):

- `gio_aon: gpio@7d517c00`, `brcm,brcmstb-gpio`, `reg = <0x7d517c00
  0x40>`, banks of 17 and 6 pins. Its pins on a Pi 5:

  | Pin | Name | What |
  | --- | --- | --- |
  | 2 | `RP1_RUN` | RP1 runs while it is high |
  | 3 | `SD_IOVDD_SEL` | the card's I/O supply: 1 is 1.8 V, 0 is 3.3 V; 5 ms to settle |
  | 4 | `SD_PWR_ON` | the card's 3.3 V supply, on while high |
  | 5 | `SD_CDET_N` | a card is in the slot while it is low |
  | 9 | `2712_STAT_LED` | the activity LED, lit while low |
  | 12 | `PMIC_INT` | the power chip's interrupt, the firmware's |
  | 36, 37 | `PMIC_SCL`, `PMIC_SDA` | the power chip's I2C, the firmware's |

- `gio: gpio@7d508500`, `brcm,brcmstb-gpio`, `reg = <0x7d508500 0x40>`,
  of which a Pi 5 uses pins 0 to 35.
- Both are in `soc@107c000000`, whose `ranges = <0x00000000 0x10
  0x00000000 0x80000000>` put them at 0x107D517C00 and 0x107D508500.
- `drivers/gpio/gpio-brcmstb.c`: a bank is 0x20 bytes, eight u32s: ODEN
  0x00, DATA 0x04, IODIR 0x08 (0 is output), EC 0x0C, EI 0x10, MASK 0x14,
  LEVEL 0x18, STAT 0x1C. There are no set and clear registers.

## The workaround actually used

The card stays at 3.3 V. It loads and saves at a quarter or less of what
the slot and a UHS-I card can do.

## Smallest change that would help

**Two regions on the Raspberry Pi 5:**

| Base | Bytes | Device |
| --- | --- | --- |
| 0x107D517C00 | 0x40 | `gio_aon`, the always-on GPIO controller, `brcm,brcmstb-gpio`: the microSD card's supplies and detect, the activity LED, RP1's RUN |
| 0x107D508500 | 0x40 | `gio`, the other, the same |

If only one is given, `gio_aon` is the one the card needs.

**And, if they come as easily, the pins' functions and pulls:**

| Base | Bytes | Device |
| --- | --- | --- |
| 0x107D510700 | 0x20 | `pinctrl_aon`, `brcm,bcm2712-aon-pinctrl` |
| 0x107D504100 | 0x30 | `pinctrl`, `brcm,bcm2712-pinctrl` |

Those two sizes are the device tree's for the first silicon. L0S's board
is D0, which Linux describes in an overlay not read here; its blocks may
be shorter, so check them before giving these. Nothing in L0S waits for
them.

The host sets nothing up. Every pin stays as the firmware leaves it until
a program writes it.

**No interrupt.** Linux deliberately gives `gio_aon` none: its comment
says it would clash with the firmware watching the power chip's through
the VPU. A program that wants a pin's level reads it.

## Which deliberate restriction this breaks

One sentence of `pi5.md`, that the card's power, signalling and detect pin
"are `gio_aon`'s, which is no region". Neither controller has DMA, so a
driver reaches no memory through them. But the spec should warn of two
things:

- **Some pins are the board's life.** Driving `RP1_RUN` low takes away
  USB, Ethernet and the header; the power chip's three are the
  firmware's.
- **A bank is one DATA word with no set or clear register**, so a write is
  a read, a change and a write, and the firmware may write the same word.
  A program should change one pin at a time, and only one program should
  own a controller. In L0S that is a driver which serves the named pins
  it knows, never the whole word.

## Alternatives considered

- **Only pins 3 and 4, by a builtin.** Smaller and safer, but a region is
  how every other device of the board is given.
- **The firmware's mailbox** has GPIO requests, but they are not known to
  reach these pins on a Pi 5; that was not tried.

## How it will be checked

On a Pi 5 (2 GB, D0 silicon), reading before anything is written: pins 3
and 4 of `gio_aon` should read 0 and 1, and pin 5 0 with a card in. Then
pin 9 blinks the LED, the first write. Only after those, and with a spare
card in the slot, does `sdhci` try 1.8 V.
