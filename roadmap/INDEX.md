# L0S roadmap

The [spec](../spec/README.md) says what L0S is. A goal here says what will
change, and changes the spec as its steps land. Goals in different tracks
move independently, so several can be active at once.

## How it works

- **A goal** is one file, `NNNN-slug.md`, numbered in the order written:
  Why, Done when, Steps (a checklist), Spec changes, Log. The template is
  at the end of this page.
- **Status**: `idea` (no steps yet), `ready` (has steps, Needs all met),
  `active` (being worked on), `blocked` (a Need is not met), `done`,
  `dropped`.
- **Progress** is ticked steps over all steps. An `idea` shows `–`.
- **Needs**: other goals by number, `L0 NNNN` (an item in L0's roadmap),
  or an open `probes/…/REQUEST-*.md`. Whatever a goal needs comes first.
- **Spec**: the pages it changes. A step that lands moves its part of
  Spec changes into those pages, in the same change, and ticks the step
  here and in the goal.
- **Picking what's next**: choose from Ready. An `idea` becomes `ready`
  once it has steps.

## Goals

| Goal | Track | Status | Progress | Needs | Spec |
|---|---|---|---|---|---|
| [0007](0007-viewports-subsurfaces.md) Source viewports and subsurfaces | Display | ready | 0/7 | 0079 (met) | display.md, desktop.md, toolkit.md, slideshow.md, testing.md |
| [0009](0009-alpha-layers.md) Alpha layers: shadows and smooth corners | Display | blocked | 0/6 | 0079 (met), 0007 (step 1: none) | display.md, desktop.md, toolkit.md, testing.md |
| [0010](0010-output-events.md) Output events for mode changes | Display | idea | – | – | display.md, desktop.md |
| [0013](0013-entry-editing.md) Entries that scroll, select, copy and paste | Toolkit | idea | – | 0012 | toolkit.md |
| [0029](0029-settings-app.md) Settings, an app for the system's configuration (its Startup panel is 0086's) | Desktop | idea | – | 0028, 0008 (met), 0020 | programs.md, desktop.md, toolkit.md, network.md, boot.md, pi5.md, testing.md |
| [0036](0036-files-copy-paste.md) Files copies, cuts and pastes | Desktop | idea | – | – | desktop.md, programs.md |
| [0037](0037-fs-serves-during-disk.md) `fs` serves other requests while a disk request is out | Storage | idea | – | – | storage.md |
| [0040](0040-paint-at-scale-2.md) Painting at scale 2 as fast as at scale 1 | Toolkit | active | 3/5 | – | toolkit.md |
| [0046](0046-agent-self-knowledge.md) The agent learns how it and L0S work | Agent | idea | – | 0045 (met) | agent.md |
| [0048](0048-tls-client.md) A TLS 1.3 client in L0 | Network | active | 5/7 | 0041 (met), 0047 (met) | network.md, programs.md, agent.md, testing.md |
| [0050](0050-hvs-crowded-lines.md) `hvs` at 4K: crowded lines and a whole-screen flash | Display | idea | – | 0038 | display.md |
| [0053](0053-agent-on-its-own.md) The agent acts on its own: a time to wake, what it did, and a budget | Agent | idea | – | 0043 | agent.md |
| [0057](0057-tz-database.md) Any time zone, by the tz database's rules | Desktop | idea | – | 0029 | desktop.md, fat32.md, programs.md |
| [0060](0060-speech-to-text.md) Whistle on the board: speech to text in L0 | Agent | active | 8/9 | – | speech.md, programs.md, testing.md |
| [0061](0061-speech-service.md) The speech service: what is said to the board, said to the agent | Agent | active | 5/6 | 0058 (met), 0059 (met), 0060 | agent.md, speech.md, desktop.md, programs.md, demo.md, testing.md |
| [0062](0062-text-to-speech.md) Piper on the board: text to speech in L0 | Agent | active | 6/7 | – | speech.md, sound.md, programs.md, testing.md |
| [0067](0067-speech-as-spoken.md) Speech heard as it is spoken | Agent | idea | – | 0061 | speech.md, agent.md |
| [0068](0068-first-stage-everywhere.md) The first stage alone, wherever a card is made | Pi 5 | idea | – | – | pi5.md, boot.md, storage.md |
| [0069](0069-audio-server.md) An audio server: drivers that only move frames, and one place that mixes | Desktop | active | 6/7 | – | sound.md, devices.md, programs.md, demo.md, pi5.md, testing.md |
| [0070](0070-screenshots.md) Screenshots as GNOME takes them: the screen, a window, Print Screen, a notice | Desktop | idea | – | – | desktop.md, display.md, programs.md, testing.md |
| [0071](0071-ssh-client.md) An SSH client: a shell, a command and a file on another machine | Network | active | 8/10 | 0048 (met), 0047 (met) | network.md, programs.md, testing.md |
| [0075](0075-hid-report-descriptors.md) Keyboards that describe their reports: remotes and media keys | Pi 5 | active | 2/3 | – | devices.md, pi5.md, programs.md, testing.md |
| [0077](0077-hdmi-sound-firmware-mode.md) HDMI sound when the firmware's mode is already the monitor's | Pi 5 | active | 3/4 | – | sound.md, display.md, pi5.md |
| [0080](0080-card-of-several-systems.md) A Pi 5 card of several systems, and the way back between them | Pi 5 | ready | 0/4 | – | pi5.md, slideshow.md, programs.md, testing.md |
| [0087](0087-ssh-server.md) An SSH server: a shell on the board from another machine | Network | active | 6/7 | 0071's libraries (met) | network.md, programs.md, pi5.md, testing.md |
| [0088](0088-shows-over-the-network.md) Shows sent to a Pi 5 over the network | Pi 5 | active | 1/5 | 0087 (its server is in) | slideshow.md, network.md, programs.md, pi5.md, testing.md |
| [0090](0090-hvs-scales-packed-pixels.md) The HVS scales packed pixels, and a 1080p show plays at 4K | Display | active | 4/5 | 0079 (met) | display.md, slideshow.md, programs.md, testing.md |
| [0091](0091-side-scroller.md) A side-scroller, a small demo game | Display | active | 8/9 | 0079 (met) | programs.md, boot.md, display.md, testing.md |
| [0092](0092-key-releases-not-lost.md) No key release is lost between the keyboard and a program | Desktop | idea | – | 0076 (met) | devices.md, desktop.md, sound.md |
| [0093](0093-large-zooms-in-turn.md) Large zooms one after another at 4K, and a refused slide that does not end the show | Display | active | 2/3 | 0078 (met), 0074 (met) | display.md, slideshow.md |
| [0094](0094-network-data-shared.md) Network data stays bytes, in shared memory, from the card to the program | Network | active | 11/13 | – | network.md, syscalls.md, programs.md, testing.md, storage.md, kernel.md |
| [0099](0099-one-show-one-file.md) One show as one file, to give and to take in | Display | idea | – | 0100 (met) | slideshow.md, programs.md, testing.md |
| [0101](0101-pi5-power-button.md) The Pi 5's power button | Pi 5 | idea | – | – | pi5.md, devices.md, slideshow.md |
| [0104](0104-sample-show-of-photographs.md) A sample show of photographs, its screen drawn | Display | idea | – | 0100 (met) | slideshow.md, testing.md |
| [0105](0105-pointer-on-the-slideshows-screen.md) A pointer on the slideshows screen | Display | idea | – | 0103 (met) | slideshow.md, display.md |

