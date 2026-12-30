# How it boots

```
make root                                 # build/root: /bin, /sbin, /Applications
tools/mkinitramfs OUT ETC ROOT [IMAGE...] # ROOT as it is, IMAGEs as /bin/NAME, ETC as /etc
l0 boot build/kernel.img < OUT            # the kernel reads the initramfs on stdin
```

`make root` stages every program in `build/root` where the initramfs
keeps it, made anew each time:
- **`/bin`**, the commands, for people and agents: `sh`, `cat`, `hello`,
  `init`, `install`, `ping`, `spin`, `nap`, `draw`, `keys`, `windows`,
  `disk`, `net`, `tftp`, `http`, `random`, those in `user/bin`;
- **`/sbin`**, the drivers and services: `boot`, `uart`, `rtc`,
  `virtio-gpu`, `virtio-input`, `virtio-blk`, `virtio-net`, `virtio-rng`,
  `fs`, `inet`, `wm`, `echo`, those in `user/sbin`;
- **`/Applications`**, the desktop's apps, each in a bundle (below), those
  in `user/apps`.

[tools/mkinitramfs](../tools/mkinitramfs) stages a directory and archives it
with `bsdtar --format newc`, in order of path:
- everything in `ROOT`, its modes kept: programs 0755, the rest 0644;
- each IMAGE becomes `/bin/NAME`, mode 0755, as `tests/e2e.sh` adds its
  hand-made programs;
- everything in `ETC` becomes `/etc/...`, mode 0644.

`bsdtar -tvf build/initramfs.cpio` lists it like any cpio archive.

## Apps

An app is kept as macOS keeps one: a bundle, a directory
`/Applications/NAME.app`, holding its program, under the program's own
name, so that `ps` still says `vt`; its icon, `icon.ppm`; and its
`manifest`, which says what they are, a line each, `#` for a comment
([user/lib/proto/app.l0](../user/lib/proto/app.l0)):

```
name Terminal                  # what the launcher and the top bar call it
exec vt                        # its program, a file in the bundle
icon icon.ppm                  # its icon, a 48×48 binary PPM in the bundle
summary A terminal in a window, with its own shell
```

| Bundle | Program | Name |
|---|---|---|
| `Terminal.app` | `vt` | Terminal |
| `Monitor.app` | `procmon` | System Monitor |
| `Widgets.app` | `widgets` | Widgets |
| `Disks.app` | `disks` | Disks |
| `Files.app` | `files` | Files |
| `Fonts.app` | `fontview` | Fonts |
| `About.app` | `about` | About |
| `Agent.app` | `chat` | Agent |
| `Installer.app` | `installer` | Installer |
| `Slideshow.app` | `slideshow` | Slideshow |
| `ToDo.app` | `todo` | To Do |
| `Settings.app` | `settings` | Settings |
| `Scroller.app` | `scroller` | Scroller; its level and pictures, `level.txt` and `art.txt`, are in the bundle too |
| `Calc.app` | `calc` | Calculator, in a release's system only, not the initramfs (the Makefile's `RELEASE_APPS`) |

A bundle's name is one word, as the shell and the inittab split at
spaces; an app's name may be several. Its source is the directory beside
its program's, `user/apps/vt/Terminal.app`, holding the manifest and
its icon, which [tools/mkicon](../tools/mkicon/mkicon.l0) draws at build
time, on the launcher's ground, into the 48×48 PPM, and again at scale
2, `icon2x.ppm`, 96×96, for a large screen. The icon is one of:

