# Tests

| Command | What it runs |
|---|---|
| `make check` | `l0 check` of the kernel, every program with its libraries, and the host tools; then `l0sdoc --check`: every file read by `make doc` starts with `; FILE.l0 -- summary`, and every form has a `;` block, its own or its group's, except those [tools/l0sdoc/undocumented.txt](../tools/l0sdoc/undocumented.txt) lists from before the check. A listed form documented since fails it too, until `make doc-prune` takes its line off, so the list only shrinks; then `l0 fmt --check` of every `.l0` file git knows, that each has the closers its indentation says (`make fmt` writes them so). Last, every warning its checks gave, those that passed too, and how many: `l0 check` warns where an update copies a whole map, array or record, which never fails a check |
| `make test` | `l0 test` on this host: every pure module, the user library, and each program's logic. It first has `bsdtar` make `build/sample.cpio`, so the parser is tested on a real archive. `python3` runs the MCP server's tests of what it parses and encodes (`tools/l0s-mcp/test_board.py`), those of the knowledge graph's L0 parser and of `graph-usage` (`tools/graphify-l0/test_l0_graph.py`, `test_graph_usage.py`), and those of what made the HEVC libraries' test data (`tools/hevc-testdata/test_facts.py`, `test_oracle.py`). The API proxy's tests (`tools/api-proxy/test_proxy.py`) run with the Python of its venv, `build/proxy/venv`, which has aiohttp, so the first `make test` after a clean needs the network once, for pip, and none after: against its stand-in for the API on this host's loopback (`standin.py`), with no key, they check the refusals (no token, a wrong one, another path, a `GET`), the key added and the token and the board's other headers not passed on, an event stream's first event reaching the client before the stand-in sends its last, an upstream 429 and 500 passed through with their bodies, the usage lines of a stream and of a JSON answer and a day's totals, the stand-in's checks of a request (`checked`: tool results answering their uses in order, the cache breakpoints, the rules in the system prompt, the Nth request's, a result's text, one that failed) and its answers that use tools (`tool_events`), the agent's backup (`cpio.py`'s round trip of a home and its refusals of a path outside it or no archive; `PUT /backup` unpacked and kept, replacing the last, a copy edited on the host answered by `GET`, and the 401, 404 and 400), the app builder (`builder.py`, with `fake_claude.py` in place of `claude`: a build's progress, done and image, a scene it previews streamed once as a `preview` of the same pixels recompressed smaller, and none for one there before the build or of a name it cannot take, its session resumed by a second prompt, its command line and an environment with none of the API's variables, a session with an API key refused, no program built, the 401, 400s and 404, and one build at a time, 409, with comments while it says nothing; its worktree, of a repository of the test's own, made on `app/NAME` and what the session changed in it committed there, nothing committed when nothing changed; and `l0s-app-build` on a copy of Widgets, linking a tree's libraries, `L0S_TREE`, in place of L0S's, leaving its `preview.l0` out, and `l0s-app-preview` painting that copy's scenes as PNGs, saying it has no strikes to draw their text with, and confined, a preview's write beside its folder refused; and `l0s-app-new`'s app previewed and built as written, never over a file there, a name or title it cannot take refused), the releases (`release.py`: a
manifest's lines, a program's mode and a file's hash, a file streamed
with its length, the 401s, the 404s of a board with none, a part not
one, a directory and a missing file, and a path out of the release,
`..` encoded, refused), and refusing to listen on `0.0.0.0` or to start without `ANTHROPIC_API_KEY`. Last, it says how many tests passed and failed, of how many files |
| `make preview APP=NAME` | Not a test: an app's scenes, its `preview.l0`, painted on this host as the board paints its window ([toolkit.md](toolkit.md#previewing-on-the-host)), into `build/preview/NAME/SCENE.png`, in seconds. `make test` covers the parts: `png_test.l0` pins PNGs byte for byte against Python's `zlib`, and `preview_test.l0` paints with the build's strikes and icons, which it makes first; `make check` checks each app's `preview.l0` with its sources |
| `make test-virt` | `l0 test --target virt`, twice, on a board of one CPU and then of `VIRT_CPUS` (4), after `make test-virt-heap`, which runs `test_heap_runs_low` alone on a kernel heap of 96 MB, too small to record the pool, which is refused pages rather than stopping: the kernel booted on the board, once per test, from initramfses built in L0 (`kernel/asm.l0`) holding hand-assembled threads, each an ELF of its code and a bss up to `0xC0400000`. Covers exit, demand paging, faults, bad buffers, files, devices, DMA, shared memory, terminals, IPC, receiving on a set of ports (the oldest message across them first, a waiter woken by a send to any of them, `proc_info`'s state and count, and every refusal: a port not the caller's, none or more than 32, a part of a u32, a bad buffer, no set, too little room), names let go (free again at once, found no more, refused for another's, one not registered, a bad name, and freed by their owner's exit), how the CPUs are used (`cpu_usage`'s records, the system's and a process's, a spinner's time growing, on CPU 0 alone and on a CPU from 1 to 3 when there are several, and refusals) and the names listed (`name_list`'s whole records, from an index, and refusals), spawn and wait, preemption, deadlock, freed memory and spaces, heap pages released, device regions unmapped and their pages given again by unregion, code shared between processes of the same bytes and freed with the last, shared pages given up and taken back, mounts with their UUIDs and the file calls a volume's server answers, its request, its answer, and its going, file windows (the server's notice from pid 0 naming the client and its pages, made once a client, given back by `shm_unmap`, an open refused when the server has no device pages left, a write's bytes found in the window and a read's taken from it, and a window given up early that writes go back to messages for), the boot arguments, a volume made `/` and the initramfs given up, programs started from images, ELF images (`asm.l0`'s `elf_image`) mapped by their segments' flags, a bss past 4 MB, and images refused for another CPU or bad headers, and the fuzz tests |
| `make e2e` | real L0 processes under the real kernel (`tests/e2e.sh`), then the screen (`tests/gpu-screen.sh`), a 4K screen drawn at scale 2 (`tests/hidpi.sh`), the keyboard (`tests/keyboard.sh`), a USB keyboard typing, a key held there repeating, and a USB mouse clicking the launcher open, then on a second board QEMU's USB tablet doing the same, through `pcie`, `xhci` and one `usb-hid` (`tests/usb.sh`), the windows, their terminals and shells (`tests/vt.sh`), the toolkit's gallery, its changes painted in the buffer not shown and paced by frames (`tests/widgets.sh`), a full-screen window opened, closed, ended and killed, the desktop back each time (`tests/fullscreen.sh`), the game Scroller started, played by the keyboard and left (`tests/scroller.sh`), Slideshow playing the sample show over the desktop, left by Esc and F11 and killed (`tests/slideshow.sh`), windows resized by dragging their edges (`tests/resize.sh`), the process monitor (`tests/procmon.sh`), Fonts, proportional and monospaced text read from the screen (`tests/fontview.sh`), Disks (`tests/disks.sh`), the Installer installing from the proxy (`tests/installer.sh`), a partition and a volume made with Disks (`tests/disks-create.sh`), Files, in a window that draws its own header bars and is dragged by them, a long line of a file scrolled across, making, renaming and deleting files and relabelling a volume, and a second window of its own that goes its own way (`tests/files.sh`), apps launched while they run, Files opening a window more and Disks coming forward from behind Terminal, `open files /Volumes`, and Terminal launched again opening a second window of its one `vt`, with no open left unanswered (`tests/launch.sh`), a window answering the pointer at once, Fonts' Back lit under it with a face's page open and Files' menu button as Files lists a folder of 400 files on a volume, each within 250 ms of the move, screendumps and all (`tests/responsive.sh`), and partitions made and volumes made on them, by UUID (`tests/partitions.sh`), a volume of 64 GB made, written and read again after a reboot (`tests/big-volume.sh`), FAT32 checked by the host's own tools both ways, what L0S makes and writes and a volume the host made on an MBR (`tests/fat.sh`), and the launcher, opened and closed, starting Terminal, which the top bar then names (`tests/launcher.sh`), the status menu, opened, closed, its power open, opening Settings, restarting and shutting the board down (`tests/status-menu.sh`), Settings making a second speaker the default, still so after a reboot (`tests/settings-sound.sh`), its volume slider setting the USB speaker's volume and a screenshot's area chosen and saved, and `snip` from the shell, both PNGs the screen's pixels as the host reads them off a FAT32 volume (`tests/screenshot.sh`), and an app installed on a system volume showing in it (`tests/launcher-install.sh`), and To Do, a task typed, added, done and cleared (`tests/todo.sh`), and Agent showing a build's preview as the stand-in builds an app (`tests/agent.sh`), the slideshow player in place of the desktop, playing its sample show (`tests/showoff.sh`), and the SD card's driver in each of its modes (`tests/sdhci.sh`). The cases, then the screen tests (`tests/screens.sh`), boot `E2E_JOBS` at once, half this machine's CPUs unless set: about 4 minutes on 8, where one at a time took 15 |

`make check` and `make test` run each check and each test file as a
target of its own, `build/check/FILE.ok` or `build/test/FILE.ok`, made once
it passes, with its output kept in `FILE.log`. So they run again only what
changed since it last passed: its files, the toolchain, or for a test the
fonts, the apps' bundles and the sample archive. They run `JOBS` at once,
one for each CPU unless `JOBS=N` says otherwise. Nothing of what passes is
shown but `make check`'s warnings; a failure shows its whole output, and
the rest still run. To run
everything again, `rm -rf build/check build/test`.

Whistle's parts ([speech.md](speech.md)) are tested against
`cactus-needle`, the reference, which no test runs: its outputs are
fixtures. `user/lib/speech/testdata` holds a chirp, 16 kHz and 16 bits,
the reference's features of it, and a sample of its mel matrix, which
`probes/whistle/fixture.py` made; `mel_test.l0` takes the features to
within 0.001, the filters to within a millionth. `cact_test.l0` reads a
container its tests build. On the host, `probes/whistle` checks more
against the model itself: `oracle.py` runs the reference on a recording
(its features, its transcript, its tokens), `cactdump` dequantizes rows
of `whistle.cact` and decodes tokens as `cactref.py`, a decoder written
from the format alone, does, `melcheck` sets the front end beside
the reference's features of a recording, and `stemcheck` and
`enccheck` the stem and the encoder beside the reference's rows, and
`deccheck` the decoder's rows and greedy tokens, from the reference
encoder's rows or, with `own`, from the recording through L0's own
encoder; all of these from what `rebuild.py` writes from the
reference's model loaded with `whistle.cact`'s own tensors (the stem's
rows, the encoder's after each block, its greedy tokens, and the
decoder's rows over them), and, for a recording over 30 s,
`windows.py`, which cuts it where L0S does and has `rebuild.py` hear
each window. `transcribe_test.l0` pins where the windows are cut on
samples made to have a quiet stretch, or none. `nn_test.l0`, `whistle_test.l0`,
`encoder_test.l0` and `decoder_test.l0` test the parts without the
model, the engrams' hash pinned to the reference's, and
`transcribe_test.l0` what a WAV file gives. On the board,
`WHISTLE=PATH tests/listen.sh` boots `listen` alone with the model and
oracle.py's recordings in its initramfs, and checks each line of text
is the reference's; `make e2e` does not run it, as the model is not in
the project. Without `WHISTLE` it takes `build/fetch/whistle.cact`,
which `make release` fetches, and with neither it says it skipped.

A Piper voice ([speech.md](speech.md#speaking)) is checked the same way,
against Piper itself on the host (`probes/piper`, whose README says how
it is fetched and run): `oracle.py` runs the voice by onnxruntime with
its noise at 0 and writes each stage, the encoder's rows, the prior's
means and deviations, the log durations, the frames, the stretched
prior, the flow's output and the samples, and its phonemes and IDs, for
four sentences into `build/piper-oracle`. `onnxdump.l0` lists every
initializer as `onnx.l0` reads it, the same lines `dump.py` prints with
the onnx package; `wordscheck.l0` counts how many of `words.py`'s 2000
words (`testdata/espeak-words.txt`, espeak-ng's en-us) `phonemes.l0`
says alike, and names the misses; `textcheck.l0` sets its sentences and
IDs beside Piper's; `stagecheck.l0` runs the voice and gives each
stage's least row cosine and largest difference from the oracle's, the
durations frame for frame, the samples' correlation and each stage's
time. `onnx_test.l0` reads models built field by field, every refusal
among them; `voice_test.l0` configs; `phonemes_test.l0` a dictionary of
a few lines, the IPA's rules each pinned to espeak-ng's, the numbers,
the sentences and the IDs; `vits_test.l0` each convolution against its
sum written out; `piper_test.l0` the spline's inverse against its
forward form on 300 seeded cases, the layouts and the names;
`speak_test.l0` the arguments and the samples. On the board,
`tests/speak.sh` makes a FAT32 volume of the voice and CMUdict (the
voice is past an initramfs's limit), types `run speak -0 -o` at the
serial shell for each oracle sentence asked, by default the two whose
phonemes L0S gives as Piper does, unmounts the volume, reads each WAV
back with mtools
and checks it is the oracle's by correlation, 0.999 or more
(`probes/piper/wavcorr.py`); `make e2e` does not run it, as the voice is
not in the project. `PIPER_VOICE` and `CMUDICT` name them, else
`build/fetch`'s, which `make piper-fetch` fetches, and with neither it
says it skipped.

The PNG reader is tested against Python's `zlib`, whose streams are
fixtures written into the tests as hex: `inflate_test.l0` decodes a
stored, a fixed-Huffman, a dynamic-Huffman and a raw stream, and streams
written by hand to fail each way (a bad header, block, code or distance,
an Adler-32 that does not match, an end too soon), and reads back
`png.l0`'s stored blocks; `png_read_test.l0` reads PNGs of each color
type, each row's filter one of the five, a palette's and a gray key's
`tRNS`, `png.l0`'s own, and the refusals (16-bit, interlaced, no
palette, not a PNG, cut short), and fits images to boxes.
`base64_test.l0` reads RFC 4648's vectors, a range in place, and
refuses a short, a foreign and an early-padded text.

`user/lib/media/hevc_cabac_test.l0` checks the HEVC decoder's CABAC
state. Each initType's values are pinned by their sum and their sum
weighted by position. Those are the numbers that HM's and ffmpeg's
copies of H.265's tables give in the decoder's order, so a value
mistyped or two swapped fails. Every byte, for every context, initType
and QP from 0 to 51, and for every initValue from 0 to 255, is read back
as the state it stands for and compared with the one H.265 9.3.2.2
gives, worked out by division in the test. Some bytes and words are
pinned, with how they follow. `hevc_setup_test.l0` pins a 1080p clip's
words, a refusal for each rule, and the order of the rules. Each number
with a range is taken at both ends and refused one past them.
`hevc_sched_test.l0` pins what the scheduler tells the driver for each
of its rules, as text. For each phase it has the interrupt's wake before
the alarm's and after it, an end one tick in time, and a time run out to
the tick. A property test then runs 400 random runs of frames queued,
phase ends good, bad, late and missing, output buffers free or not, and
closes. Its frames include I pictures that are not IDRs, with later
frames referring past them, as at x265's scene cuts. After every step,
the credits are the free sets, each phase holds at most one set, at most
three frames wait, the alarm is for the first phase to run out, and the
decoder is given up if one has and only then. The test works the times
out from what was started, not from the scheduler. Once the hardware is
let finish, every frame queued has ended once, frames are decoded and
start phase 2 in order, none is decoded before a frame it refers to or
in a clip closed, and a clip closed is drained once.

`hevc_hold_test.l0` writes a clip's events as a line of words, and pins
what the driver is asked and who holds each buffer after them. There is
a line for each way a buffer is held or let go: a frame skipped, a
screen superseded, a release taken back, a slot given away, the clip
taken off the screen, closed in each phase and with a frame on the
screen, and a phase timed out. One clip that uses every slot goes on
with one buffer more than the pictures it keeps, and stops with as many.
A property test runs 400 random runs against another version, which
keeps every frame ever queued and works the holds out from that history.
After each step the two agree which buffers are free and which frames a
new screen may show, none of them once the clip is closed, unless the
last accepted screen named it and the HVS may still read it. A frame is
decoded only in an open clip, and phase 2 never waits while a buffer is
free, or while no screen is to blame. In the end every buffer is free,
or none is, if the decoder was given up. The same property runs with a
second and a third clip on one pool.

`hevc_record_test.l0` builds records byte by byte, as ShowOff's
`writeRecord` lays them out; none comes from a real clip. It pins the
number readers at all four bytes and below zero, a record's header and
the register words its settings make, and one refusal for each rule of
the header and of a frame. Each value with a range is read at both ends
and refused past them, the Cb and Cr QP offsets also once the clip's are
added. A reference is refused by its whole distance, past 16 bits. A
clip that keeps 5 pictures has slots 0 to 4, and one that keeps 3, 0 to
2. It shows the pictures held through a slot reused, a second IDR and a
scene cut, and the frames the scheduler is given, references as frame
numbers.

`hevc_fixtures_test.l0` reads the records of two clips in
`user/lib/media/testdata`, of a pattern a program draws. Each has its
stream (`.hevc`), its record (`.record`) and its facts (`.facts`), as
text, which come from ffmpeg's trace of the stream's headers and from
the stream's own bytes. The records were written by ShowOff, by a parser
of its own, and `tools/hevc-testdata/make.py`, which makes every file
there again with x265 and ffmpeg, wrote the same bytes from the facts.
Another x265 may code the pictures otherwise, so the files there are the
reference and no test makes them. The test writes what `hevc_record.l0`
reads as the facts are written, with the CRC-32 of the bytes each
frame's slice data is said to be, and the two must be the same text.
`hevc-pattern` is 12 frames, 136 by 96 coded and 130 by 90 shown. It has
P frames with up to four references, a scene cut whose I picture is not
an IDR, and a second IDR. `hevc-extended` is the same pictures with
emulation-prevention bytes in every slice header, before the slice data.
Records made wrong show what the reader refuses by itself, and what only
the stream shows: a slice data offset that is wrong but inside the
access unit, and references in another order.

`hevc_list_test.l0` pins a P frame's command list, an I frame's slice
messages and the list's bytes, with how each number follows. It then
compares every entry of 35 lists with an oracle's: the 24 frames of the
two clips, nine cases made by hand (`hevc-variants.facts`) for values no
clip has, and two with slices past 64 KiB (`hevc-large.facts`), whose
bytes in memory are compared too. The oracle is
`tools/hevc-testdata/oracle.py`, whose output is `testdata`'s `.list`
files, and whose own tests, in `make test`, make each again and compare
it. Another author wrote it, from the hardware's description and H.265,
without seeing this code. The two agree on every entry but one kind:
whether the first write of `BFCONTROL` has the start within 64 bytes,
which the description does not say. The test leaves those bits out of
that write only. They are 0 when the slice data starts on 64 bytes.

`hevc_job_test.l0` pins a clip's sizes and every kind of register write
that starts a phase, against values worked out in Python from a map of
the registers. It checks over the sizes a decoder takes that no work
buffer is smaller than the smallest that every clip has been decoded with
on a board. `hevc_hw_test.l0` pins what clears the decoder's interrupt,
what the firmware is asked and what is made of its answers, and the
IOMMU's setup. `hevc-check_test.l0` reads the pattern clip with its
`.crcs`, one line a picture: the CRC-32 of its luma and of its chroma as
`ffmpeg` decodes them, all of the coded picture, which
`tools/hevc-testdata/make.py` writes. It takes the CRCs of a picture laid
out in columns and compares them with zlib's of the same samples in rows,
and pins how much of a work buffer is said to be used. The decoder itself
is a board's to try, with `hevc-check` ([The HEVC
decoder](pi5.md#the-hevc-decoder)), and clips on the screen with
`playclip`, whose test pins which frame is due at each refresh, which
picture is shown for it, when a clip starts and is over, and its line.

`display_clip_test.l0` pins what each of a clip's requests is read as and
refused for, at the bounds, and its notice's bytes, which
`display_test.l0` reads. `hevc_clip_test.l0` writes the events of the
clips a driver keeps as a line of words, and pins the reply to each and
what the driver is to do: every refusal, which changes nothing; a full
port's notice sent again; a clip closed, given up, or its client gone,
with frames in each phase; and two clips, and two clients, at once. A
player that knows only replies and notices plays three clips with ports
full and frames failing; a clip of 2,000 frames and 200 clips keep the
lists bounded; and 300 random runs are checked at every step against a
model that keeps every frame: no buffer given while in use, no ID called
free that is not, and nothing left at the end.

`user/sbin/fs/turns_test.l0` pins the order `fs` serves what waits on
its port in: notices before every request, and an exited pid's
requests dropped; a `stat` behind another pid's run of 64 KB writes
served within one of them, two writers taking turns, a pid with 200
requests waiting served 128 before another's, a volume's request after
15 of another pid's writes, each request's cost, and the bound: a
ninth request of a pid refused, and never a `close` or a notice.

`report_test.l0`, beside `usb-hid`, reads report descriptors and the keys
their reports press and let go. The G20S Pro's interface 2 is three
reports, a keyboard of 9 bytes, one consumer usage and system power, and
each button read there on Raspberry Pi OS is the Linux code `hid-input`
gives, an unknown consumer usage dropped. A boot keyboard's descriptor
agrees with the boot protocol's press and release. The other ways HID
has of saying keys are each read: 32-bit usages, usages and ranges
mixed, a last usage repeated, arrays of listed usages, signed and
shifted logical ranges, values that mean nothing, a bit a key, and a key
in two reports. Each reason to refuse a descriptor has a case. And
`usb-hid_test.l0` hands such a keyboard's reports to the driver beside a
boot keyboard's and mouse's, and unplugs it with keys held. It also
gives the driver 200 reports while it waits for an answer, and keys held
on two keyboards let go on one and then the other; `ears_test.l0` lets
go of more keys than a listener's port holds. `core_test.l0`, `xhci`'s,
has a device that answers nothing: its transfer given up, one asked for
meanwhile sent after, and the next port brought up.

Each case of `tests/e2e/` is a directory:
- `etc/`, with its `inittab` and any other files;
- `expected`, its standard output; or `pattern`, for output that
  differs every boot, an extended regular expression its one line must
  match whole; or `contains`, lines each of which must be somewhere in
  it, for output of which part is the board's or the start order's, such
  as the port a driver waits on (`usb`, `dmesg`);
- `filter`, a `sed -E` script standard output goes through before it is
  compared, for columns that differ every boot: the cases that show `ps`
  make its CPU and %CPU a `~` each, `cpu_usage` names the ranges it
  checks, and `virtio-gpu` the frames its window may have been told;
- `status`, if not 0;
- `stderr`, a line standard error must hold;
- `typed`, keys to type at the serial line;
- `font`, if the console font is to be added to `etc`, for `vt`;
- `filler`, `DIRS FILES`: that many directories of that many small
  files each added to `etc`, as `/etc/filler/dD/fF`, for a volume filled
  from the case's initramfs to hold many files besides its programs;
- `disk`, if the board is to have a virtio-blk, a fresh disk from
  `tools/mkdisk` for each run;
- `layout`, that disk's, if not mkdisk's own: SECTORS, then each volume
  as mkfs takes it, `LABEL:START:COUNT[:ARCHIVE[:UUID]]`, `@` the case's
  own initramfs, to fill a volume with;
- `readonly`, if that disk is to be read-only, for a case that types
  nothing;
- `norng`, if the board is to have no virtio-rng, for a case that types
  nothing;
- `bootargs`, the kernel's boot arguments, such as `root=UUID`;
- `gpu`, the virtio-gpu's options, such as `xres=3840,yres=2160`;
- `net`, if the board is to have a virtio-net: the network it is on, as
  QEMU's `-netdev` names one without its id, such as `user` or
  `user,tftp=DIR`;
- `serve`, a command line run on the host for the length of the boot, a
  server the board reaches at 10.0.2.2, killed after, the board booted
  once it holds its port, TCP or UDP, or after 10 s; and `peer`, one run
  from its start that must exit 0, a client of a port the board listens
  to. `@PORT@` in either, in `net`, in `typed` and in any file of the
  case's `etc` (which is then copied into `build/e2e/CASE.etc` and made
  the port there) is a free port of the host's loopback, chosen for the
  boot; `@USER@` in `typed` is the user running the tests, the one
  user a server `serve` runs as, such as `ssh`'s `sshd`, lets in;
- `usb`, if the board's keyboard and pointer are to be a `usb-kbd` and a
  `usb-mouse` on a `qemu-xhci`, not virtio's; and with it `usbaudio`,
  if QEMU's `usb-audio`, a speaker, is to be on it too (`QEMU_USB=audio`
  in `tools/qemu-boot.sh`), and with that `usbaudio2`, if a second is
  (`QEMU_USB="audio audio"`), the `qemu-xhci` then of 8 USB 2 ports;
- `chime`, if the case's `etc` is to hold the Pi 5's chime,
  `build/chime.wav`, as `/etc/chime.wav`, for the audio server to play;
- `sd`, if the board is to have an SD card in a `sdhci-pci`, a blank
  image of 64 MB made for the boot;
- `whistle`, if the case's `etc` is to hold Whistle's model as
  `/etc/whistle.cact`: `WHISTLE`, or else `build/fetch/whistle.cact`,
  which `make release` fetches; with neither, the case says it skipped,
  as the model is not in the project.

One case is speech's: `speech` (with `whistle`, `disk`, `net` and
`serve`), `speech`, `agentd` and the host's stand-in model, `run speech
hear /etc/clip.wav` saying the Yeti Nano's 4 s to the agent; the
stand-in checks its first request holds `[from speech, sent by
/sbin/speech]` and "Testing, testing, testing, testing.", and the
conversation `agentd` kept, shown by `cat`, holds them and its answer
(`contains`). It takes about a minute, 40 s of it reading the model.
`endpoint_test.l0` pins when a phrase begins and ends on pieces of
samples made of a loudness, and `speech_test.l0` what the key does,
held, tapped and pressed again.

Four cases are USB's: `pcie`, the bus's server waiting once it has set
the bus up; `usb`, `run lsusb` listing the keyboard and the mouse
`xhci` brought up on MSI 80, which its stderr names, and `ps` showing
`xhci` waiting for a message, not polling; and `usbaudio` (with
`usbaudio` and `chime`), the audio server and `usb-audio` attaching
QEMU's speaker to it, on which the server plays the chime, said in the
log (`stderr`), `run sound` listing it, `1 out usb-46f4:0002-speaker 2
48000 default "QEMU USB Audio"`, the name it gives itself, `run play /etc/chirp.wav` playing a 16 kHz chirp
(`user/lib/speech/testdata`'s) through the server, brought up to 48
kHz and fed to the speaker's isochronous OUT endpoint from a ring, and
`rec` of a file saying there is no input; and `usbaudio_two` (with
`usbaudio2` too), two speakers, the server starting the chime on the
first while `usb-audio` asks to attach the second, which `usb-audio`
answers while it waits, so the second is attached (`stderr`) and `run
sound` lists both, and the second as the default once `run sound default
2` makes it so, where `9`, no device, is refused: a driver waiting only for its answer left both
waiting for ever, as a Yeti Nano, a speaker and a microphone of one
device, did on a Pi 5. The cases drop the sound; the
same boot by hand with `QEMU_AUDIO_WAV=build/out.wav`
(`tools/qemu-boot.sh`) writes what the speaker played, where the
chime's chord decaying and then the chirp at full scale were read
back. No case has a microphone, since QEMU's `usb-audio` is none: a
real one, the Yeti Nano, has been passed through by hand
(`QEMU_USB=046d:0acf make demo`), `rec` of it written to the SD card's
FAT32 volume and played back on the host; and plugged into a Pi 5,
`rec FILE 5 16000` of it played there by `play` and heard by `listen`,
both before the audio server. `sdhci` (with `sd`) brings a
blank SD card up as `disk0` on its INTx line, 37, which its stderr
names, lists the disks, writes a sector and reads it back, is refused
past the card's end, and reads its last sector.

`tests/e2e.sh` builds each case's initramfs from every program and its
`etc`, boots it, and compares; given case names, as `tests/e2e.sh cwd`,
only those. Fifty-eight cases type a session through
[tools/slowtype](../tools/slowtype), which pauses after each line and each
Ctrl-C as a person would:
- `shell` includes a backspace, Ctrl-U and an arrow key, and `run sh -c
  "ls /etc"`, a line run by a shell of its own;
- `jobs` covers Ctrl-C at a foreground job, at a `wait`, and at the prompt,
  and `kill` of the shell's own job and of a driver, which is refused;
- `kill` ends `spin`, which the inittab started, not the shell, and is
  refused `uart`, a driver;
- `cpu_usage`, on four CPUs (`cpus`), runs three `spin`s and `echo`,
  pings it 100 times, and after 4 s `ps` shows each spin at 90% or more
  of a CPU from 1 to 3, and `echo` last on any, as the kernel hands a
  process that passes messages to another CPU when a second one has CPU
  0; `uptime` a load average above 0 and CPUs 1 to 3 each
  90% busy or more;
- `names`, on one CPU, with the display, input, font and compositor
  started: `ps` and `names` agree that `wm` serves `compositor` and
  `uart` `console`; `echo`, run from the shell, serves `echo`, and once
  it is killed `names` no longer lists it;
- `reboot` restarts the board: the kernel says so on its standard
  error, and QEMU, run with `-no-reboot` (`QEMU_NO_REBOOT=1`, which
  every typed case has), ends with status 0, nothing typed after it
  answered;
- `args` runs programs with arguments and without, by name and by path, in
  the foreground and the background, and `cat`s a file;
- `draw` sends the compositor, over the display driver, a line, `size`,
  an unknown command, a bad color, and nothing. `draw`'s complaints, on
  its standard error, are on the shell's terminal, the serial line; and
  `draw_4k` the same on a 4K screen, whose `size` is the desktop's at
  scale 2, 1920×1080;
- `virtio-gpu` starts the display driver, the input drivers, `wm`, and
  one `vt`, and checks with `run windows` that its window opened where
  the first one goes, in front, and was told 2 to 4 frames, its two
  buffers shown by turns: `vt` draws the shell's banner, title and prompt
  as they come, and together what comes while it waits for a frame, so
  how many it takes differs from boot to boot;
- `tty` checks that a program's standard input, output and error are its
  shell's terminal: `cat`'s complaint about a missing file, and `hello`'s
  question, answered;
- `virtio-input` and `virtio-input_tablet` start the input driver for
  the keyboard and for the tablet, and check with `ps` that it is
  serving: it found its device, set up its queue, and bound its
  interrupt;
- `virtio-blk`, on a disk of its own, has `disk` show the disk's size
  and its first sector as `tools/mkdisk` made it, the GPT's protective
  MBR, write a sector and read it back, read the last sector a partition
  may use, and be refused one past the disk's end;
- `fs`, on a disk of its own, starts the file server and has the shell
  show `df` and `ls /Volumes`; `write` a file and `cat` it back, `append`
  to it and read it with `run cat`, a program, so through the kernel;
  `cp` it into the other volume, `mv` it within a volume and across
  volumes, `ls` everything, `rm` it; be refused a `write` to the
  initramfs; `cp` a file of the initramfs to a volume; and `format` a
  volume, `ls` showing it empty;
- `unmount`, on a disk of its own, writes a file on scratch, then
  `unmount`s scratch: `df` and `ls /Volumes` show data alone, the file is
  in no volume, and scratch cannot be unmounted again, nor what is not a
  volume;
- `relabel`, on a disk of its own, writes a file on scratch, then
  `relabel`s it `notes`: `ls /Volumes` and `df` show data and notes, the
  file is read from notes and not from scratch, and a label served
  already, or none, is refused;
- `upgrade`, on a disk whose System and data are both L0FS version 2,
  booted from System: data, with a file and a directory on it, is
  `upgrade`d, both read back and one more written; a second upgrade, and
  one of no volume, are refused; and System is upgraded while it is `/`,
  a program run and a file read from it after, and one written;
- `dirs` makes directories on a volume, nested, writes, lists, moves and
  removes in them, is refused a directory where one is, in one that is
  not, the removal of one with something in it, and one in the
  initramfs; and runs `hello` copied onto a volume, its copy marked a
  program, and is told a text file copied there is not one;
- `tmpfs`, with no disk and `fs ram`, writes, reads and lists in
  `/Volumes/tmp`, makes a directory there, copies `hello` onto it and runs
  it from there, and formats it;
- `bigdir`, with `fs ram`, makes 80 directories of long names in one,
  whose listing is more than a message holds, and `ls` shows them all,
  in order, `fs` answering `list` a page at a time;
- `rootboot_tmpfs`, with `fs ram` and `root=tmpfs`, has `boot` copy the
  initramfs onto the RAM file system and make it `/`: writes there,
  makes a directory, `cd`s to it, is refused a format of the system
  volume, and runs `hello` from the copy;
- `cwd` has the shell `cd` and `pwd` in the initramfs and on a volume,
  with `.`, `..` and `//` in the path, is told there is no such
  directory, or that a file is one, and `ls`, `write`, `cat`, `mv` and a
  program it runs, `run cat`, start in the directory it is in;
- `install`, on a disk of 16 MB whose layout gives System a known UUID,
  has `install` copy the initramfs onto it, lists and reads the copy,
  runs `hello` from it, and is refused a volume not mounted and no volume;
- `install_boot`, on a disk whose BOOT is FAT32, made by `tools/mkfs`,
  has `install --boot` make it a Pi 5's boot partition from stand-in boot
  files: from `/etc/nodtb`, their copies and `input.bin`, and the note
  that it lacks a device tree; then from `/etc/boot`, a device tree
  among them, with no note, and with `--root data`, an L0FS volume of a
  fixed UUID, its `cmdline.txt` saying `root=` it; then it is refused no boot
  files, no volume, and the boot volume as its own root;
- `install_net`, with `e2e_serve.py`'s proxy serving the case's own
  `release` for virt (a few system files, one a program, the agent's
  seed and a stand-in model) and a disk of System and data, has
  `install --net fresh System` format System and fetch it all, saying
  its plan, data's `agent`, `speech` and `user` and the home's parts
  made, and the root to boot; is refused data as the system volume and
  no volume; then, the agent's rules written anew at the shell, has
  `install --net update System` fetch the system's two other files
  again but keep the rules, the constitution, the board's token and
  config, and pass over the model, the same already;
- `fat` unmounts scratch, an L0FS volume of 33 MB, and has `mkfs ...
  fat32` make it FAT32, BOOT: a file written and read back by its name
  in capitals, a directory made, a program of a long name copied into
  it, a file moved into it and read, one removed, a program refused, as
  FAT has none, BOOT relabelled bootfs, and `df`;
- `fat_mbr`, on a disk with an MBR and bootfs on it, FAT32 of type 0C
  filled from the initramfs, as Raspberry Pi's Imager makes a card:
  served, its files read, `config.txt` written and read back, and a
  `partition` refused; then `erase disk0` gives it a new, empty GPT,
  and bootfs is unmounted;
- `rootboot` boots with `root=` System's UUID, System filled from the
  case's own initramfs: `boot` makes it `/`, and the shell, started from
  it, lists `/` and `/Volumes`, writes in `/etc` and reads that back, from
  `/` and from `/Volumes/System`, makes a directory in `/`, reads
  `/etc/system`, is refused a `format` of `/`, and runs `hello` from it;
- `rootboot_full` boots from a System that holds 24,000 other files
  besides its programs (`filler`, 600 directories of 40), on which a walk
  of the whole volume takes about 2 s: the shell starts `nap 10000` in
  the background, then runs, cats, lists, copies a program out of the
  program directories and runs it from there, and is told of programs
  and commands there are not, twenty commands in all, every one of them
  answered before `nap`'s 10 s are up, as a walk for each would not be;
- `rootboot_drivers` boots as `rootboot` does, with an `/etc/system` that
  starts `virtio-rng` from System, which the inittab's `dev` line lets
  drive its device: it says it serves `random`, and `random`, run at the
  shell, prints its bytes, which the case's filter makes a `~`;
- `rootboot_missing` boots with `root=` a UUID no partition has: `boot`
  says so and starts the initramfs's system, which still refuses a
  `write`;
- `apps` lists `/Applications` and a bundle, shows Terminal's manifest,
  is told there is no app `Nope`, by name or by path, and runs
  `Terminal` by its name, which the shell finds through its manifest;
- `net`, on QEMU's user network with its TFTP server serving
  [tests/e2e/net/tftp](../tests/e2e/net/tftp), starts `virtio-net` and
  `inet`, and has `net` show the interface, ping the gateway, which ARP
  finds first, and show what ARP found; `tftp` fetch a file of one block
  and one of four full blocks, which the server ends with an empty
  one, and be told of a file the server does not have; and `net` ping `inet`'s own address;
- `tftp_big`, on the same network with a RAM volume, has `tftp` fetch a
  file of 70400 bytes, 138 blocks, to the volume, written 64 KB and then
  the rest, which `df` then shows, and, told the server has no such
  file, leave none behind;
- `dhcp`, on a QEMU user network of 192.168.7.0/24 whose server offers
  192.168.7.50, starts `inet dhcp`, and has `net` show that address, the
  netmask and the router, which only the server's ACK can have given it,
  and the name server, 192.168.7.3, ping the router, and show what ARP
  found;
- `dns`, with [a small name server](../tests/e2e/dns/server.py) on the
  host's loopback, has `net dns` show the interface's name server, and
  `net resolve` ask the host's for a name with an address, an alias of
  it, answered with a CNAME and then the address, a name with no
  address, and one it does not know; and take an address as it is;
- `ntp`, with [a stand-in SNTP server](../tests/e2e/ntp/server.py) on
  the host's loopback that always answers 2030-01-01 12:00 UTC, starts
  `ntp 10.0.2.2:PORT` beside `rtc clock` and `inet`, and holds that
  `ntp` said it had that time, in UTC, which it says only once `rtc clock` has
  taken it with `set`;
- `http`, with [a small server](../tests/e2e/http/server.py) of
  HTTP/1.1 on the host's loopback, has `http` fetch a page, the same
  with its head, one of 300 lines, more than a window holds, and one
  that is not there, said to be after the page, and be refused by a
  port nothing listens to; fetch a page sent in chunks; post JSON to
  `/echo` with `-j`, reading the answer as JSON and writing it back
  compact; and read `/events` with `-e`, three events 200 ms apart with
  a comment between, each a line as it comes, the server holding the
  stream open 2 s after the last; and `net tcp` show no connection is
  left;
- `https`, with [a small TLS 1.3 server](../tests/e2e/https/server.py)
  on the host's loopback, its certificate a P-256 key for 10.0.2.2
  signed by the case's own RSA test CA, the board's one root
  (`etc/ssl/roots.pem`), has `http` fetch a page over TLS, the same
  with its head, 300 lines over several records, and one that is not
  there; post JSON to `/echo`; and be refused by a port nothing
  listens to, with `virtio-rng` for the keys and `rtc clock` for the
  date;
- `ssh`, with the host's own OpenSSH `sshd`, in `/usr/bin`,
  `/usr/sbin` or on the `PATH`, run as the user on the
  host's loopback ([sshd_config](../tests/e2e/ssh/sshd_config)), its
  host key the case's, in the board's `etc/ssh/known_hosts` for the
  port, and the board's `etc/ssh/id_ed25519` the one key it lets in,
  each login running the case's [remote](../tests/e2e/ssh/remote)
  script, not the user's shell, which runs OpenSSH's `sftp-server` for
  SFTP: has `ssh` run a command, and one that
  writes to standard error and exits 3; `scp` copy a file up from the
  initramfs, which `ssh` then shows, and one down to the disk's volume,
  which `cat` shows, say what the host says of a file that is not
  there, copy 1.2 MB of random bytes down and up again into a
  directory, which the host's `cmp` finds the same, refuse a
  directory, and copy a small file each way by `-O`; `ssh` be refused by a port nothing listens to; and, last,
  run a shell on a pty, a line typed to it and `exit`, then Ctrl-D,
  which ends `ssh`'s input and the board's shell. `@USER@` in its typed
  lines is the user. A password, keyboard-interactive and a new host's
  key are not reached: an `sshd` not run as root lets in only by key;
- `agent_fetch`, as `agent`, with the stand-in and the proxy, has the
  script use `fetch_url` twice: a GET over plain HTTP of a page the
  proxy does not serve, its 404 and JSON body the tool's answer, and an
  `https://` URL on the proxy's port, whose handshake fails as the
  proxy answers in plain HTTP, said as the tool's failure; `@PORT@` in
  its `script.json` and `checks.json` is the port (`e2e_serve.py`), and
  its `filter` makes the port `PORT` in what the agent writes;
- `ask`, with [e2e_serve.py](../tools/api-proxy/e2e_serve.py) running
  the API proxy on the host's loopback in front of its stand-in for the
  Messages API, which answers from the case's `script.json`, has `ask`
  find the proxy at `10.0.2.2:@PORT@` in its `etc/agent/config`, with
  the case's own token in `etc/agent/token`, which only that proxy
  takes; it writes a stream of four text pieces, 200 ms apart, as they
  come, and says the API's message for a 529 overloaded error. No key
  and no network beyond the host's loopback are needed, and `make e2e`
  makes the proxy's venv first;
- `agent`, the same stand-in and proxy, a disk whose `data` volume
  holds `agentd`'s home, and an inittab starting `agentd` after `fs`
  and `inet`, with the case's `etc/agent/config`, token and the default
  `CLAUDE.md`: `run agent` says one line, to which the script answers
  in three rounds of two tools each, written in full as `tool_use`
  blocks whose input comes in two pieces (`make_dir notes`,
  `write_file notes/today.txt`; `list_dir notes`, `run hello`; `sh "cat
  notes/today.txt"`, `read_file /etc/motd`), then a text; then
  `/exit`. The shell then kills `agentd` and starts it again, and a
  second `run agent` asks once more, the fifth request holding the
  first turn's words and answer (`messages_contain_at`): the
  conversation read back from the home. The first request holds the
  console's source line, `[from console, sent by /bin/agent]`. Then the shell's `cat` of the
  note and `ls` of the home, `CLAUDE.md` made. The stand-in checks each request as the case's
  `checks.json` says (`standin.py`'s `checked`): each assistant turn's
  `tool_use` ids answered, in order, by the `tool_result`s of the turn
  after it, and the last by those it sent last; `cache_control` on the
  system prompt, the last tool and the last message's last block, four
  at most; the home's `CLAUDE.md` in the system prompt; and each tool's
  result holding what it should (`exit 0` and the note for `sh`,
  `hello: no input` for `run hello`, on `agentd`'s terminal, which has
  none). A request that fails a check is answered 400 with why, which
  `run agent` shows as `agent: stand-in: WHY`, so the output differs;
- `agent_home`, as `agent` is, with L0S's `CONSTITUTION.md` in the
  case's `etc/agent` (the agent's home, [agent.md](agent.md#the-home)):
  in a first `run agent` the script writes `CLAUDE.md` anew, a memory
  and its index, and tries `CONSTITUTION.md`, which is refused; a
  second `run agent` goes on in the same conversation, its request
  holding the first's words (`messages_contain_at`), and its system
  prompt, made anew, the new rules and index. The checks add a result
  that must fail holding a text (`results_failed`), several texts the
  system prompt must hold, and the Nth request's
  (`system_contains_at`). Then, outside the conversation: `run agent
  history`, `undo` of the rules' change,
  `history` of `CLAUDE.md`, `undo` of the memory's file and of that
  undo, `run agent backup` to the proxy, which keeps it in
  `build/e2e/agent_home.backup` (emptied at each boot), the memory's
  file changed with the shell's `write`, `run agent restore`, the file
  as it was, its history, and `ls` of the home and its `.history`;
- `agent_desk`, as `agent` is, with the display driver, the input
  drivers, the font service and `wm` too, and `rtc clock`: `run agent`
  says one line, to which the script answers in three rounds, `time`
  and `volumes`; `open_app Files`, `windows` and `draw_desktop` of an
  SVG circle; `place_window`, `raise_window` and `close_window` of
  Files's window, 0, and `clear_desktop`; then a text. Each tool's
  result is checked (`results_contain`), `open_app`'s naming the window
  that came, and the first request holds the console's source line.
  Then `run draw size` asks `wm`, still serving, its size;
- `agent_build`, as `agent` is, the proxy building apps too, by
  `fake_claude.py`, whose program is a copy of `hello` (the case's
  `builder` names it), which first paints the case's `preview.png` as
  its scene `main`: `run agent` says one line, to which the script
  answers with `build_app`, the preview at the console as `[image:
  /Volumes/data/agent/previews/hello/main.png]` and the file there
  after, its progress as the stand-in session's lines, then `list_dir apps`, the program there whole, and
  `run apps/hello`, which runs it, marked a program, and `show_image`
  twice, the preview shown again and the program refused as no PNG;
  then a text, and the shell lists the home's apps and previews. A real session's build is tried by
  hand, as 0045 says;
- `net_echo`, with a forward from a port of the host's loopback to port
  7000 of the board, has `net echo` listen to it, take the connection
  [a client on the host](../tests/e2e/net_echo/peer.py) makes, which sends
  300000 bytes, over four times a connection's 64 KB ring, and closes its
  end, and send them back, which that client checks; and `net tcp` show
  no connection is left. `inet`'s line on standard error must say
  `virtio-net` shares its frames;
- `net_echo_messages` is `net_echo` with `net echo -m`, a client that
  knows no sending pages and gives `inet` its data in `write` requests.
- `sshd`, with a forward from a port of the host's loopback to port 22
  of the board, starts `sshd` with no `inet`, which the shell starts 8 s
  later, past `inet_open`'s 5 s, and has [the host's OpenSSH
  `ssh`](../tests/e2e/sshd/peer.sh) log in to `sshd` once it listens, by
  the ssh case's user key, against the host key
  staged in the case's `/etc/ssh`: a command's output, `exit 3`'s
  status, a shell on a pty to which a line is typed, another key
  refused, and `reboot`, from a session, ends the boot.
- `sftp`, with the same forward, key and host key, and a disk of an L0FS
  volume and a FAT32 one, has [the host's OpenSSH `scp` and
  `sftp`](../tests/e2e/sftp/peer.sh) copy files to each volume and back,
  the same bytes: one longer than a channel's window, a shorter over a
  longer, an empty one, a folder; make and remove a directory, rename a
  file over another, and list what is left; keep a program's mode on
  L0FS; read the initramfs, and be refused a write to it and a file that
  is not there; have the board's own `scp`, run in a session, copy
  300 KB to the board's own address and back; and log in 17 times more,
  over the 16 connections served at once. It takes about 50 s.

`files` reads the initramfs through `cat`. `virtio-gpu_nodev`,
`virtio-blk_nodev` and `virtio-net_nodev` start a driver with no `dev`
line, which is refused the device, `virtio-blk_nodisk` the disk's driver
on a board with no disk, `fs_nodisk` the file server there,
`virtio-net_nocard` the network's driver on a board with no card, and
`inet_nocard` the stack with no driver, `virtio-rng_nodev` the
entropy device's driver on a board with none, `hvs_nohvs` the Pi 5's
display driver on a board with no HVS,
`hevc-check_nodev` its HEVC decoder's check on a board with none, and `gem_norp1` its network
driver on a board with no RP1, none of which is a failure.
`playclip_noclips` asks `virtio-gpu` for a clip, which it does not play:
`playclip` says so and fails.
`eeprom_nombox` asks for the Pi 5's bootloader configuration on a board
with no mailbox, and `eeprom_show` reads a file that is no bootloader
image, both of which fail, saying why. `virtio-blk_ro` has `disk` write to a read-only disk, which the
driver refuses itself, having learnt it from the device, and
`virtio-rng` has `random` ask the driver for 1024 bytes, 2048 hex digits
of a line, which its `pattern` checks. `fonts` has `fonts` ask the font
service for its faces and the twelve strikes the build made, which it keeps,
in 80 of its first arena's 128 pages, held by none, and has built none
of; then for Source Sans 3 at 24 twice from one process, which it builds
once and lets go once that process has exited; then for Source Sans 3 at
100 and Source Code Pro at 16 at once, the second answered first, while
the first is made; a face it has not; and its stats again, the strike at
100 let go too. `garbage`
and `noinit` check that a boot without a valid archive or inittab is
refused with a message. Every boot has a virtio-gpu, which no window
shows, a virtio keyboard, a virtio tablet, and a virtio-rng unless the
case has a `norng` file; only a case with a `disk`
file has a virtio-blk, and only one with a `net` file a virtio-net.

[tests/gpu-screen.sh](../tests/gpu-screen.sh) boots the initramfs of
[tests/screen/etc](../tests/screen/etc/inittab), the demo's without its
windows, which would cover the wallpaper, with QEMU's monitor on a socket
and the serial line on a FIFO. It checks pixels of a `screendump` at each
step, composed by the host:
- first, booted from a copy of that initramfs with no `wm`, the
  display driver's own first frame: the wallpaper, where the top bar
  will be and on the L of "L0S";
- then, booted as it is, the compositor's desktop buffer: the
  wallpaper, the sky just under the bar and the same pixel of the L,
  where centering `build/wallpaper.qoi` on a 1280×800 screen puts them,
  at full brightness;
- after typing `run draw line 0 32 1279 799 red`, both of the line's ends;
- after typing `run draw circle 640 400 300 cyan`, its left and right
  edges.

[tests/hidpi.sh](../tests/hidpi.sh) boots the same on a 4K virtio-gpu,
3840×2160, and by screendump checks:
- the screen is the mode's size, and the top bar is 64 rows, twice its 32,
  over the wallpaper drawn at 3840×2160;
- `run draw size` says 1920x1080, the desktop's;
- `run draw line 0 32 1919 1079 red` ends in dots of 2×2;
- after `run widgets &`, the gallery's bold title is smooth: a row through
  it has more colors than its ground and its text;
- after `run Terminal &`, its window's text, the window titled `/`, its
  shell's folder, which `vt` draws itself, is smooth the same way;
- booted again with `scale=1`, the same screen has a bar of 32 rows, and
  the 1920×1080 wallpaper centered on its corner's color.

It keeps the screen at scale 2 in `build/hidpi-2x.ppm`, to look at.

[tests/sdhci.sh](../tests/sdhci.sh) drives the SD card's driver in each of
its modes, and refused 1.8 V, on QEMU's `sdhci-pci` with cards that
[tests/sdhci/qemu.py](../tests/sdhci/qemu.py) makes: one line and four,
High Speed and not, by ADMA2's 32-bit and 64-bit descriptors and by
words, on controllers that lack one or the other. In each, eight runs of
sectors and five files read back the same, QEMU's trace shows every mode
checked by reads before it is kept, a card served `ro` ends as it began,
and one sector written, by ADMA2's 32-bit and 64-bit descriptors and by
words, is the only one, read back before it is answered if it went by
ADMA2. Beside it
[read-bench](../tests/sdhci/read-bench.l0), a program of the test's own,
times reads and sums what it read, and refuses a card not served `ro`.
[write-bench](../tests/sdhci/write-bench.l0) writes: files of 1 byte to
9.8 MB on a FAT32 volume, one replaced, one added to and one removed, and
runs of 1 to 512 sectors outside it, each read back and then put back as
it was. Started again on the same card it reads what the first start
left, whose sums `check_written.py` works out by itself, for a card in
another machine too.
[tests/sdhci/pi5-cards.sh](../tests/sdhci/pi5-cards.sh) makes three
read-only builds with it for a Pi 5, by words, by DMA, and by DMA on four
lines, and `compare.py` sets their logs side by side. QEMU shows that the
commands and the data are right, not that a card's lines are.

[tests/showoff.sh](../tests/showoff.sh) boots the slideshow player with no
compositor ([tests/showoff/etc](../tests/showoff/etc/inittab), `make
showoff-initramfs`) on a 1920×1080 virtio-gpu, with a copy of the sample
show's disk ([slideshow.md](slideshow.md#the-sample-show)). It checks the
colors of slide 1, NV12, by screendump; that Right on the virtio keyboard
goes on to slide 2, and `pause` at the serial line holds slide 3, packed
and centered; that the key 1 and the word `captions` change that setting, the keys 2 and 3 and the word `longer` the slide time, and the other settings' words theirs, that the key 0 says there is no menu on that display, that `reset` puts everything back, and that what was set last is on the disk; that the three damaged files are refused, each for what is
wrong with it; and that after five slides it says `PLAYER result: PASS`
and the board stops with status 0. `make showoff` is the same in QEMU's
window, going round until Q, and no test.

[tests/slideshow.sh](../tests/slideshow.sh) plays the same show from the
desktop, on the disks initramfs at 1920×1080: a click on Slideshow in the
launcher shows slide 1 over the whole screen, and `run windows` lists the
show in front; Right goes on to slide 2; Esc ends it, a pass with every
buffer given back, and every pixel under the top bar is as it was. Three
times more F11 closes it, the same each time, and `ps` lists nothing it
left. A player killed gives the desktop back, and Slideshow's window says
it failed; and with the volume unmounted its window comes with no player
started. The menu cannot be drawn on this display, so none of it is seen.
Its text and `Loading`'s are tested on the host (`letters_test.l0`), from a
strike made as `font` makes it: how large each is at 1080 and 2160 rows,
and where the display doubles the show; that a title's ink is smoothed and
inside its line, and no refusal is cut short; and the player's own letters
before the strike comes, when `font` is not there and when it refuses.

Nor does it show the slideshows screen, so what the player draws of it is
tested on the host. `showface_test.l0` has a show's title and cover from
each place they may be. `shelf_test.l0` has where everything goes for 0, 1,
12, 13 and 1,000 shows. `strip_test.l0` paints rows on an array: covers of
every shape, each bad one, and titles of any length in any width.
`shelves_test.l0` plays the player's part against a display and a file
server pretended, the box moving at random and faster than rows are
painted: every row must be painted once it rests, none in a buffer the
display has or shown before it is painted, and nothing may wait for what
never comes. It pins how far the rows go from frame to frame, for one move,
several and a key held down. There the shows are also sorted again, all or
some of them, at any moment: no row may be missing meanwhile, and each must
have its own shows in the end. `past_test.l0` has the history's file, whole
and damaged, and each order both ways. `bar_test.l0` has the bar's keys and
its painting, `over_test.l0` what lies over what, `marks_test.l0` the heart
and the eye as drawn, and `peek_test.l0` a preview step by step, its files
missing too. `browse_test.l0` presses the keys on a screen of ten shows, and
writes and reads the history.

virtio-gpu plays no clips, so the player's are tested on the host.
`films_test.l0` plays whole shows of the player's own state, clock and
scenes against the clips a driver keeps, the real `hevc_clip.l0`, with a
decoder, a 60 Hz screen and a card pretended. It pins what the screen
showed, how many frames of each clip and for how long: clips one after
another, shorter and longer than their slides, paused, moved from and back
to, after a fade, faded and pushed from, and under a caption; and shows whose files are wrong, whose driver
refuses, fails frames, stops for good or answers late, and whose card is
too slow. Every byte queued is compared with the stream's. Forty shows of
any kind, with keys at any time, must leave nothing with the driver, show
no frame before one already shown and none that moves as it is faded from,
and go on. `clipplay_test.l0` pins
which frame is due and which picture is shown for it.

The Pi 5's display driver, `hvs`, which no emulator
runs, is driven whole on the host by its `bench_test.l0`: a **bench**
stands in for the hardware, saying whether the channel takes each list and
when, so requests, ends of frame, alarms and clients' exits go in, and the
lists' words, the notices, the line memory and the pages kept come out. The
cases are cuts, a frame in columns shown whole, cut by the screen's edge
and in a stack, and what it is refused, two buffers over the same pages, a list not taken, the
firmware's lists written over and not seen taken, and a client gone; a
fade, a push, a caption, a pan and a zoom as stacks, a zoom cut by the
screen's edge and two fading, by whole pixels and by 64ths, a 1080p show's
packed screen, caption and fullest fade made larger at 4K, and the numbered ones' tickets, told at the end of the right frame; and 500 runs of 20 to 59
random steps, cuts and stacks, check that no two lists the channel may
read share line memory, by a rule written apart from the planner's, but
for the one case [display.md's Limits](display.md#limits) names. The
desktop's requests go through it too: the pointer over layers, a stack and
a clip, 600 moves at random over the fullest stack that leaves it room,
none refused; corners, but not the pixels cut, and `capture`'s refusals,
but not a copy, as the bench has no pages; and the wallpaper, from its
first frame until its pages are given up.

`lists_test.l0` pins a handful of everyday screens' whole lists, word for
word, on both of the HVS's layouts. `fitted_test.l0` pins what is left out
of a screen that does not fit, and a hash of the plans of 1,800 screens at
random of 1 to 40 layers, at 1920×1080 and 3840×2160, most with a pointer,
each planned beside the one before it, 367 of them with pieces left out.

Its clips are driven the same way by `clips_test.l0`, with a second bench
(`clip_decoder.l0`'s `ClipBench`) in the place of the decoder, of the
kernel's pages and of the clients' ports. The test ends each phase, and
reads back the phases started with their register writes, the notices sent,
the pages given back and who holds each picture. It has a frame from its
request to its release; a picture's list of planes, the same as that of a
photograph in columns with the same pixels; a window inside the coded
picture; every refusal, with the pages given back and nothing else changed;
two clips on one screen; a client gone; a port full and one gone; a phase
that never ends; and a pool kept, replaced, refused while a picture is
held, and given up when the kernel has no room or the IOMMU does not take
it. In 60 runs of 150 random steps, no list that may be read ever names a
picture that is not held for the HVS, or that the decoder may write.

[tests/keyboard.sh](../tests/keyboard.sh) boots the same way, types
`run keys` at the serial line, then presses `h`, `i`, Shift-1, Space,
Shift-A and Enter on the virtio keyboard with the monitor's `sendkey`, as
typing in the window would. It checks that the serial line shows `hi! A`,
then, for Ctrl-K, Alt-X and Shift-Alt-X, `^KM-xM-X`, the modifiers the
key events carried, and that after Esc the shell runs the next command
typed. `tests/usb.sh` types the same on the USB keyboard.

[tests/vt.sh](../tests/vt.sh) boots the demo's own initramfs (`make
vt-initramfs`), every shell running, but with two Terminals whatever the
demo's `/etc/system` starts after its first ([tests/vt/etc/system](../tests/vt/etc/system)), on its USB keyboard and mouse (`QEMU_INPUT=usb`), with QMP on a socket as well, to work the mouse, which it moves into the screen's top left corner before each move to a pixel. Which `vt`
opens first, and so where each window is, varies, so it learns where they
are from `run windows` at the serial shell, which tells them apart by
their `vt`s' pids, as both are titled `/`, their shells' folder. Each
window draws its own header bar, so `run windows` gives all of it, the
terminal under its header bar. Then:
- the header bars: the front window's active, `303030`, the other's in
  the backdrop, `242424`; the front window's top left pixel, cut by its
  shape, showing what is under it; the terminal's ground under its
  header bar; and the window's outline, `3a3a3a`, along its left edge,
  over the terminal;
- once the front window's prompt's cursor is drawn, `echo hi`, typed with
  `sendkey`: the screendump shows the `h` of the answer on its row 8,
  under the motd, the banner and the prompt;
- `run nap 30000 &`: `ps` at the serial shell shows `nap`, its parent
  that window's shell, whose parent is the window's `vt`, one of the two
  `/etc/system` started, pids 17 and 18, and no other `vt`, as a tab
  has no relay;
- a click on the other window's header bar, through QMP's
  `input-send-event`: it comes to the front, as `run windows` and its
  header bar's color show;
- a drag of its header bar: `run windows` shows it moved as far as the
  pointer did;
- `run cat /etc/inittab` typed into it three times, more than its 24
  rows: it scrolls, and the prompt's cursor ends on its last row;
- a step of the wheel up over it: the view goes three rows back, drawn
  from its cells, with the toolkit's overlay scrollbar along its right;
  Backspace typed brings it back to the bottom, the slider gone and the
  cursor on the last row again;
- a line of 50 columns typed and not entered, then the window's right
  edge dragged in to 320, 40 columns: the line is wrapped again, the
  cursor 10 into the last row; dragged out to 640, it is whole again,
  the cursor 50 in;
- `cd /bin` typed into it: `run windows` shows the window titled
  `/bin`, its tab's shell's folder;
- a click on the new-tab button: `run windows` shows the window titled
  `/`, the new tab's shell's folder, and the tab bar shows under the
  header bar, the new tab raised; `echo hi` typed in it is answered in it, and
  `ps` shows both tabs' shells started by the window's `vt`;
- a click on the first tab: the title is `/bin` again, its prompt on
  its last row, 21 rows under the tab bar, and `echo hi` typed is
  answered in it;
- a click on the second tab's close button: its shell ends, the tab
  bar goes and the terminal is under the header bar again, up to the
  outline in the window's last column;
- Ctrl-Shift-T, on the USB keyboard through `wm`: a tab opened as by
  the button, the tab bar back, which its close button closes again;
- `exit` typed into the tab left: its shell ends, and with the last tab
  the window closes and its `vt` exits. `run windows` shows only the
  other, in front, and `ps` shows neither the `vt` nor anything it
  started;
- a click on that one's close button: `run windows` shows no window, and
  `ps` shows neither its `vt` nor its tab's shell, which it ended.

[tests/fullscreen.sh](../tests/fullscreen.sh) boots the screen initramfs
and runs `testcard`, a full-screen window, from the serial shell. The
pointer is not in a screendump, so it is read from QEMU's trace of
`UPDATE_CURSOR` (`tools/qemu-boot.sh`'s `QEMU_TRACE`):
- the bars over the whole screen, the top bar's rows too; the pointer
  hidden, and still so after the tablet moves; `run windows` listing the
  card first, in front; and a second one refused;
- Space on the keyboard shows its other buffer, and Esc closes it: the
  card was told frames and a release, every pixel of the screen is as it
  was before, and the pointer is back;
- with System Monitor behind it, the monitor's count of frames goes up; a
  rectangle drawn on the desktop is not on the screen until `q` ends the
  card, and then is;
- F11 closes one that heeds a close, and ends `testcard hang`, which does
  not; and one killed from the shell gives the desktop back too;
- `testcard time` times requests through `wm` and straight, its numbers
  shown and not judged.

[tests/scroller.sh](../tests/scroller.sh) boots the screen initramfs and
plays Scroller by QEMU's keyboard, checking a few pixels of its screen:
- `run open Scroller` shows the level over the whole screen, the player at
  its start, and `run windows` lists it in front;
- Right held moves the level, the player then in the middle;
- Space jumps, which it counts; Esc pauses it, Space goes on, and Esc
  twice ends it, every pixel of the desktop as it was;
- started again, F11 closes it, and `ps` lists none of it.

The rate it kept is shown and not judged. QEMU's display serves no stack,
so the game's screens by layers are tested on the host as lists of layers
(`scene_test.l0`), and run only on a Pi 5.

[tests/widgets.sh](../tests/widgets.sh) boots the screen initramfs, types
`run widgets &`, and learns where the gallery's window is from
`run windows`. Then, by screendump:
- its header bar, active;
- the toolbar on the window's ground, the line under the grid's header,
  and End Process faded, with no row selected;
- the toolbar's line, "Select a process from the list", read back
  along a row through its x-height: proportional, the `i` of "list" 2
  pixels of ink and the `m` of "from" 10, each where the sums of Source
  Sans 3's advances and kerning put its pen (`widgets_test.l0`'s
  `test_status_line` pins them); `vt.sh` still finds the terminal's
  cells 8×16, in Source Code Pro;
- a click on the second row, through QMP: the press and release go
  through `wm` to the window, and the row is tinted with the accent and
  End Process turns red;
- the focus ring, typed with `sendkey`: on Refresh after Tab, on End
  Process after Tab again, back on Refresh after Shift-Tab, the
  modifier come through `wm` and the toolkit, and gone after Esc;
- the window paced, as `run windows` lists it: each Tab's change shown
  from the buffer the screen did not show, the content's id flipping
  between window 0's two, 4 and 6, and a frame told its client for each,
  the count `run windows` gives growing at each;
- the tab bar along its foot, three tabs, the first raised; a click on
  the third raises it;
- the third's page, a boxed list: its first row's switch at its end,
  in the accent; a step of the wheel over it scrolls three rows, and
  the switch is gone from the first row;
- the second's page, the controls: a click turns its switch off, its
  knob gone from the end; a press on its slider sets it, its fill past
  where it ended, and a drag back, the button held, sets it again, short
  of there (`widgets_test.l0`'s `test_controls_placed` pins where each
  is);
- the third raised again, and a click on the second's close button
  closes it, the two left sharing the bar, the third still raised;
- a click on the title bar's close button: `wm` asks the gallery to
  close, and `ui_run` closes its window and ends it, so `run windows`
  lists none.

[tests/todo.sh](../tests/todo.sh) boots the screen initramfs, types
`run todo &`, finds To Do's window from `run windows`, its title two
words, and, by screendump, at the places `todo_test.l0`'s `test_placed`
pins:
- as it opens, no list, the window's ground where it will be;
- `milk` and Enter typed with `sendkey`, into the entry, which had the
  focus as the window opened: the task added, the list's card there;
- a click on its check box: done, the box in the accent;
- Clear Completed, then the dialog's Clear: the window beneath the
  dialog mixed with black, then the done task gone, the ground again.

[tests/agent.sh](../tests/agent.sh) boots `tests/agent-screen/etc`
(`make agent-screen-initramfs`): the desktop with the disk, the network
and `agentd`, on a fresh disk, with `tools/api-proxy/e2e_serve.py` on
the host serving `tests/agent-screen`, whose stand-in model asks for
`build_app` and whose builder paints the case's `preview.png`, 32 by
16 of the accent, as the scene `main`. It types `run chat &`, finds
Agent's window from `run windows`, and, by screendump, at the places
`chat_test.l0`'s `test_placed` and `test_said_placed` pin:
- a click on the Images toggle: the pane's ground where an image will be;
- `run agent`, a line and `/exit` at the serial shell: the line an
  outgoing bubble at the conversation's end, in the accent, and the
  build's preview, told as `agent image`, read from the home, decoded
  and shown whole in the middle of the pane.

[tests/resize.sh](../tests/resize.sh) boots the screen initramfs, types
`run widgets &`, and drags the gallery's edges with the tablet, through
QMP, checking `run windows` and, by screendump, what is shown:
- the lower right corner dragged 100 right and 60 down: the window is 100
  wider and 60 higher, in the same place, and End Process, at the
  content's right end, has moved 100 right;
- the left edge dragged 30 left: the window is 30 wider and its left
  30 less, so its right is where it was;
- the pointer, as `run windows` names it: `ew-resize` over the frame's
  right side, `nwse-resize` over the lower right corner, the arrow over
  the content;
- the top left corner grabbed just outside the window, by its rounded
  corner, and dragged 30 right and 20 down: the window that much smaller
  and its top left that much further in;
- a double click on `wm`'s own title bar: the window maximized, 1276 by
  720 at 0, 32, and another: put back, at its place and size.

[tests/procmon.sh](../tests/procmon.sh) boots the screen initramfs, types
`run procmon &`, and learns where the monitor's window is. Then, by
screendump:
- its header bar, its toolbar, the grid's header, End Process faded, and
  its own row, the eighth, with no ninth; and under the grid the
  memory's line, its level bar filled in the accent, and the CPUs',
  CPU 0's bar filled in the accent;
- after `run nap 600000 &`, nap's row, read again with nothing pressed;
- a click on it, selecting it, then on End Process, which ends it: its
  row gone, and `ps` listing no `nap`;
- after six more naps, thirteen rows, more than the ten that fit, and
  the overlay scrollbar's slider at the top;
- a step of the scroll wheel, through QMP, over the rows: scrolled to the
  end, the slider there, and the row now under the pointer tinted;
- the pointer on the scrollbar's strip: the slider wider and darker;
  then the slider dragged back up, and the rows at the top again.

[tests/disks.sh](../tests/disks.sh) boots
[tests/disks/etc](../tests/disks/etc/inittab), the screen tests' with the
disk's driver and file server, on a fresh disk from `tools/mkdisk`,
its data of L0FS version 2, writes a file on data, types `run disks &`, and learns where its window
is. Then, by screendump:
- the sidebar's ground and its drive's row, selected;
- the bar: data selected in the accent, the free space before it on the
  window's ground, and scratch on white;
- a click on scratch, selecting it;
- Format Volume..., whose dialog shows its red Format button over the
  window dimmed, and Esc, which closes it;
- Upgrade Volume..., its dialog, and the dialog's Upgrade: the button is
  gone, and at the serial shell `upgrade data` says it is version 3
  already and the file is still there;
- Format Volume... again, and the dialog's Format: then `ls
  /Volumes/data` at the serial shell lists no file.

[tests/installer.sh](../tests/installer.sh) boots
[tests/installer/etc](../tests/installer/etc/inittab), the disks test's
with the network, on a disk of System and data, with `e2e_serve.py`'s
proxy serving `tests/e2e/install_net`'s release on a free port its copy
of `agent/config` names; types `run installer &`, and learns where its
window is. Then:
- by screendump, a fresh install onto System, as `/` is the initramfs:
  its Install button red, data's status dot green, and the dot of what
  it will erase yellow;
- a click on Install, and within 2 minutes, that dot green, Done;
- at the serial shell, the model in `/Volumes/data/speech` and the
  release's `motd` on System.

[tests/disks-create.sh](../tests/disks-create.sh) boots the same, on a
disk `build/mkfs` makes with 496 sectors free between data and scratch,
and by screendump:
- a click on that free space, selecting it;
- Create Partition..., whose dialog shows its entry focused, in the
  accent's ring, and Create in the accent;
- 999 typed through the monitor's `sendkey` for the size, too much,
  fading Create, and then 254, which fits;
- Enter: the dialog gone, and the new partition selected where the
  free space was;
- Format..., whose dialog has its entry focused and Format faded, for
  no name; `made` typed, and Format in the accent;
- Enter: the dialog gone; then `ls /Volumes` at the serial shell lists
  `made`, and a file written to it is read back.

[tests/files.sh](../tests/files.sh) boots the same, writes a file on data,
types `run files &`, and learns where its window is, its content at its
own top left, as `wm` draws no title bar for it. Then, by screendump, the
tablet through QMP, its right button too, and keys through the monitor:
- its own two header bars' ground, the sidebar's, Computer's row
  selected, and `/`'s folders' tiles in the accent;
- a click on data's row, selecting it; a double click on the file, which
  shows its text as a list of its lines, its one line wider than the
  preview, with the scrollbar across at its start; a drag of that
  slider 100 right, which scrolls the line across, the slider 100
  further; and Esc, back to the tiles. QEMU's tablet sends no wheel
  across (`wheel-left` and `wheel-right` reach `virtio-input` as
  nothing), so the wheel across is tested on the host
  (`window_test`, `virtio-input_test`);
- a drag of the place's header bar's ground, which asks `wm` to `move`
  the window: `windows` says it is 100 right and 80 down; a double click
  there, which asks `wm` to `maximize` it: 1280 by 768 at 0, 32; and
  another, which puts it back, at its place and size; then drags from
  inside its edges, which ask `wm` to resize it by `edges`: its right
  side 60 right, 60 wider; its bottom left corner 60 right and 40 down,
  its left side moved and 40 taller; and its bottom 40 up, its height
  back; and with no button down, `windows` names the pointer the client
  asked for with `cursor`: `ew-resize` inside its right edge,
  `nesw-resize` inside its bottom left corner, the arrow inside;
- the toggle to the list, its header's line;
- a right click on the file, Rename..., a new name typed and Enter: `ls`
  at the serial shell lists the file so;
- the menu button's New Folder..., the pointer over its entry, which
  `windows` names `text`, the I-beam, a name and Enter: the folder made;
  Delete, and the dialog's Delete: it gone again;
- Volumes, scratch selected, F2, `notes` and Enter: `ls /Volumes` lists
  `notes`, relabelled;
- the window dragged to 0, 32, and the menu button's New Window:
  `windows` lists two Files windows of one client, the new one in front
  at `/Volumes` too; the new one dragged to 400, 240, over the first's
  right and foot; a click on its Computer takes it to `/` and leaves
  the first at `/Volumes`; a click on the first's data brings it in
  front at data, and the new one, brought back, is still at `/`;
- the first's own close button: `windows` lists one Files, the new one;
- its own close button: `windows` lists no Files, the last closed.

[tests/partitions.sh](../tests/partitions.sh) boots the same, with `rtc
clock`, on a disk `build/mkfs` makes with room between its volumes, and
at the serial shell: `partition 400`, which says a UUID of version 7
that begins with the clock's time; `mkfs` of that UUID, whose volume is
listed in `/Volumes`, holds a file written to it, and is counted by
`df`; a second `mkfs` of it, refused; and, booted again on the same
disk, the volume mounted at once, its file there, and the UUID still
naming its partition.

[tests/big-volume.sh](../tests/big-volume.sh) boots the same on a blank
disk of 65 GB, a sparse file: `erase disk0`, a partition of 64 GB, and
`mkfs` on it, whose size `df` says; a directory and a file written and
read back, and read again once the board is booted anew. `tests/big-volume.sh
256` does so with the largest volume there is.

[tests/status-menu.sh](../tests/status-menu.sh) boots the screen tests'
initramfs, with no audio server, and clicks the top bar's status button
at its right end: the pill and the card show, Esc closes them, the
settings button closes the card and opens Settings, in front, as `run
windows` lists it, power opens Restart and Shut Down
in the card, which grows, a click on the page closes it, Restart resets
the board, which the kernel says and QEMU boots again, and Shut Down
stops the board.

[tests/settings-sound.sh](../tests/settings-sound.sh) (`make
settings-sound-initramfs`, `tests/settings-sound/etc`) boots a system
volume (`root=`) with `wm`, the audio server and two of QEMU's USB
speakers: the status menu's settings button opens Settings, and pressed
again opens no second window; in its Sound panel a click on the second
speaker makes it the default, as `sound` then lists; `/etc/audio` names
it and still has the volume line written there before; a press on its
volume slider sets its volume, which `/etc/audio` then has too; the first
speaker's Test button plays a tone on the left, then one on the right, in
the WAV QEMU writes of it (`QEMU_AUDIO_WAV`); and after
a `reboot` it is the default still, at that volume.

[tests/screenshot.sh](../tests/screenshot.sh) (`make
screenshot-initramfs`, `tests/screenshot/etc`) boots the desktop on
USB's keyboard and tablet with the audio server and QEMU's usb-audio
speaker, and a disk whose `data` volume is FAT32: the status button
shows the speaker once `wm` has the volume; the card's slider, pressed
and dragged, sets it, as `sound volume 1` then says; the screenshot
button freezes the screen, a drag outlines an area in the accent color,
and the release saves it, as `snip`'s line in the log says; `snip X Y W
H FILE` from the shell saves another; and both PNGs, copied off the
volume with mtools once it is unmounted, are pixel for pixel what
QEMU's screendump has there. Without mtools it is skipped.

[tests/launcher.sh](../tests/launcher.sh) boots the screen tests' initramfs
and clicks the top bar's Applications with the tablet: the launcher
opens, Applications on its pill and the page's ground showing, and
Terminal's icon, its dark square, in the grid's ninth cell, the first
of its second row, after Settings. Esc closes
it, and so does a click on the page. A click on Terminal starts it: `run
windows` lists its window, titled `/`, its shell's folder, in front, and
the top bar names it Terminal, a pixel of the `T` lit as Source Sans 3's
glyph covers it, where its title, `/`, would show none.

[tests/launcher-install.sh](../tests/launcher-install.sh) boots a system
volume (`root=`) with `wm` and no window, opens the launcher, and
installs another app from the shell, a bundle `Extra.app` of a copy
of Terminal's program and icon and a manifest `write` and `append` make.
Opened again, the launcher shows it in the fourth cell, Terminal moved
on to the tenth, and a click on it starts it, the top bar naming it
Extra.

[tests/fontview.sh](../tests/fontview.sh) boots the screen tests'
initramfs and opens Fonts from the launcher: four cards, each its face's
"Aa" inked, and no fifth; a click on Source Sans 3's opens its page,
where, in the pangram at 64, the `i` of "big" inks 5 columns of a row
through the x-height and the `m` of "my" 37, each where the sums of
the advances and kerning put its pen; Back, then Source Code Pro's card,
where the same `m` and `i` each ink only the cell of 32 that 14 and 18
cells along put them in: the same width. It reads proportional text's
pixels, as `launcher.sh` reads the top bar's. Then `run fonts` at the
serial line: Source Code Pro and Source Sans 3 at 12, made for Fonts,
each held by one process, Fonts.

[tests/responsive.sh](../tests/responsive.sh) boots the disks'
initramfs on a disk whose data volume holds a folder of 400 files,
made with `tools/mkdisk` from a cpio, and keeps one QMP and one monitor
connection open, each command waited on until QEMU answers, so nothing
is timed but QEMU's own work. With Fonts' Source Sans 3 page open, it
moves the pointer from the title onto Back and takes screendumps one
after another until Back's ground is lit (`62 62 62` on `48 48 48`):
the quickest of five tries is within 250 ms of the move. Then `run open
files /Volumes/data/many`, a Files window that asks `fs` for the folder
and looks at its files as idle work, and the same of its menu button,
and the folder's first tile drawn. The bound is 250 ms, not 50: alone
the button shows lit 36 to 65 ms after the move, in the second dump, a
dump 15 to 30 ms of it and stopping the board as QEMU writes it, and
`make e2e` boots several at once.

Every boot is killed after two minutes by [tools/deadline](../tools/deadline),
since macOS has no `timeout`. The longest, `install_boot`, takes about
3 s alone, and longer beside other boots writing their disks: it took
25 s on one CPU, and 55 s on a busier host, before file data went
through windows (roadmap 0023's log has the timings). `tests/e2e.sh` also builds three programs
of a few aarch64 instructions each, each an ELF of one code segment it
writes with `printf`, for what L0 code cannot do on purpose: fault, pass
a bad buffer, and wait on nothing.

[tools/cputimes](../tools/cputimes) times boots on one CPU and on four,
for roadmap 0002, and is no test: e2e cases, or its own in
`tools/cputimes.d` (`install` alone, `install --boot` three times, 9,000
pings, and pings beside three `spin`s), each booted by `tests/e2e.sh`
several times, interleaved, with each CPU count and each kernel image it
is given, and their medians printed.

## Limits

- **The screen tests run in 2D mode** (`GPU=2d`, the default of
  `tools/qemu-boot.sh`): `screendump` fails with "no surface" on a GL
  scanout. The 3D mode is tried by `make demo`.