## Ready

[0060](0060-speech-to-text.md), Whistle in L0, is active: its
container, tokenizer, front end, stem, encoder and decoder are in,
checked against the reference rebuilt from `whistle.cact` (the same
tokens from a WAV file on the host), and `listen` gives the
reference's text on QEMU (`tests/listen.sh`) on four clips, one of
39 s heard in windows, and on a Pi 5 heard 5 s of the Yeti's speech in
5.5 s; a 10 s clip timed on the Pi 5 is next.
[0061](0061-speech-service.md), the speech service, is active: `speech`
hears `mic` while F12 is held, or after a tap until quiet, and says
Whistle's text to `agentd`, held while a turn runs; the Agent app shows
what it is doing, and the `speech` e2e case says a WAV file to the
agent on QEMU. A spoken question answered on a Pi 5 is next.
[0062](0062-text-to-speech.md), Piper's voices in L0, is active: the
voice reads, says text as Piper does (its samples at a correlation of
0.999999 with Piper's own), and `speak -o` gives Piper's samples on
QEMU (`tests/speak.sh`); a sentence heard and timed on a Pi 5, and made
while the one before plays, is next.
[0040](0040-paint-at-scale-2.md), painting at scale 2, is
active: fills a row copy and text, icons and images a row at a time,
timed on the host; timing it on the Pi 5 at 4K is next.
[0069](0069-audio-server.md), the audio server, is active: `audio`
owns the devices `hdmi-audio` and `usb-audio` attach, mixes every
stream into each output at its rate, converts what comes in for each
listener, reads `/etc/audio` and the chime, and on QEMU plays through
QEMU's speaker, fed by `xhci` from a ring; the Pi 5, HDMI0 and the
Yeti both ways through it, is next.
[0048](0048-tls-client.md), a TLS 1.3 client in L0, is active: its
cryptography checked against each RFC's and NIST's vectors, RFC 8448's
handshake byte for byte, and `http` and `agentd` speaking `https://` on
QEMU to a local server, and `http` to real servers from QEMU and from
a Pi 5; the agent straight to the API with a key, on both, is next.
[0071](0071-ssh-client.md), an SSH client, is active: Ed25519, the
keys, the transport (checked byte for byte against a server written in
Python) and the connection protocol are in, and `ssh` runs a command
and a shell, and `scp` copies a file both ways, on QEMU against the
host's own `sshd` (the `ssh` e2e case); a password to a real server
from QEMU, then the Pi 5, are next.
[0075](0075-hid-report-descriptors.md), keyboards that describe their
reports, is active: `usb-hid` reads a keyboard that is not a boot
interface by its report descriptor, its consumer keys as Linux's codes,
and a G20S Pro remote's keys have been seen on a Pi 5; a mouse that is
not a boot mouse, the remote's own, is next.
[0077](0077-hdmi-sound-firmware-mode.md), HDMI sound at the firmware's
own mode, is active: `hvs` turns the clocks on itself, and a Pi 5 on a
1920x1080 monitor chimed with no blink; a run with a monitor whose mode
`hvs` sets is next.
[0080](0080-card-of-several-systems.md), a card of L0S beside Raspberry
Pi OS, is ready: first a reader of the card's `autoboot.txt` and
`tryboot.txt`, so that `showoff`'s menu offers the way back only where
there is one.
[0087](0087-ssh-server.md), an SSH server, is active: `/sbin/sshd`
gives OpenSSH's `ssh` a shell or a command on QEMU (the e2e case
`sshd`), and the Pi 5's desktop and slideshow start it; next, a
slideshow card reached from a laptop.
[0088](0088-shows-over-the-network.md), shows sent to a Pi 5 over the
network, is active: `sshd` serves SFTP, and OpenSSH's `scp` and `sftp`
copy files both ways on QEMU (the `sftp` e2e case); the sender,
`tools/showpush`, is next.
[0007](0007-viewports-subsurfaces.md) (child surfaces and scrolling by
pixels) is ready, now that the Pi 5's one driver, `hvs`
([0079](0079-one-pi5-display-driver.md), done), serves `stack` to the
desktop.
[0009](0009-alpha-layers.md) (shadows and smooth corners) waits for its
first three steps, but for its own first, smooth corners on the Pi 5,
which can be done now.
[0090](0090-hvs-scales-packed-pixels.md), packed pixels scaled, is
active: `hvs` enlarges every kind of buffer and `showoff` plays a 1080p
show at 4K by it, on the host's bench alone; a Pi 5 at 3840×2160 is next.
[0091](0091-side-scroller.md), a side-scroller, is active: it plays on
QEMU and, by the display's layers, on a Pi 5; what is left is a person
playing it on the Pi 5, at 1920×1080 and enlarged at 4K, and filming it.
[0093](0093-large-zooms-in-turn.md), large zooms one after another, is
active: `hvs` keeps the line buffer's free units together and `showoff` goes on
after a slide is refused, by host tests; the show that ended on a Pi 5 at
3840×2160 has played once round there, and twice round is next.
[0094](0094-network-data-shared.md), network data kept as bytes and in
shared memory, is active: on a Pi 5 plain TCP comes at 24 MB/s, and a file
over SSH reaches `tmp` at 22 to 26 and comes back at 13, and reaches the
card at 5.6 to 7.8, which alone takes 9 to 11.8; the card's own speed is
next, and then a show sent.
Every other goal left is an `idea`, without steps. On the display,
[0050](0050-hvs-crowded-lines.md) (crowded lines and the whole-screen
flash at 4K) follows from 0038's runs.

