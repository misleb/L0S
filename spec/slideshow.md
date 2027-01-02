# Slideshows

`showoff` ([user/bin/showoff](../user/bin/showoff/showoff.l0)) plays a
slideshow full screen: photographs one after another, with fades, pushes,
captions, pans, zooms and videos' clips where the display driver serves
them. The show is a folder on a volume, a **show bundle**, as ShowOff, an
app for the Mac, writes one: its photographs are already fitted to the
screen, and stored as raw pixels, so nothing is decoded or scaled here.

From the desktop it is played by the app
[Slideshow](#from-the-desktop), in a full-screen window of `wm`'s. With no
`wm` running it is the display driver's one client: a board that boots
into a show has no desktop. That is where to see all it does, on a
Raspberry Pi 5 over `hvs`:
[On a Raspberry Pi 5](#on-a-raspberry-pi-5) makes a card that plays the
sample show. `make showoff` boots the same show on QEMU, which shows its
photographs alone, by cuts ([On QEMU](#on-qemu)).

## The bundle

```
catalog.json                the shows, the screen they are for, their grid
shows/ID/show.json          each show's manifest
assets/xx/DIGEST.raw        the raw images both name
assets/xx/DIGEST.hevc       a clip's stream
assets/xx/DIGEST.hvr        that clip's record
```

[format/showbundle.l0](../user/lib/format/showbundle.l0),
[format/showface.l0](../user/lib/format/showface.l0),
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
| `shows` | at most 1,000 of `{"id": ID, "show": PATH}`; the one played must be there once, by its own path. Each may have a `title`, and a `thumb`, an asset, for a show whose manifest has no title or cover ([below](#a-shows-title-and-cover)); and `categories`, names, of which the first eight count, that the slideshows screen can show it by |
| `grid` | optional, the slideshows screen. `{}`, or any object without `pages`: the player draws it. With `pages`, it is those pictures: `columns` and `rows` (1 to 32), `x`, `y`, `width` and `height` of the first tile, `stepX` and `stepY` from one to the next, and `pages`, the assets drawn behind them, one for each `columns * rows` shows |

With pages, a grid's tiles must have 8 clear pixels round each, for the box that marks
one. A grid that is wrong here is said, and the selected show plays; a
page's image that cannot be read ends the player.

`show.json`, at most 1 MB:

| Field | Meaning |
|---|---|
| `format`, `version`, `id` | `"showoff-show"`, 1, the ID the catalog has |
| `background` | `"#RRGGBB"`, the color round a photograph smaller than the screen |
| `loop` | `true` or `false` |
| `title` | optional, what the show is called on the slideshows screen |
| `cover` | optional, which slide's `small` is its cover there, by its place in `items` from 0; the first's without it, or if there is no such slide |
| `defaultDurationMs` | how long a slide without its own time is shown |
| `transition` | how each slide comes unless it says |
| `captionDelayMs` | how long into a slide its caption appears, and not before its transition has ended; 180 without it, and no captions at all if it is no such number. A slide that ends sooner shows none |
| `items` | the slides, 1 to 5,000 |

and each item:

| Field | Meaning |
|---|---|
| `image` | the asset of its photograph |
| `durationMs` | how long it is shown; 0, until a key |
| `small` | optional, the asset of a small picture of the slide, at most 768 by 432 |
| `transition` | `{"kind": "cut"}`; `{"kind": "fade", "durationMs": MS}`; or `{"kind": "push", "durationMs": MS, "direction": D, "easing": "smooth"}`, D `left`, `right`, `up` or `down`; MS at most 10,000 |
| `caption` | `{"image": ASSET, "x": X, "y": Y}`: an image with its text drawn in it, and where on the screen its top left goes, off the edge if it says so |
| `panSource` | `{"image": ASSET, "from": VIEW, "to": VIEW, "durationMs": MS, "easing": E}`: a larger photograph, and the part of it on the screen as the slide begins and once MS have gone, a VIEW being `x`, `y`, `width` and `height` in its pixels with at most two decimals. Views the size of the screen pan; others zoom. E is `linear`, the view's edges going evenly, or `steady`, its size changing by the same ratio each frame |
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

## Making a bundle

For whoever writes a bundle without ShowOff, a program or an AI. The
fields are above; this is the order to work in, what must be worked out,
and what goes wrong unsaid. [tools/mkshow](../tools/mkshow) is a whole
writer in Python, with both raw images, captions, a pan, a zoom, clips and
a grid; start from its `sealed`, `planar`, `packed` and `asset`. Its show
`bars` has damaged files on purpose, which are not to be copied.

1. **Take the screen's size** from the display the show is for. Nothing is
   scaled to it later.
2. **Fit each photograph** within it, upright, keeping its shape, and
   write it at that size, with no bars of its own: the player centers it
   on `background`.
3. **Write each raw image**, name it by its own bytes, and note its path.
4. **Write each `show.json`**, then `catalog.json`.

A small bundle's two JSON files, without the images. `catalog.json`:

```json
{"format": "showoff-catalog", "version": 1,
 "screen": {"width": 1920, "height": 1080}, "selected": "trip",
 "shows": [{"id": "trip", "show": "shows/trip/show.json"}]}
```

`shows/trip/show.json`, of one slide, which fades in and has a caption and
a zoom:

```json
{"format": "showoff-show", "version": 1, "id": "trip",
 "background": "#000000", "loop": true, "defaultDurationMs": 6000,
 "transition": {"kind": "fade", "durationMs": 800},
 "items": [
  {"kind": "still",
   "image": "assets/0a/0a112233445566778899aabbccddeeff.raw",
   "caption": {"image": "assets/1b/1b112233445566778899aabbccddeeff.raw",
               "x": 760, "y": 1000},
   "panSource": {"image": "assets/2c/2c112233445566778899aabbccddeeff.raw",
                 "from": {"x": 0, "y": 0, "width": 2880, "height": 1620},
                 "to": {"x": 480, "y": 270, "width": 1920, "height": 1080},
                 "durationMs": 6000, "easing": "linear"}}]}
```

- **Digests.** `mkshow` takes the first 32 hex digits of the SHA-256 of
  the whole file, header and all. The same file used twice is then one
  asset.
- **NV12 from RGB**, for photographs. With R, G and B from 0 to 255 as
  sRGB has them, not made linear first: Y = 0.2126 R + 0.7152 G + 0.0722 B,
  Cb = 128 + (B - Y) / 1.8556, Cr = 128 + (R - Y) / 1.5748, each rounded
  and kept to 0 to 255, and Cb and Cr averaged over each 2 by 2 pixels.
  This is the full range: the usual 16 to 235 looks washed out, and nothing
  refuses it. A photograph fitted to an odd side loses a row or column.
- **Captions** are pictures: the player draws no text, and passes over a
  `text` field. Draw the words, and any shade behind them, on a clear
  ground, as packed pixels of format 3, blue, green and red each
  multiplied by alpha / 255. A row's bytes, `width * 4` rounded up to a
  multiple of 32, times the height are at most 1,966,080: 256 rows at 1,920
  wide.
- **Pans and zooms** need a photograph in NV12, of the same picture as
  `image`, which is shown where the driver cannot move it. For a pan it
  covers the screen; for a zoom each view is from half the screen's size
  to one and a half times it, each way, all the time. Give a view the
  screen's shape, or the picture is stretched, and keep it inside the
  photograph, or it is cut to it. The photograph takes at most 40 MiB, its
  rows rounded up to 32 bytes: 5760 by 4072 fits.
- **A zoom longer than one photograph has room for** is several slides cut
  to in turn, each with a photograph of its own, cut from the one large
  picture at its own scale. Give each `steady`, the same `durationMs` as
  its slide, a `to` that is the next one's `from` in the picture, and the
  same ratio between the two, and it goes in as one. A player from before
  `steady` shows each such slide still.
- **The slideshows screen** is the player's to draw: give the catalog
  `"grid": {}`, each show a `title`, and each slide a `small`
  ([A show's title and cover](#a-shows-title-and-cover)). Leave `grid` out
  for a show that plays at once.
- **A grid's pages**, for a screen drawn elsewhere, are pictures of the screen's size with every tile
  drawn, and any title: the player adds only the gold box. Tiles go in the
  order of `shows`, row by row, and there are exactly as many pages as they
  need. A player from before the screen was drawn here needs them: without
  `pages` it says the grid is wrong, and plays the selected show.
- **Clips** need a record that agrees with the stream frame by frame, so it
  cannot be written by hand. `SETTINGS` in
  [make.py](../tools/hevc-testdata/make.py) are x265's for a stream the
  decoder takes, and `stream_facts` and `record` in
  [facts.py](../tools/hevc-testdata/facts.py) make the record from one.
  They are the test clips' tools, and need `x265` and `ffmpeg`. Without
  them, leave `clip` out: the video is its still picture.

### A show's title and cover

Four fields, all optional, say what a show is on the slideshows screen that
the player draws. In `catalog.json`:

```
"grid": {},
"shows": [
  {"id": "coast", "show": "shows/coast/show.json", "title": "The coast",
   "thumb": "assets/3f/3f....raw"}
]
```

and in the show's own `show.json`:

```
"title": "The coast",
"cover": 2,
"items": [
  {"image": "assets/a1/a1....raw", "durationMs": 5000,
   "small": "assets/b2/b2....raw"},
  ...
]
```

| Field | Without it, or wrong |
|---|---|
| `title` in `show.json` | the catalog's `title`, and without that the show's ID |
| `small` | if it is the cover's, the catalog's `thumb`, and without that a plain dark place with the title on it |
| `cover` | the first slide's `small` |
| `title` and `thumb` in `catalog.json` | as above: they are for a show whose manifest has none |

- A **small picture** is a raw image, NV12 or packed, as large as fits 768
  by 432 in the photograph's own shape: the whole photograph, or a video's
  still, without its caption. In NV12 it is at most half a megabyte. Every
  slide should have one: besides the cover, they are what the show's
  [preview](#the-slideshows-screens-bar-heart-and-preview) is made of.
- One **near its place's shape,** 16 by 9, fills it if seven tenths of it
  or more are then seen, as of 4 by 3 and 5 by 4: what is too much is cut
  evenly at the sides, or 15 parts in 100 of it above and the rest below.
  Any other, **tall, square or very wide,** is shown whole.
- A **title** is UTF-8, its first 120 characters kept, and drawn in the
  characters 32 to 126: a letter loses its accent, a curly quote or a dash
  is typed, and any other character is `?`. It is over the cover's foot, in
  one line or two, and cut with `...` if it needs more.
- `version` stays 1. These fields are passed over by a player from before
  them, and a bundle without them plays as it did.

**What fails unsaid.** A show, a photograph or a clip that is refused is
said on the `PLAYER ` lines, with why. A `transition`, `caption` or
`panSource` whose JSON is wrong is only left out, with no line. So check
these before writing:

- a push has `"easing": "smooth"`, a `panSource` `"easing": "linear"` or `"steady"`;
- whole numbers are written so, `800` and not `800.0`, everywhere but in a
  VIEW; there, at most two decimals, no exponent and nothing below 0, so
  round what was computed;
- a transition is at most 10,000 ms, and a caption's `x` and `y` are both
  there;
- digests are lowercase, and `xx` is the digest's own first two.

The player's `show:` line counts the slides pushed to, those that pan or
zoom and those with a clip: fewer than were written means one was left
out. Fades and captions are not counted. Try a show on a Pi 5
([below](#on-a-raspberry-pi-5)): QEMU's display does none of these
([Limits](#limits)), so a boot there tries only the photographs and that
the show is taken.

## The player

```
showoff DIR [slides=N] [zero=MS] [serial=no] [end=restart|off]
        [pans=whole|compare] [browse=no] [show=ID] [start=selected]
        [settings=/PATH] [history=/PATH]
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
| `settings=/PATH` | keep what is set in a show in that file, and begin as it says |
| `history=/PATH` | keep the plays, the favorites and the order of the slideshows screen in that file, and begin as it says |

It asks the driver what it can do ([The display](display.md)). With
`stack` and `alpha`, slides fade and push and have captions; with `yuv`
an NV12 photograph goes to the screen as it is, and with all three slides
pan, by 64ths of a pixel with `fine`, and zoom with `resize`, by 64ths
with `fine` and `zoom`; with `background` the ground is the show's color. Without them slides are cut,
uncaptioned and still, on black, and NV12 is made packed pixels here.

Where the catalog has a grid and the driver serves `stack`, it opens on
the **slideshows screen**: the shows' covers, or a page of the grid, with a
gold box on one. Enter plays the show boxed, and Esc from it comes back.
Otherwise the selected show plays.

**Drawn by the player**, the screen is rows of four covers, in the catalog's
order until [another is chosen](#the-slideshows-screens-bar-heart-and-preview), each with its title over its darkened foot. Three rows fit. With
more, the top of the next row shows at the bottom edge, and a small gray
triangle there, or at the top edge, says there are more that way. Right from
a row's end goes on to the next row, and down from above an empty place goes
to the last show. The rows scroll by whole rows, so that the box's own is
whole: in a quarter of a second, easing in and out, by the display moving
what is painted. Moved on meanwhile, they go on from where they are at the
speed they have. They set off once every row on the way is painted, and a
key that would take the box more than three rows ahead of them is passed
over. Each frame of it is asked for with the one before still on its way,
as the display tells of one only two frames after it was asked for. Enter
waits for them to stop. `scroll: N frames in MS ms, the longest
gap MS ms` is said of each scroll. A row is painted in one buffer, as wide as the screen: those on the
screen first, with their titles alone if their covers are not read yet, and
then with their covers, and the next row each way is made ready before the
box comes to it. What a row was painted from is let go. Titles are in
bold letters from `font`, at the menu's size, left out while those are being
made, and in the player's own where there are none. A cover that cannot be
read leaves its place plain, and `no cover for TITLE: WHY` is said.

That page stays up while the show loads, until its first slide takes its
place in one step, cut to, whatever its transition. Once the box has
rested on a show for 300 ms, and the page is read, or every row near is
painted, the show's first
photograph is read, so that Enter then plays it at once; moved on before
that, the reading is given up. A show whose first photograph is not ready
250 ms after Enter has `Loading` laid over its picture until it is. Esc
meanwhile goes back to the page, as does a show that cannot be opened, or
none of whose slides can be shown, and `show refused: WHY` is said.

A slide cut to, with no clip, from one whose pan or zoom goes on to the
end of its time is joined to it: its first frame is shown where the next
of that would be, and it is as far into its own pan as that is past the
time, so a zoom goes on from one photograph to the next. So it is only if
its photograph has been read by then, and where the display serves
`stackdone`. A caption that is up stays up across the join if both slides
have it in the same place. Any other slide is asked for once the time of
the one before is up, two or three frames after it.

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
| Q, or F11 from the desktop | end | end | end |
| 1 | captions shown, or left out | the heart turned (so does F) | |
| 2 | slides shorter | the preview begun, or ended (so does P) | |
| 3 | slides longer | | |
| 0 | the settings menu, or none | | |

With the settings menu up, Up, Down, Left, Right, Enter and a remote's OK are
that menu's, and Esc or Back closes it. On the slideshows screen drawn by the
player, Up from the first row brings the bar, and then every key but Q is
the bar's.

The serial line takes the same as words, a line each: `next`, `prev`,
`pause`, `quit`, `up`, `down`, `left`, `right`, `enter`, `esc`,
`captions` (the key 1), `shorter` (2), `longer` (3), `settings` (0), which
opens the settings menu or closes it, and `reset`, everything as made; and
`transitions`, `length`, `pans`, `shuffle`, `repeat` and `readout`, each of
which takes that setting's next choice, the first after the last. On the
slideshows screen `favorite` is the key 1 and `preview` the key 2. The menu is Back to Raspberry Pi
OS, which asks the Pi's firmware to boot its other system once and restarts, or, from the desktop, Back to the
Desktop, which ends the player; Restart; and Power off. Where the driver
serves no `stack` there is no menu, and Esc ends the player.

A show plays as it was made until something is set (`settings.l0`). What is
set holds for every show:

| Setting | Choices |
|---|---|
| Captions | on, off |
| Slide time | as made, or 2, 3, 5, 7, 10, 15, 20, 30 or 45 seconds, 1, 2, 3, 5, 10, 15, 20, 30 or 45 minutes, or 1, 2, 3, 4, 6, 8, 12 or 24 hours, the same for every slide |
| Transitions | as made, cut, fade, push left, right, up or down, or push by turns, each slide another way |
| Transition length | as made, or 0.5, 1, 1.5, 2 or 3 seconds |
| Pans and zooms | as made, pans only, zooms only, or still, the fitted photograph in place of each that is left out |
| Shuffle | on, off |
| Repeat | as made, which is the show's `loop`, on, off |
| Readout | on, off |
| Everything as made | |

The key 0 lays the settings menu over the middle of the slide (`pick.l0`),
with a line for each setting and how it is. The show goes on beneath. Up and
Down go from line to line, and from the last to the first. Enter, or a
remote's OK, turns over a setting of two choices; of one of more it opens
the choices, eight at a time, and there takes the one it is on. Left and
Right take the choice before or after without opening them, and Left goes
back from them, as Esc or Back does, which otherwise closes the menu. Every
other key does what it does without the menu: a number its setting, and a
remote's Next and Previous another slide. The menu is gone as the show ends.

The keys 2 and 3, and Left and Right on that line, take the slide time's
next step down or up from how long the slide on the screen lasts. A slide
with a clip keeps its own time, and so does one shown until a key. A pan or
zoom is stretched with its slide, so that slides joined stay joined; one the
display could not show at that pace keeps its own. The slide on the screen
has its time left reckoned again, and is over at once if it has had it, but
not before its transition has ended; its pan goes on from where it is. The
captions' delay is as it was. Photographs take as long to read as they did,
so slides of 2 seconds may come late.

A transition is no longer than its slide, and a length set changes no slide
that is cut to. A fade or push set for a slide the show cuts to lasts 500 or
800 ms unless a length is set. Slides that are one long zoom are cut between
whatever is set, while that zoom is shown. A change to transitions, pans or
zooms is seen from the next slide: what is under way goes on as it began.
What is read ahead of a slide that pans is then given up and read again as
the other of its two photographs, if that is the one now to be shown, so the
slide may come late if it was nearly time for it. A caption that is up goes
at once, and comes back at once.

What was set by a key or a word is said on a short line over the slide,
`Captions off`, at the top of the screen for 2 s, unless the menu is up, and
always as `PLAYER set: ` on standard output (`toast.l0`). The line's two
buffers are made when a show first says something, and given back as the
show ends. Where they cannot be made, or the display has no room for the
line over the slide on the screen, it is left out and the show goes on;
where the driver serves no `stack` there is no line.

What is set is kept in the file the word `settings=` names, and in no show:
a line that says what it is, `showoff-settings 1`, and a line for each
setting, `slide-seconds 30`. The player reads it as it starts. A line it
does not understand changes nothing, and a file that is missing, longer than
4,096 bytes or something else leaves everything as made. It is written once
the menu is closed and nothing on the screen moves, with at least a second
of the slide left, or as the show ends: so what is set in a show of joined
zooms is written when that is paused or left, and power cut before then
loses it. It is written beside itself, as `.new`, and given the name once it
is whole. Where it cannot be written, that is said and the show goes on.
Without the word nothing is kept once the player ends.

Shuffled (`shuffle.l0`), a show has each slide once a round, in an order
made as shuffle is turned on, which begins with the slide on the screen and
is the same each round, so that the slide before is the one just seen. A
show begun while shuffle is on begins with its own first slide. Slides that
are one long zoom stay together and in order: each but the last has a
`steady` zoom that lasts as long as the slide, and the next is a steady zoom
cut to. What was read ahead is given up if it no longer comes next, so the
next slide may come late.

The readout, in the top right corner, has the board's temperature, in C and
F, how busy its CPUs were in the last second, all of them together, the
memory in use, and the frames the show has missed. It is read once a second
(`vitals.l0`). The temperature is the Pi 5's
firmware's. What cannot be had is left out, and a firmware that does not
answer is not asked again in that show. A frame is missed where a fade, a
push, a pan or a zoom had none to show at a refresh that it had moved by; a
clip's own are not counted.

The settings menu and the readout each have two buffers (`sheet.l0`), made when it is
first asked for and given back as the show ends. What changes is painted in
the one not shown, a line at each look, and then they change places, so that
a slide that moves is not kept waiting. Where the buffers cannot be made, or
the display has no room for them over the slide on the screen, they are left
out, the readout first, and the show goes on; where the driver serves no
`stack` there is neither.

The menu, the line under it that says why Back to Raspberry Pi OS was
refused, that short line, the settings menu, the readout and `Loading` are in Source Sans 3, smoothed, from strikes of
the font service's (`letters.l0`), painted in the screen's own pixels: the
menus, the line and the readout at a line height a 36th of its rows, 30 at 1080 and 60 at 2160, and
`Loading` at two thirds of that. The player asks `font` for them as it
starts, and again later if `font` was not there yet, and never waits for
them: the answer is taken when the slideshows screen
next waits for a message, a show is chosen there, the menu opens or a
setting is said, or, in a show played without that screen, when a slide takes the screen.
Until then, and for good if `font` is not running or refuses, they are in
the player's own letters, 5 by 7 squares made larger (`menutext.l0`), so
the menu, the way out, needs no other program; it is in those too if the
display refuses it smoothed. A show's captions are
pictures the show brings, and have nothing to do with either.

What it does it says on standard output, each line beginning `PLAYER `:
the slides as they are read and shown, how late, each fade's frames and
those missed, reckoned at 60 a second, and

- `refused: K of N, FILE: WHY` for a photograph that is not what its
  header says, or cannot be read: a CRC that is wrong, a file that ends
  early or has more after its pixels, a size larger than the screen. It is
  left out from then on, and the slide before stays up meanwhile;
- `caption left out:` and `pan left out:` the same way, the slide shown
  without; and `pan left out: the display refused K of N, FILE: WHY` for a
  pan or a zoom whose first screen the display refused, the slide before
  staying up while the fitted photograph is read;
- `slide left out: the display refused K of N, FILE: WHY` for a slide with
  no pan whose first screen it refused, left out from then on;
- `loading`, as that is laid over the page; and at a show's end `the first
  second, asked and shown apart:` and, for each screen of its first slide's
  first second, how long after the one before it was asked and how much
  further into the slide it is, in tenths of a ms, as `167/167`;
- `slide: K of N, FILE, for MS ms, joined, MS ms after the frame before` for
  a slide joined to the one before. Lines wait while slides are joined, as a
  pan would wait for the serial line, and past 4,000 characters are left out;
- `clip: K of N, FILE, begun MS ms into its slide`, and after it how many
  of its frames were shown, how many had no picture, and the longest time
  between two refreshes told; and `clip left out:`, with why;
- `result: PASS`, status 0; `result: FAIL`, 1, a start that failed
  included; `result: BLOCKED-SAFE`, 3, the driver having told no frame for
  2 s, the screen then left as it is.

### The slideshows screen's bar, heart and preview

These are on the screen drawn by the player, and not on one of pages.

**The bar** (`bar.l0`) lies over the top of the rows, dark and seen through:
`Sort by:` and the order in a box, a button with an arrow for which way
round, and `Category:` and the category in a box. Up from the first row
brings it, and the box round a cover is then gone; the box of the bar the
keys are on has a white edge. Left and Right go between the three. Enter, or
a remote's OK, turns the order round, or opens a box's list, where Up and
Down go round, Enter takes the line it is on, and Left, Esc or Back closes
it. With no list open, Down, Esc or Back puts the bar away. The rows change
beneath it at once, from the top, and the box is then on the first show. A
row whose shows are others keeps its former ones on the screen until its own
are painted, and Enter waits for that.

| Sort by | The shows | The other way round |
|---|---|---|
| Catalog order | as the catalog has them | the last first |
| Name | by title, capitals and small letters alike | Z first |
| Last played | the last played first, those never played at the end | those never played first |
| Most played | the most often first | the least often first |
| Favorites | the favorites first | the others first |

Shows that are alike are in the catalog's order either way round. By name a
show goes by its catalog's `title`, or its ID. The
categories are those the catalog's shows have, by name, after `All`, so each
has a show; where no show has any, the bar has no such box.

**The heart and the eye** (`marks.l0`) are in the top right corner of the
cover the box is on, and of no other: the heart an outline, or filled red
for a favorite; the eye only where the show has two small pictures or more.
A heart turned moves no show until the rows are next sorted.

**The preview** (`peek.l0`) shows the slides' small pictures in the cover's
place, each for a second, cut to, round and round: each is read while the
one before is up, so one that takes longer comes late. A slide with none is
passed over, and so is one that cannot be read; where none can, the preview
ends. It ends as the box moves, Enter plays the show, the menu or the bar
opens, or the key is pressed again. Meanwhile the show is not read ahead.

**What is kept** (`past.l0`), in the file the word `history=` names and in no
show: a line that says what it is, `showoff-history 1`; `sort last-played
back`, the order, and `back` if the other way round; `category NAME`; and for
each show that was played or is a favorite `show ID PLAYS LAST favorite`, LAST
being 1 for the first show played, higher for each after it, and 0 for none:
a board need not know the time. A show
counts as played a minute after Enter, loading and pauses included, and a
preview never does. The player reads the file as it starts. A line it does
not understand changes nothing, and neither does a file that is missing or
something else; one that is there and cannot be read, or is longer than 256
KB, is left alone, and nothing is kept until the player starts again. A show
no longer in the catalog keeps its line, and a category no show has is `All`.
It is written a second after a change, while nothing on the screen moves,
before a show plays, after one that counted, and as the player ends; beside
itself, as `.new`, and given the name once it is whole. Without the word it
all works and is forgotten.

Where a driver lists no `alpha` the heart, the eye and the see-through are
left out. Where the display refuses the rows with any of these over them,
that is said, and the rows go on with none of them until the player starts
again.

### Clips played

A clip plays where the driver lists `clip`, `yuv`, `stack`, `alpha` and
`stackdone`, as `hvs` does on a Pi 5 whose decoder came up. Elsewhere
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

[tools/mkshow](../tools/mkshow) makes it, for a screen of 1920×1080: three
shows, and a grid of them for the slideshows screen.

- `bars`, the one selected, is eight slides of color bars, one of a
  duration of 0, which waits for a key, and three damaged on purpose, a
  CRC, an end cut short and a byte too many, which are left out. The five
  others go round until Q. Their transitions are a cut, fades and a push,
  three have a caption, the one pushed in zooms for 6 s into a larger
  photograph, and the last pans for 6 s across another.
- `ramp` is one slide.
- `clips` is two photographs and three videos, whose clip is the pattern
  the decoder's tests use: one plays whole, under a caption, one is pushed
  in and cut, and one, its stream cut short, is left out.

### On a Raspberry Pi 5

A card that starts straight into the slideshows screen, from the top of
the project:

```
make pi5-card PI5_ETC=pi5/show PI5_ARGS=hdmi=boot
tools/mkshow build/pi5-show
```

`hdmi=boot` is there for a 4K monitor, on which L0S's own enlarging has yet
to be seen ([below](#on-a-4k-monitor)), and does no harm on another.

1. **Format a card** with a Master Boot Record and one FAT32 partition
   named `SHOW`, in capitals. This erases the card.
2. **Copy onto it** the files in `build/pi5-card`, not the folder, and
   beside them the folder `build/pi5-show/showoff`:

   ```
   SHOW/   l0.img  input.bin  config.txt  cmdline.txt
           bcm2712-rpi-5-b.dtb  bcm2712d0-rpi-5-b.dtb
           showoff/   catalog.json  shows/  assets/
   ```

3. **Connect the monitor to HDMI0**, the port beside the USB-C power, and
   turn it on before the board. Plug in a USB keyboard or a remote's
   receiver, which is all the player takes keys from here.
4. **Power it on.** The arrows move the gold box and Enter plays the show
   in it. The first slide of `bars` waits for Right. Space pauses, and Esc
   comes back to the slideshows screen ([the keys](#the-player)). Esc there
   opens the menu, to restart or power off.

**Another show**, ShowOff's or one's own, goes in place of the folder
`showoff`, with `catalog.json` directly in it.

**A Pi 5 that runs L0S from a system volume** needs no new card. With the
folder `showoff` on a volume named `SHOW`, `startup use slideshow` at its
shell plays it from the next boot on, and `startup revert` brings the
desktop back ([boot.md](boot.md#changing-what-starts)). On a 4K
monitor `hdmi=boot` leaves the enlarging to the monitor
([below](#on-a-4k-monitor)).

If the screen stays black, the serial line has the shell, and `dmesg`
there says what each driver found. Fades, captions, pans, zooms, clips and
the slideshows screen need the D0 stepping of the board's chip
([display.md](display.md#photographs-stacks-and-clips)).
[pi5.md](pi5.md#a-card-that-plays-a-slideshow) says what else the card
starts.

### On a 4K monitor

The driver sets the monitor's preferred size ([display.md](display.md)),
and a show plays on a screen of the size it was made for, or on one twice
as large each way where the display lists `enlarge`, as `hvs` does on D0.
So a show for 1920×1080, as the sample is, plays on a 4K monitor at
3840×2160, every pixel of it two each way, made larger by the display's
filter: its photographs, captions and clips and the slideshows screen. The
menu's and `Loading`'s text, smoothed, is made from the screen's own
pixels. The player works in the show's pixels throughout, and only what it
asks of the display is twice as large (`showoff.l0`'s `show_scale`). This
has not been seen on a board ([Limits](#limits)).

On any other size of screen, or a display without `enlarge`, nothing
plays; the player's line says `the show is for 1920x1080, the screen is
3840x2160`.

- **To leave the enlarging to the monitor**, boot with `hdmi=boot`, which keeps the firmware's
  1920×1080 and leaves the monitor to scale it up. `PI5_ARGS=hdmi=boot`
  builds a card so. On one already made, `cmdline.txt` on its boot
  partition is to say

  ```
  --l0-args hdmi=boot
  ```

  with any other arguments it had after it. The desktop booted from that
  partition is then 1920×1080 too, until the word is taken out.
- **To play with 4K's own detail**, leave `hdmi=boot` out, and make the
  show for 3840×2160: `screen` in `catalog.json`, and every photograph
  fitted to it. `mkshow` makes only 1920×1080.

### From the desktop

`showoff` looks for `compositor` as it starts, and where it is there asks
it for a full-screen window ([desktop.md](desktop.md)),
whose port serves the display protocol; its keys are then the window's,
and a close asked of it, as F11 does, is Q. Otherwise it waits for the
display's driver and asks `keyboard` for its keys. `stage.l0` is that
choice, and all else is the same on either. At its end the window is
closed, and the desktop is back. With another window full screen it ends
at once, saying so.

**Slideshow** ([user/apps/slideshow](../user/apps/slideshow/slideshow.l0),
`run open Slideshow`) is the app that starts it, with no word to type: it
plays the first show it finds on the mounted volumes, a volume having one
where `showoff/catalog.json` is a file on it, as `showoff /Volumes/LABEL/showoff serial=no`. It opens a window of its
own only to say that no volume has a show, that the player could not be
started, or that it failed, and what to type in Terminal to see why.

### On QEMU

`make showoff` boots the player on a screen of 1920×1080, in place of the
desktop ([demo/showoff/etc](../demo/showoff/etc/inittab)), with the sample
show on a FAT32 disk, `build/showoff.img`. It shows the photographs of
`bars` by cuts, and none of the rest ([Limits](#limits)): it is for trying
a change to the player with no board, not for seeing a show.
`tests/showoff.sh` ([testing.md](testing.md)) plays it.

## Limits

- **A show's first photograph is read again** each time the box comes back
  to it, and only one show's is kept.
- **A show that was cut off by the power** is not counted, however long it
  was up, and neither is one played without the slideshows screen, by
  `show=`, `browse=no` or from a screen that could not open.
- **The bar, the heart and the preview** have been seen on a Pi 5 at
  3840×2160 alone, and no emulator shows them.
- **The slideshows screen drawn by the player** has been seen on a Pi 5
  at 3840×2160 alone, with 13 shows, which scroll by one row; no emulator shows
  it. Its titles have only the
  characters 32 to 126. The cover of a show it goes back to, off the screen
  and then on it, is read again.
- **On QEMU slides are cut**, with no captions, pans, slideshows screen or
  menu, and on black whatever `background` says: `virtio-gpu` lists none
  of the abilities they need.
- **From a Pi 5's desktop** a show at 3840×2160 has played whole by the
  player's own report: fades, a push, a pan, a zoom, and clips of
  1920×1080 at 30 frames a second, no frame missed, System Monitor open
  behind it or not, and as smoothly as straight on `hvs` with no `wm`;
  and its menu's Back to the Desktop was seen to work. No emulator shows
  any of it, so no test but a board's sees a change break it.
- **Slideshow plays one volume's show**, the first it finds, and offers no
  other's. It says that a player failed, not why.
- **A screen the display refuses later in a slide ends the show**, once
  the last frame of a clip has been left out of it. Only a slide's first
  screen refused is gone on from.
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
- **A slide after one shorter than its own photograph takes to read comes
  late.** From a Pi 5's card, on four lines at 50 MHz, photographs of 1.0
  to 9.8 MB took 0.10 to 0.71 s; from a card that is read on one line at
  25 MHz the largest would take some 4 s
  ([storage.md](storage.md#limits)).
- **On QEMU a photograph of 1920×1080, 3 MB, takes some 2 s**, to read and
  to make packed pixels of. The player says how long each took, and how
  late a slide came.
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
- **Two sizes of screen.** A show for another size than the display's mode,
  or than half of it each way, is refused
  ([On a 4K monitor](#on-a-4k-monitor)).
- **No show has been enlarged on a board.** What the driver writes for
  one, and that the fullest of its screens fit the display's memories, is
  checked on the host alone; no emulator enlarges.
- **No show has been played with `hdmi=boot` on a 4K monitor**, and all
  of this has been seen on one Pi 5 alone.
- **Nothing tells of a volume mounted**, so the folder is looked for every
  100 ms.
