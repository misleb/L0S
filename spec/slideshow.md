# Slideshows

`showoff` ([user/bin/showoff](../user/bin/showoff/showoff.l0)) plays a
slideshow full screen: photographs one after another, with fades, pushes,
captions, pans, zooms and videos' clips where the display driver serves
them. The show is a folder on a volume, a **show bundle**, as ShowOff, an
app for the Mac, writes one: its photographs are already fitted to the
screen, and stored as raw pixels, so nothing is decoded or scaled here.

It is a command, not an app of the desktop. It has no window, and is the
display driver's one client, so it runs in place of `wm`, never beside
it. `make showoff` boots it on QEMU with a sample show
([below](#the-sample-show)), and a card made with `PI5_ETC=pi5/show` plays
one on a Raspberry Pi 5, over `hvs-show`
([pi5.md](pi5.md#a-card-that-plays-a-slideshow)). The desktop's inittabs
do not start it.

## The bundle

```
catalog.json                the shows, the screen they are for, their grid
shows/ID/show.json          each show's manifest
assets/xx/DIGEST.raw        the raw images both name
assets/xx/DIGEST.hevc       a clip's stream
assets/xx/DIGEST.hvr        that clip's record
```

[format/showbundle.l0](../user/lib/format/showbundle.l0),
[format/showclip.l0](../user/lib/format/showclip.l0) and
[format/showextras.l0](../user/lib/format/showextras.l0) read the JSON,
with the program's `files.l0` opening the files. A field not named here is
passed over. A file is refused if it is not JSON, is over its limit, nests
deeper than 16, or gives an object the same field twice.

An **asset's path** is `assets/xx/DIGEST.raw`, or `.hevc` or `.hvr` for a
clip's two files: DIGEST 32 lowercase hex digits, `xx` its first two. A **show's ID** is 1 to 64 of `a` to `z`, `0`
to `9` and `-`, and its manifest is at `shows/ID/show.json` and nowhere
else. No other path is taken, so none leads out of the folder. That a
file's contents have the digest it is named by is not checked: the CRCs in
the image are.

`catalog.json`, at most 256 KB:

| Field | Meaning |
|---|---|
| `format`, `version` | `"showoff-catalog"`, 1 |
| `screen` | `width` and `height`, the pixels every image is fitted to; the display's mode must be the same |
| `selected` | the ID of the show that plays unless another is chosen |
| `shows` | at most 1,000 of `{"id": ID, "show": PATH}`; the one played must be there once, by its own path |
| `grid` | optional, the slideshows screen: `columns` and `rows` (1 to 32), `x`, `y`, `width` and `height` of the first tile, `stepX` and `stepY` from one to the next, and `pages`, the assets drawn behind them, one for each `columns * rows` shows |

A grid's tiles must have 8 clear pixels round each, for the box that marks
one. A grid that is wrong here is said, and the selected show plays; a
page's image that cannot be read ends the player.

`show.json`, at most 1 MB:

| Field | Meaning |
|---|---|
| `format`, `version`, `id` | `"showoff-show"`, 1, the ID the catalog has |
| `background` | `"#RRGGBB"`, the color round a photograph smaller than the screen |
| `loop` | `true` or `false` |
| `defaultDurationMs` | how long a slide without its own time is shown |
| `transition` | how each slide comes unless it says |
| `captionDelayMs` | how long into a slide its caption appears, and not before its transition has ended; 180 without it, and no captions at all if it is no such number. A slide that ends sooner shows none |
| `items` | the slides, 1 to 5,000 |

and each item:

| Field | Meaning |
|---|---|
| `image` | the asset of its photograph |
| `durationMs` | how long it is shown; 0, until a key |
| `transition` | `{"kind": "cut"}`; `{"kind": "fade", "durationMs": MS}`; or `{"kind": "push", "durationMs": MS, "direction": D, "easing": "smooth"}`, D `left`, `right`, `up` or `down`; MS at most 10,000 |
| `caption` | `{"image": ASSET, "x": X, "y": Y}`: an image with its text drawn in it, and where on the screen its top left goes, off the edge if it says so |
| `panSource` | `{"image": ASSET, "from": VIEW, "to": VIEW, "durationMs": MS, "easing": "linear"}`: a larger photograph, and the part of it on the screen as the slide begins and once MS have gone, a VIEW being `x`, `y`, `width` and `height` in its pixels with at most two decimals. Views the size of the screen pan; others zoom |
| `kind` | `"video"` for an item that may have a clip; nothing else is asked of it |
| `clip` | a video's clip, [below](#clips) |

What is wrong in a field of the show, an `image` or a `durationMs` refuses
the show, with why. What is wrong in a transition, caption or pan leaves
only that out: the show's own transition, or a cut; no caption; the fitted
photograph, still. A video's `image` is a still picture of it, which is
shown until its clip plays, and for the item's time if none does. An
item with no `durationMs` lasts its clip, or, without one, the show's
`defaultDurationMs`.

### Clips

An item of kind `video` may have a `clip`, H.265 made for a Raspberry Pi
5's decoder ([display.md](display.md)), beside its `image`:

```json
"clip": {"stream": "assets/xx/DIGEST.hevc", "frames": "assets/xx/DIGEST.hvr",
         "width": 810, "height": 1080, "frameCount": 243,
         "fps": {"num": 30, "den": 1}, "durationMs": 8100}
```

| Field | Meaning |
|---|---|
| `stream` | the asset of its H.265 stream, a `.hevc` |
| `frames` | the asset of its record, a `.hvr`: `GL0WHVR1`, a header and 64 bytes for each frame, which [media/hevc_record.l0](../user/lib/media/hevc_record.l0) reads |
| `width`, `height` | the size it is shown at, both even, and no larger than the screen |
| `frameCount` | its frames, 1 to 108,000 |
| `fps` | its rate, `num` frames in `den` seconds: more than 0, at most 30 a second, `den` at most 1,000,000 |
| `durationMs` | how long that is: `frameCount * 1000 * den / num`, rounded down |

A clip that is wrong in any of these is left out, and nothing else is.
Neither file is opened to check it until it is to play
([below](#clips-played)).

## The raw images

[format/rawimage.l0](../user/lib/format/rawimage.l0) reads both kinds. A
header is a magic of 8 bytes and then 32-bit numbers, least significant
byte first, the last of them the CRC-32 of the header before it. The
pixels follow, rows from the top with nothing between them, and end the
file. A side is 1 to 8,192 pixels, and the pixels at most 64 MiB.

`GL0WRAW1`, packed pixels, a header of 48 bytes:

| At | Number |
|---|---|
| 8 | 48 |
| 12, 16 | width, height |
| 20 | bytes from a row to the next: width * 4 |
| 24 | 1, a photograph: blue, green, red, 255. 3, a caption: blue, green, red, alpha, the colors already multiplied by alpha |
| 28 | 1, upright |
| 32 | the pixels' bytes |
| 36 | the pixels' CRC-32 |
| 40 | a second CRC, not read here |
| 44 | the header's CRC-32 |

`GL0WRAW2`, NV12, a photograph's only, its width and height even, a header
of 96 bytes. After the luma, a byte a pixel, comes the chroma, a pair Cb,
Cr for each 2 by 2 pixels:

| At | Number |
|---|---|
| 8 | 96 |
| 12, 16 | width, height |
| 20 to 40 | 1, NV12; 1, upright; 709, BT.709's matrix; 1, full range; 1, chroma centered between its pixels; 1, encoded as sRGB |
| 44 to 64 | the luma: its offset in the file, 96; width; height; bytes a row, width; its bytes; its CRC-32 |
| 68 to 88 | the chroma: its offset; width / 2; height / 2; bytes a row, width; its bytes; its CRC-32 |
| 92 | the header's CRC-32 |

## The player

```
showoff DIR [slides=N] [zero=MS] [serial=no] [end=restart|off]
        [pans=whole|compare] [browse=no] [show=ID] [start=selected]
```

| Word | Meaning |
|---|---|
| `DIR` | the folder of `catalog.json`; waited for up to 20 s, while its volume is mounted |
| `slides=N` | end once the Nth slide shown has had its time |
| `zero=MS` | show a slide of duration 0 for MS instead |
| `serial=no` | leave the serial line to a shell |
| `end=restart`, `end=off` | restart the board, or stop it as Shut Down does, once the player ends, however it does |
| `pans=whole`, `pans=compare` | pans and zooms by whole pixels, or every other slide's so; by 64ths of one otherwise, where the driver can |
| `browse=no` | no slideshows screen |
| `show=ID` | play that show at once |
| `start=selected` | open the slideshows screen as if Enter were pressed on the selected show |

It asks the driver what it can do ([The display](display.md)). With
`stack` and `alpha`, slides fade and push and have captions; with `yuv`
an NV12 photograph goes to the screen as it is, and with all three slides
pan, by 64ths of a pixel with `fine`, and zoom with `resize`, by 64ths
with `fine` and `zoom`; with `background` the ground is the show's color. Without them slides are cut,
uncaptioned and still, on black, and NV12 is made packed pixels here.

Where the catalog has a grid and the driver serves `stack`, it opens on
the **slideshows screen**: a page of the grid with a gold box on a tile.
Enter plays the show boxed, and Esc from it comes back. Otherwise the
selected show plays.

Three photographs' buffers and three captions' are made once, 40 MiB and 2
MB each, and shared with the driver: the slide on the screen, the one just
left, which the driver may still be reading, and the next, read ahead.
`owners.l0` keeps whose each is, by the driver's replies and `release`
notices, and no byte is written to one that is not the player's.

| Key | In a show | On the slideshows screen | In the menu |
|---|---|---|---|
| Right, a remote's Next, Page Down | next | Right: box right | |
| Left, a remote's Previous, Page Up | the one before | Left: box left | |
| Up, Down | next, the one before | box up, down | up, down |
| Enter | next | play | choose |
| Space, a remote's OK or Play/Pause | pause, and go on | OK, Play/Pause: play | OK: choose |
| Esc, a remote's Back | the slideshows screen, if it opened the show (so does a remote's Home), or the menu | the menu | close it |
| Q | end | end | end |

The serial line takes the same as words, a line each: `next`, `prev`,
`pause`, `quit`, `up`, `down`, `left`, `right`, `enter`, `esc`. The menu
is Back to Raspberry Pi OS, which asks the Pi's firmware to boot its
other system once and restarts, Restart, and Power off. Where the driver
serves no `stack` there is no menu, and Esc ends the player.

What it does it says on standard output, each line beginning `PLAYER `:
the slides as they are read and shown, how late, each fade's frames and
those missed, reckoned at 60 a second, and

- `refused: K of N, FILE: WHY` for a photograph that is not what its
  header says, or cannot be read: a CRC that is wrong, a file that ends
  early or has more after its pixels, a size larger than the screen. It is
  left out from then on, and the slide before stays up meanwhile;
- `caption left out:` and `pan left out:` the same way, the slide shown
  without;
- `clip: K of N, FILE, begun MS ms into its slide`, and after it how many
  of its frames were shown, how many had no picture, and the longest time
  between two refreshes told; and `clip left out:`, with why;
- `result: PASS`, status 0; `result: FAIL`, 1, a start that failed
  included; `result: BLOCKED-SAFE`, 3, the driver having told no frame for
  2 s, the screen then left as it is.

### Clips played

A clip plays where the driver lists `clip`, `yuv`, `stack`, `alpha` and
`stackdone`, as `hvs-show` does on a Pi 5 whose decoder came up. Elsewhere
its slide is its still picture. A slide that pans plays none.

- **Read ahead**, as its slide's photograph is: its record whole, then its
  stream, into one of two areas of 8 MiB shared with the driver, used as a
  ring; the other is the playing clip's. The playing clip's reads come
  first when less than half its area is ahead of what is decoded.
- **Checked** before a byte of it is given to the driver: the record
  against itself, against the stream's length, and against the manifest's
  frames, size and rate.
- **Opened** once the slide before has no clip left to play, as the driver
  takes one at a time, and never while a photograph moves.
- **Begun by a cut**, over the still picture, once its slide is on the
  screen, no fade is, and four frames are decoded. The slide's time starts
  again with the first frame, so a clip is not cut by what it waited. From
  then on each refresh shows the newest decoded frame that is due: one that
  comes late is passed over, and the clip keeps its time. A slide shorter
  than its clip cuts it, and a longer one holds its last frame.
- **Under its caption**, which comes at its own time, before the clip
  begins or after, and stays as it does.
- **Left** by the next slide's fade or push over the last frame shown,
  which stands still in its place over the still picture, and is let go as
  the transition ends. The next clip begins after that.
- **Paused** with the show, on the frame it is at, or the last frame as a
  transition from it is paused. Asked for again, it plays from the start.
- **Under the menu** it stands still, as paused, and goes on from there.
  Esc to the slideshows screen ends it.

A clip that cannot be read, is not what its record says, or is refused by
the driver is left out from then on, and its slide is its still picture. A
frame without a picture is passed over. If the driver gives its decoder up
no clip plays again until the board restarts, and the show goes on, a
transition or the menu then over the still picture alone. The
state of the clips is `film.l0`'s, pure, and `films.l0` asks and is told.

## The sample show

`make showoff` boots the player on QEMU, on a screen of 1920×1080, in
place of the desktop ([demo/showoff/etc](../demo/showoff/etc/inittab)),
with a show [tools/mkshow](../tools/mkshow) makes on a FAT32 disk,
`build/showoff.img`: `bars`, eight slides of color bars, one of a duration
of 0, three of them damaged on purpose, a CRC, an end cut short and a byte
too many. The five others go round until Q. Where the driver serves them,
their transitions are a cut, fades and a push, three have a caption, the
one pushed in zooms for 6 s into a larger photograph, and the last pans
for 6 s across another. A second show, `ramp`, of one slide, and a third,
`clips`, are there for the slideshows screen, a grid of the three. `clips`
is two photographs and three videos, whose clip is the pattern the
decoder's tests use: one plays whole, under a caption, one is pushed in and
cut, and one, its stream cut short, is left out. On QEMU they are still
pictures.
`tests/showoff.sh` ([testing.md](testing.md)) plays `bars`.

## Limits

- **On QEMU slides are cut**, with no captions, pans, slideshows screen or
  menu, and on black whatever `background` says: `virtio-gpu` lists none
  of the abilities they need.
- **A zoom past 2/3 or twice a photograph's size is left out**: the slide
  shows its fitted photograph, still.
- **A zoom moves by whole pixels of the photograph** where the driver does
  not list `zoom`, with `pans=whole`, and where 64ths alone would take it
  past 2/3 or twice its size, so a slow one stands still for some
  refreshes: on a Pi 5 one that widens by 320 pixels in 9 s showed 297
  frames of the 540 there were.
- **Back to Raspberry Pi OS does not look for one first.** The firmware
  starts the partition the `[tryboot]` section of the card's
  `autoboot.txt` names, where that has `tryboot_a_b=1`, and otherwise what
  `tryboot.txt` says. On a card with neither, as `make pi5-card` makes it,
  it looks on USB, then starts over, and L0S is not booted again until the
  power is taken off and put back.
- **A photograph of 1920×1080 takes some 1.2 s to read from a Pi 5's
  card**, and a pan's source of 1920×3414 some 4 s, so a slide after one
  timed for less comes late. The others came at most 66 ms after their
  time, but for one after damaged files. A pan there now and then holds a
  frame a refresh or two too long.
- **A photograph of 1920×1080, 3 MB, takes some 7 s to read on QEMU**, so
  slides there come later than their times. The player says how much.
- **No start on a screen 4096 wide by 2160** where the driver has no
  `yuv`: a photograph's buffer there would be past the 64 MiB a process
  can share at once, and the player says so and ends.
- **A clip of more than 65,534 frames**, 36 minutes at 30 a second, is left
  out as it comes to be opened: its record is past the 4 MiB the display
  protocol takes.
- **A read the file server never answers** is waited for without end, so
  the show goes no further than what it has read.
- **A clip stands still** as the next slide fades or is pushed in over it,
  and begins only once its own slide has. It has no sound.
- **Two clips one after another** begin later than one after a photograph:
  the second is opened, and its first four frames decoded, only once its
  slide is up.
- **A clip on a card too slow for it** passes frames over, and the clip
  after it is not read ahead meanwhile.
- **One size of screen.** A show for another size than the display's mode
  is refused, not scaled.
- **Nothing tells of a volume mounted**, so the folder is looked for every
  100 ms.