## Dependencies

```mermaid
graph LR
  0005[0005 HVS frame interrupts] --> 0006[0006 paced display queue]
  0038[0038 hvs at 4K] --> 0050[0050 crowded lines]
  0012[0012 key modifiers] --> 0013[0013 entry editing]
  0019[0019 font service] --> 0020[0020 proportional text]
  0023[0023 file data shared] --> 0024[0024 fs fair serving]
  0028[0028 chime and wallpaper] --> 0029[0029 Settings app]
  0008[0008 cursor shapes] --> 0029
  0020 --> 0029
  0029 --> 0057[0057 tz database]
  0021[0021 many windows] --> 0032[0032 apps launched one way]
  0032 --> 0033[0033 responsive app loop]
  0033 --> 0035[0035 apps ask, not wait]
  0031[0031 many ports] --> 0033
  0021 --> 0033
  0041[0041 HTTP, JSON, SSE] --> 0042[0042 API through a proxy]
  0042 --> 0043[0043 agentd]
  0043 --> 0053[0053 agent on its own]
  0043 --> 0044[0044 agent's home]
  0043 --> 0045[0045 app builder]
  0045 --> 0046[0046 self-knowledge]
  0045 --> 0065[0065 apps from a description]
  0043 --> 0049[0049 agent chat app]
  0049 --> 0058[0058 agent's reach]
  0049 --> 0066[0066 agent images]
  0065 --> 0066
  0058 --> 0061[0061 speech service]
  0059[0059 USB microphone] --> 0061
  0060[0060 Whistle in L0] --> 0061
  0061 --> 0067[0067 speech as spoken]
  0041 --> 0048[0048 TLS client]
  0047[0047 Pi 5 random] --> 0048
  0048 --> 0071[0071 SSH client]
  0047 --> 0071
  0073[0073 display stacks] --> 0074[0074 slideshow player]
  0073 --> 0078[0078 Pi 5 stacks]
  0074 --> 0078
  0078 --> 0079[0079 one Pi 5 driver]
  0079 --> 0007[0007 viewports and subsurfaces]
  0079 --> 0009[0009 alpha layers]
  0007 --> 0009
  0079 --> 0090[0090 HVS scales packed pixels]
  0079 --> 0091[0091 side-scroller]
  0078 --> 0093[0093 large zooms in turn]
  0074 --> 0093
  0074 --> 0095[0095 show starts from the picker]
  0076[0076 USB input holds up] --> 0092[0092 key releases]
  0074 --> 0081[0081 finer zooms]
  0078 --> 0081
  0081 --> 0096[0096 one long zoom]
  0019 --> 0097[0097 player text from font]
  0095 --> 0097
  0097 --> 0098[0098 settings while a show plays]
  0097 --> 0100[0100 slideshows screen drawn]
  0100 --> 0099[0099 one show one file]
  0100 --> 0103[0103 favorites and order]
  0100 --> 0104[0104 sample show of photographs]
  0103 --> 0105[0105 pointer on the slideshows screen]
  0098 --> 0102[0102 settings menu in a show]
  0073 --> 0083[0083 H.265 decoder]
  0078 --> 0083
  0083 --> 0084[0084 slideshow clips]
  0082[0082 faster card reads] --> 0084
  0074 --> 0084
  0071[0071 ssh client] --> 0087[0087 ssh server]
  0087 --> 0088[0088 shows over the network]
```