- **`icon.svg`**, the app's own GNOME icon, full color: Terminal's is
  GNOME Console's, System Monitor's, Disks' and Files' their GNOME
  apps', each under its project's license ([icons/](../icons) has them and
  where each came from). mkicon draws it with the SVG library, and also
  into `icon.face`, its images at 16, 32, 48, 64 and 96 with their alpha
  (`face.l0`'s `image.N`), which the bundle keeps for Files to paint on
  its own ground (`UiPImage`), as the PPMs, drawn on the launcher's,
  cannot be shown on another with no alpha.
- **`icon.draw`**, the icon as lines of `run draw`'s commands, drawn with
  the desktop's own drawing on a canvas over an array: Widgets' is a
  rounded square and a symbolic icon at twice its size (`round 0 0 48
  48 10 purple_3`, `icon 8 8 view-app-grid 2 white`). The bundle keeps
  it, and Files paints the icon from it.

A bundle with neither, as one copied in by hand, shows the generic app
icon in Files. Making an app is making that directory; the Makefile
finds it, and the launcher finds the bundle.

The kernel keeps the whole archive in memory, parses its entries
([common/initramfs.l0](../common/initramfs.l0)), and reads `/etc/inittab`
([kernel/inittab.l0](../kernel/inittab.l0)). One directive a line:

```
start PATH [ARG ...]   start PATH at boot, in order: the first is pid 1; with ARGs, given those
dev PATH               PATH may map devices and bind interrupts, whoever starts it
args PATH ARG ...      PATH's arguments when started without any
stdin PATH             the file every process reads as standard input
```

The boot fails with a message naming the problem if:
- there's no inittab;
- a line is not one of these;
- a `start` path isn't an executable file in the archive.

Only files with an execute bit are programs. The system runs until pid 1
exits; the kernel then exits with pid 1's status.

Device authority comes only from `dev` lines, and only to a program of
the initramfs. The demo grants it to `uart`,
`rtc`, `virtio-gpu`, `virtio-input`, `virtio-blk`, `virtio-net` and `virtio-rng`, so the shell can start `rtc`
without having it itself. `wm`, `vt`, `fs` and `inet` have none: they reach only
memory they share, and messages. In the demo's inittab, then, the drivers' and
services' paths are `/sbin/...`, as are those of its `/etc/system`, which
starts the system's services and no app: an app, such as
`/Applications/Terminal.app/vt`, is started from the launcher.

## Booting from a volume

L0S can be copied onto a volume and booted from it, the volume made `/`,
the **system volume**, as a Linux initramfs hands over to its root file
system. The kernel itself still comes from QEMU (`-kernel`): the virt
board has no firmware to load it from a disk. So the initramfs boots
only the first stage, the drivers and `fs`, which a disk needs, and
[/sbin/boot](../user/sbin/boot/boot.l0) the rest:

1. The board is booted with `root=UUID` among its boot arguments
   (`l0 boot build/kernel.img root=UUID`, `QEMU_APPEND=root=UUID`, or
   `make demo ROOT_UUID=UUID`), UUID a GPT partition's, as `partition` and
   mkfs say it. The kernel gives its boot arguments to any process that
   asks, call 285.
2. `boot`, pid 1, waits for `fs` to mount the volume of that partition,
   as `mount_list`'s UUIDs show: until `fs` registers, which it does once
   it has mounted every volume, or 10 s if it never does, as on a board
   with no disk. It checks that the volume holds `/etc/system`.
3. It makes the volume `/` with call 286, `root_switch`. From then on
   every path outside `/Volumes` is the system volume's, and it is in
   `/Volumes/LABEL` too; the kernel gives the initramfs's bytes up,
   since every process started from it already has its image in frames
   of its own. Its entries stay, a few names, to name those processes
   and say which drive devices and what arguments a path gets; but no
   entry can be started or read again, and stream 0's `stdin` file ends.
   The heap's copy goes back to the kernel's heap. The raw copy QEMU's
   loader put at 0x50000000, which the kernel read its standard input
   from, joined the frame pool as soon as the kernel had read it at
   boot (`l0 spec process`), so that one is processes' memory already.
4. `boot` starts `/etc/system`'s programs, now the volume's, with
   `spawn_path` ([user/lib/sys/paths.l0](../user/lib/sys/paths.l0)): it
   reads each program's file, marked a program, and starts it from its
   bytes with call 287, `spawn_image`. It waits for the first, the
   serial shell, and exits with its status.

**Drivers from the system volume.** A program `spawn_image` starts gets
devices only if the caller is `boot`, pid 1, and the initramfs's inittab
has a `dev` line for its path. A `dev` line may name a path the
initramfs does not hold, which the inittab otherwise accepts unchecked,
as may an `args` line; the kernel keeps them by path. So the initramfs
need hold only what mounts the system volume, and `/etc/system` starts
the other drivers, from the volume, with their devices: the Pi 5's
release does (see [The Raspberry Pi 5](pi5.md)), and
`tests/e2e/rootboot_drivers` starts `virtio-rng` so. The inittab, on the
boot partition beside the kernel, stays the one place that says what
drives devices; a shell, an app or `init` that starts a driver's file
gets no device, as `run /sbin/hvs` from a volume does not.

With no `root=`, a UUID no mounted volume has, or a volume without
`/etc/system`, `boot` says why and starts the initramfs's own
`/etc/system`, the system as it was: that is the only fallback. Once
`/` is a volume it is for good: if `fs` died, every call on `/` would be
answered -5, with no initramfs left to go back to.

`/etc/system` is a line each, `#` for a comment:

```
start PATH [ARG ...]   start PATH, in order: the first is waited for; with ARGs, given those
```

### What starts

`boot` reads `/etc/system` with `sys/startup.l0`'s `startup_read`, the
same reader the `startup` command and Settings use, so a file they
accept boot accepts. A line that is neither a comment nor `start` stops
boot, saying `/etc/system line N: not start PATH [ARG ...]`.

`sys/startup_services.l0` knows every program a system starts: the
shell, the services (`rtc`, `font`, `wm`, `audio`, `inet`, `ntp`, `sshd`,
`agentd`, `speech`...), the Pi 5's and QEMU's drivers, `showoff` and
Terminal's `vt`. It knows the arguments each takes, which one holds the
display or the screen alone, and which must start before which. From
that it says what is wrong with a system: an **error** where the system
would not come up as written (nothing starts, the first is not
`/bin/sh`, which boot waits for and stops with; arguments the program
does not take; `hvs` and `virtio-gpu`, or `wm` and `showoff`, both), a
**warning** where it may (a program it does not know; one before a
program it needs, as `wm` before `font`). Boot itself checks none of
this: it starts what the file says.

### Changing what starts

`/etc/system` is changed from inside L0S, by the `startup` command at a
shell, as over the serial line when no desktop comes up, or by
Settings' Startup panel. Both write it the same way, never in place:

1. the new text to `/etc/system.new`;
2. what `/etc/system` held to `/etc/system.previous`;
3. `/etc/system.new` renamed over `/etc/system`, in one rename.

A failure before the rename leaves `/etc/system` as it was. Going back,
`startup revert` or Settings' Revert, is the same change with
`/etc/system.previous`'s text, so the present text becomes the previous
and a second revert undoes the first. Neither writes what has an error,
and `startup` refuses a program `/` does not hold. The change is seen at
the next boot. While `/` is the initramfs, nothing can be written, and
both say so.

The **presets** are `/etc/startup/NAME`, whole `/etc/system` files a
change can start from: `desktop`, the build's own `/etc/system`, on
every system, and on a Pi 5's also `slideshow`, `pi5/show/system`,
which plays `/Volumes/SHOW/showoff` straight on `hvs` in place of the
desktop. `startup use NAME` writes one; Settings loads one into its
lines, to be looked over and applied.

### Making a system volume

To make a system volume:
- **From the host**, `make sysdisk` makes `build/system.img`, 64 MB, with
  `System` filled from `build/initramfs.cpio` by mkfs and `data` empty, and
  writes System's UUID to `build/system.uuid`; `make demo-system` makes it
  anew and boots from it.
- **In L0S**, `run install VOLUME` copies every directory and file of `/`
  but `/Volumes` and `/boot` (the Pi 5's boot files, which `install
  --boot` puts on the card's FAT32 partition) onto the volume, marking each program's copy a program,
  and says its UUID for `root=`. It copies from the initramfs, or from
  another system volume, never onto the one `/` is.

**With no disk, `/` can be a RAM file system.** `fs ram [MB]` serves
one volume, `tmp`, in its own memory (32 MB unless given, at most 255),
mounted at `/Volumes/tmp` with the UUID
`00000000-0000-7000-8000-000000000000` from a port registered as
`tmpfs`, before anything else; then, as `fs` alone does, it waits up to
5 seconds for `disk0` and mounts the disks' volumes from a port
registered as `fs`, which it registers though there be no disk, and
serves both ports as one set: one process, on a board with a disk or
none. Until the disks are mounted, `tmp`'s requests wait. `tmp` has no
partition table, so `partition`, `erase` and `attach` of the disk `tmp`
and `relabel` of its volume are refused (-5), `mkfs` and `rescan` pass it
over, and nothing in it outlives `fs`. A program can
use it as any volume, as the shell does (`cp /bin/hello /Volumes/tmp/bin`,
`run /Volumes/tmp/bin/hello`). Booted with `root=tmpfs`, `boot` has
`install tmp` copy the initramfs onto it, which takes the moments of its
128 files, and then makes it `/` as for a system volume, so that `/` can be
written, directories made, and apps installed (see [the
launcher](desktop.md#the-desktop)), with no disk on the board. The inittab starts
`fs ram` beside `boot`, as `tests/e2e/rootboot_tmpfs` does; without it,
or with the volume missing, `boot` says so and starts the initramfs's own
`/etc/system`. As for any system volume, the drivers and `fs` the inittab
starts are the initramfs's, started before the switch, and a program
started after it drives a device only as boot's child with a `dev` line.

Programs never ask where `/` is: `root_paths` lists it, `program_paths`
lists the directories a program can be in, `program_found` finds a
program among those, and `spawn_path` starts one, from the initramfs's
entry or a volume's file, as the shell, `init`, `wm`, `vt` and `boot` do.
On a system volume `program_paths` lists `/bin`, `/sbin`,
`/Applications` and each bundle in it, a level each, and nothing else,
so the shell's `run`, its unknown words and `init` take as long on a
volume full of other files as on one without; a program run by a path
elsewhere is asked of the file server (`fs_stat`). The apps
(`app_bundles`) are a listing of `/Applications`, and a file command
asks only for what it names; the shell's `ls` with no path, which lists
every file, and `install` are all that walk `/`.

## Installing from the proxy

`install VOLUME` copies the system running; `install --net` and the
Installer app install the host's latest build instead, the release the
API proxy serves ([network.md](network.md#reaching-a-models-api), `make
release`), over the network, through the same library,
[release.l0](../user/lib/sys/release.l0):

```
install --net fresh [--boot BOOT] [--boot-order sd,net] SYSTEM
install --net update [--boot BOOT] [--boot-order sd,net] [SYSTEM]
```

The release is the board's that `/etc/board` names, `pi5` or `virt`
(the Pi 5's and the demo's `/etc` say which; `virt` if there is none).
The proxy and the board's token are `/etc/agent`'s, as for the agent;
where `api` is `https://HOST`, the API itself, they are its `proxy
HOST:PORT` line's and `/etc/agent/proxy-token`'s, and with no `proxy`
line install refuses before connecting, since only the proxy serves
the release. An update keeps `/etc/agent`'s config, token and
proxy-token. A
release has five parts, a directory each on the host, and a manifest of
every file's part, size, SHA-256, mode and path:

| Part | What | Where it goes |
|---|---|---|
| `system` | the programs, the apps and that board's `/etc` | the system volume, SYSTEM |
| `boot` | the Pi 5's `l0.img`, `config.txt`, `cmdline.txt`, device trees and `input.bin` | the boot volume, BOOT |
| `speech` | Whistle's model, `whistle.cact` | `/Volumes/data/speech` |
| `agent` | the agent's home's `CLAUDE.md` and `CONSTITUTION.md` | `/Volumes/data/agent` |
| `eeprom` | a release `pieeprom.bin` | SYSTEM's `/etc/pieeprom.bin`, only with `--boot-order` |

Everything is checked before anything is written: each volume mounted,
`/Volumes/data` there (it holds `agent`, `speech` and `user`; a volume
labelled `data`, made in Disks), the system, boot and data volumes all
different, a fresh install's SYSTEM not `/`, a Pi 5's fresh install
given a boot volume, and the release holding a `pieeprom.bin` if the
boot order is asked. The volumes are made beforehand, in Disks: the
installer lays nothing out. Then, as install says each:

- **A fresh install** says it formats SYSTEM and BOOT, everything on
  them erased, and does; fetches every file of the plan; makes BOOT's
  `cmdline.txt` say `root=` and SYSTEM's UUID, `--l0-args` first, as
  `install --boot --root` does; and makes data's `agent`, `speech` and
  `user` directories and the agent's home whole (`home_setup`).
- **An update**, of `/` if no SYSTEM is named, its boot volume the
  mounted one whose `cmdline.txt` says SYSTEM's `root=`, formats
  nothing and fetches the system and boot files again, but keeps
  `cmdline.txt` and SYSTEM's `/etc/agent/config` and `token`, the
  board's way to the proxy.
- **In both**, an agent's file on data is never written over: each one
  there is kept, and said (`kept: /Volumes/data/agent/CLAUDE.md`); to
  have the release's, move or remove it first. The model is fetched only
  if data's differs, by size or SHA-256 (`the same already: ...`).
- **Each file** comes over one kept HTTP connection, `GET
  /release/BOARD/PART/PATH` with the board's token, and is written as it
  comes, a piece at a time, never whole in memory, hashed as it goes; at
  its end its size and SHA-256 must be the manifest's, or it is removed
  and install stops, saying which. A program's copy is marked one. The
  proxy saying nothing for 30 s stops it too.
- **`--boot-order sd,net`**, on a Pi 5, writes `pieeprom.upd` and
  `pieeprom.sig` onto BOOT, as `eeprom update` does
  ([pi5.md](pi5.md#the-bootloaders-configuration)): the release's
  `pieeprom.bin` with its configuration made to say `BOOT_ORDER=0xf21`,
  the card and then the network, every other line kept. The
  configuration is the bootloader's own if its firmware answers, which
  takes a program flagged `dev`; started from the shell or the
  Installer it is not, and the image's own `bootconf.txt` is used,
  which install says. The update's time is the clock's, which must be
  set (NTP), as nothing can say the last update's then.

The Installer (`run installer &`, in the launcher) chooses the mode,
the system volume, and on a Pi 5 the boot volume and the boot order,
fresh install's default when `/` is the initramfs, update's when it is
a volume; says whether `/Volumes/data` is there, and why it cannot run
or what it will erase; and on Install runs `install --net ...
--progress` as its child, its terminal a port the window waits on with
its own, showing the progress line and everything install says, and
Done or that it stopped when it exits. Install or Update is at the end
of its heading's row, with Back beside it once install has ended, and
the list of what install says is open, empty, from the start.

## Limits

- **Installing from the proxy** takes volumes made beforehand: it does
  not partition a disk or size a boot partition. An update writes the
  release's files over the system's, but removes none the release no
  longer has, and checks no free space first: a volume that fills stops
  it partway, the file it was writing removed. The data volume is
  `/Volumes/data` by its label, nothing else. A boot order set by the
  Installer or the shell starts from the image's configuration, not the
  board's, as neither may use the mailbox. The release is one per board,
  the host's latest build, with no version kept on the volume.
- **The initramfs is read-only.** Nothing in it can be written, renamed
  or removed. Booted from it alone, the apps are fixed at boot, and `/`
  cannot be written: a system volume, or `root=tmpfs` on a board with
  `fs ram` and no disk, makes it writable (a RAM file system is small,
  32 MB unless `fs ram` is given more, up to 255, and is gone with the
  board). Once `/` is a
  volume, the launcher shows the bundles in `/Applications` as of the
  last time it opened; an app copied to another volume is not one. The
  current directory is a path, kept as text, so it stays what it is when
  a volume is made `/`, and it is the program's own: `cd` in the shell
  is the shell's and every program it then runs. Only `open`, `rename`,
  `remove` and `chdir` take paths in the kernel; the file server's
  `list`, `mkdir`, `stat` and `chmod` are asked by programs, which make a
  relative path absolute themselves (`path_abs`). No call lists a directory: the initramfs's are `entry_paths`,
  which lists everything, and a volume's its server's `list`, a message
  of entries at a time; `root_paths` lists `/` either way, a system
  volume a directory at a time, every directory of it, which takes the
  longer the more the volume holds: the shell's `ls` with no path and
  `install` do, and nothing that looks for a program or an app.
- **Booting from a volume needs the initramfs still.** The kernel comes
  from QEMU, and what mounts the system volume, the disk's driver and
  `fs`, from the initramfs. A volume's driver drives its device only if
  `boot` starts it and the initramfs's inittab names its path, so a
  driver the inittab does not foresee needs a new initramfs; and a
  `dev` or `args` line for a path the initramfs does not hold is not
  checked at boot, so a typo in one is found only when the driver is
  refused its device. A driver of the second stage that dies is not
  started again, as no driver is. The
  system volume is chosen once, at boot, by `root=`, and is `/` for good:
  nothing switches back, and if its server goes, `/` answers -5. The
  kernel heap's copy of the archive is freed into the kernel's heap,
  which no process's pages come from; the loader's raw copy is frames
  from the moment it has been read. A volume's
  programs are read whole into their starter's memory before they start,
  and copied again into the new process.