## Done

| Goal | Track | Done |
|---|---|---|
| [0001](0001-pi5-stable.md) The Pi 5 boots reliably | Pi 5 | 2026-10-26 |
| [0002](0002-faster-with-more-cpus.md) More CPUs make L0S faster | Kernel | 2026-10-28 |
| [0003](0003-pi5-cpus.md) All four of the Pi 5's CPUs | Pi 5 | 2026-10-28 |
| [0004](0004-pi5-devices.md) USB and the SD card on the Pi 5 | Pi 5 | 2026-10-27 |
| [0005](0005-hvs-frame-interrupts.md) The HVS's end-of-frame interrupts | Display | 2026-10-29 |
| [0006](0006-paced-display-queue.md) A paced, pipelined display queue | Display | 2026-10-29 |
| [0027](0027-installer.md) Installing and updating L0S from the proxy, with a GUI | Storage | 2026-11-02 |
| [0039](0039-paced-drawing-areas.md) Drawing areas paced too, and a resize that overlaps the restack | Toolkit | 2026-11-04 |
| [0063](0063-card-boot-display.md) A card boot as whole as a network boot: 4K and HDMI audio | Pi 5 | 2026-11-02 |
| [0064](0064-rp1-interrupts.md) RP1's DMA window set up by L0S, whatever the bootloader | Pi 5 | 2026-11-02 |
| [0065](0065-apps-from-a-description.md) Apps from a description: the toolkit's vocabulary, a preview, and a recipe | Toolkit | 2026-11-03 |
| [0049](0049-agent-chat-app.md) Talking to the agent from the desktop | Agent | 2026-11-03 |
| [0066](0066-agent-images.md) The agent shows images: a build's previews as it builds | Agent | 2026-11-03 |
| [0008](0008-cursor-shapes.md) A cursor set and cursor shapes | Display | 2026-10-29 |
| [0011](0011-csd-complete.md) Client-side decorations: maximize and resize | Desktop | 2026-10-27 |
| [0012](0012-key-modifiers.md) Modifier state in `KeyEvent` | Desktop | 2026-10-28 |
| [0014](0014-wheel-across.md) Scrolling by the wheel across | Toolkit | 2026-10-29 |
| [0015](0015-proc-image-got.md) Proc images without `.bss`'s zeros | Tooling | 2026-10-26 |
| [0016](0016-pi5-eeprom-config.md) The Pi 5's boot config, read and changed from L0S | Pi 5 | 2026-10-27 |
| [0017](0017-paths-without-walking.md) Find programs and apps without walking the whole of `/` | Storage | 2026-10-29 |
| [0018](0018-pi5-tftp-large.md) `tftp` fetches a file of megabytes on the Pi 5 | Network | 2026-11-01 |
| [0019](0019-font-service.md) A font service that caches rasterized glyphs | Toolkit | 2026-10-27 |
| [0020](0020-proportional-text.md) Proportional text where GNOME's is | Toolkit | 2026-10-28 |
| [0021](0021-many-windows.md) An app with many windows, its events told by window | Desktop | 2026-10-28 |
| [0022](0022-pi5-card-complete.md) `install --boot` writes all a Pi 5's card needs | Pi 5 | 2026-10-28 |
| [0023](0023-file-data-shared.md) File data through shared memory, in runs of 64 KB | Storage | 2026-10-27 |
| [0024](0024-fs-fair-serving.md) `fs` serves its clients fairly, small requests first | Storage | 2026-10-28 |
| [0025](0025-vt-scrollback-resize-tabs.md) Terminal keeps its scrollback, resizes, and has tabs | Desktop | 2026-10-27 |
| [0026](0026-font-service-limits.md) The font service lets strikes go, and knows who holds them | Toolkit | 2026-10-29 |
| [0028](0028-boot-chime-wallpaper.md) The chime as sound starts, the wallpaper as the screen does | Desktop | 2026-10-28 |
| [0030](0030-cpu-usage.md) How the CPUs are used, and what each process serves, in `ps` and System Monitor | Kernel | 2026-10-30 |
| [0031](0031-many-ports.md) A process waits on several ports, and lets a name go | Kernel | 2026-10-28 |
| [0032](0032-app-launch.md) Apps launched one way: a running app is asked, not started again | Desktop | 2026-10-28 |
| [0033](0033-responsive-app-loop.md) An app's loop that keeps its window answering | Toolkit | 2026-10-28 |
| [0034](0034-servers-wait-not-poll.md) Servers that wait for their time and their ports, not poll | Kernel | 2026-10-29 |
| [0035](0035-apps-ask-not-wait.md) Disks and Files ask every server as a reply, not a wait | Toolkit | 2026-10-30 |
| [0038](0038-hvs-4k-wide-layers.md) `hvs` at 4K: wide windows, a pointer that keeps moving, and no stalls | Display | 2026-10-29 |
| [0041](0041-http-client-json-sse.md) An HTTP/1.1 client library, with JSON and server-sent events | Agent | 2026-10-29 |
| [0042](0042-api-through-host-proxy.md) A model's API reached through a proxy on the host | Agent | 2026-10-30 |
| [0043](0043-agent-loop.md) `agentd`, an agent's loop and its tools on L0S | Agent | 2026-10-30 |
| [0044](0044-agent-home.md) The agent's home: its personality, its history, and a backup | Agent | 2026-10-30 |
| [0045](0045-agent-app-builder.md) The agent has apps built for itself, by a Claude Code session on the host | Agent | 2026-10-31 |
| [0047](0047-pi5-random.md) Randomness on the Pi 5 | Pi 5 | 2026-11-08 |
| [0051](0051-wm-input-port.md) `wm` takes input on a port of its own | Desktop | 2026-11-05 |
| [0052](0052-ops-cut-to-node.md) A node's ops cut to the node when painted | Toolkit | 2026-11-05 |
| [0054](0054-l0-adoption.md) L0S written in the L0 of roadmap 0132 to 0144 | Tooling | 2026-10-30 |
| [0055](0055-network-time.md) The time from the network, once it comes up | Network | 2026-10-30 |
| [0056](0056-time-zones.md) Time zones: the clock in UTC, shown in US Pacific time | Desktop | 2026-10-30 |
| [0058](0058-agent-reach.md) The agent's reach: where a prompt came from, and the desktop, the files and the clock | Agent | 2026-10-31 |
| [0059](0059-usb-microphone.md) A USB microphone | Pi 5 | 2026-11-01 |
| [0072](0072-hvs-bring-up.md) `hvs`'s display lists pinned by tests, and its bring-up in a file of its own | Display | 2026-12-23 |
| [0073](0073-display-stacks.md) The display protocol says what a driver can do, and places, fades and scales | Display | 2026-12-23 |
| [0074](0074-slideshow-player.md) A slideshow player, with a sample show, on QEMU | Display | 2026-12-23 |
| [0076](0076-usb-input-holds-up.md) USB input that holds up: a lost answer, and keys on two keyboards | Pi 5 | 2026-12-29 |
| [0078](0078-hvs-stacks.md) The Pi 5 places, fades and scales: `showoff` as it is meant to look | Display | 2026-12-23 |
| [0079](0079-one-pi5-display-driver.md) One display driver for the Pi 5: the desktop and shows | Display | 2026-12-29 |
| [0081](0081-finer-zooms.md) A zoom moves by parts of a pixel | Display | 2026-12-23 |
| [0082](0082-faster-card-reads.md) The Pi 5's card read faster | Storage | 2026-12-23 |
| [0083](0083-hevc-decoder.md) H.265 clips decoded on the Pi 5, for the display to show | Display | 2026-12-24 |
| [0084](0084-slideshow-clips.md) A slideshow plays its clips | Display | 2026-12-24 |
| [0086](0086-settings-startup.md) Settings' Startup panel: what boot starts, changed safely from inside L0S | Desktop | 2026-12-28 |
| [0089](0089-larger-volumes.md) L0FS version 3: volumes of up to 256 GB, and version 2's upgraded in place | Storage | 2026-12-28 |
| [0095](0095-show-starts-from-the-picker.md) A show starts from the slideshows screen, not from black | Display | 2026-12-31 |
| [0096](0096-one-long-zoom.md) One long zoom, across several photographs | Display | 2026-12-31 |
| [0097](0097-player-text-from-font.md) The player's own text is drawn from the font service | Display | 2026-12-31 |
| [0098](0098-settings-while-a-show-plays.md) Settings changed while a show plays | Display | 2027-01-01 |
| [0100](0100-slideshows-screen-drawn.md) The slideshows screen, drawn from each show's cover and title, and scrolled | Display | 2027-01-01 |
| [0102](0102-settings-menu-in-a-show.md) A settings menu in a show, and settings that are kept | Display | 2027-01-01 |
| [0103](0103-favorites-and-order.md) Favorites, other orders, and a show played small on the slideshows screen | Display | 2027-01-01 |

## Template

```markdown
# NNNN: Title

Track: … · Status: … · Needs: … · Spec: page.md, …

## Why

The problem, linking the spec's Limit it lifts if it lifts one.

## Done when

- Checkable outcomes, including the tests that show them.

## Steps

- [ ] One change each, that leaves `make check` and `make test` passing.

## Spec changes

What the spec will say once this is done, page by page. Each moves into
spec/ with the step that makes it true.

## Log

- YYYY-MM-DD: what happened.
```
