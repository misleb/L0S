# The display

The display layer: the protocol between the display driver and the compositor, `virtio-gpu` on QEMU and `hvs` on the Raspberry Pi 5. The compositor itself is in [desktop.md](desktop.md).

## The display protocol

**The display protocol** ([user/lib/proto/display.l0](../user/lib/proto/display.l0)) is
the whole contract between the compositor and the display hardware's
driver. It says nothing about virtio. A driver for other hardware, a
plain framebuffer say, serves the same requests as `display`, and `wm`
runs on it unchanged. Such a driver would compose the layers by copying
pixels, and draw the pointer as a top layer.

| Request | Does |
|---|---|
| `info` | `display W H cursor scale S`: the screen's size in its own pixels, `cursor` if the driver moves a pointer itself, and the desktop's scale, 1 or 2 (none means 1) |
| `buffer ID W H VA [N [S]]` | a buffer of W×H 4-byte pixels (b, g, r, and unused, or alpha for a cursor), at VA in the driver, shared there with `shm_share`, its rows S pixels apart (W if not given); N its pages, if more than S×H takes. The same pages may be given again under another ID at another size, as `wm` does to resize a window without sharing anything anew, and with the same S each row stays where it was |
| `forget ID` | the buffer dropped, and the driver's mapping of it given up with `shm_unmap` once no other buffer is in its pages; refused while it is on the screen or is the pointer's. A driver that answers a restack before the screen shows it (`hvs`) keeps the pages until no list it may still read names them |
| `layers ID X Y TOP ...` | the screen, bottom first: each buffer at X, Y, its rows read from row TOP on, as a ring. The bottom layer covers the screen. Only the bands of rows whose pixels changed are transferred and flushed; the first `layers` shows the whole screen |
| `damage ID X Y W H ...` | each rectangle of its buffer changed, one or more groups of five: shown wherever they are visible, all together, with boxes that overlap transferred and flushed as one |
| `shape ID TL TR BL BR` | the buffer's corners rounded, top left, top right, bottom left, bottom right, each radius from 0 (square) to half its width and height. virtio-gpu cannot blend, so it narrows the layer's rows within a corner, and `hvs` writes the alpha of the pixels there 0; either way the layer beneath shows there. A buffer is square when shared; if it is on the screen, the screen is rebuilt |
| `cursor ID HX HY` | the pointer's image, a 64×64 buffer, and its hot spot. The driver reads a buffer's pixels the first time `cursor` names it and keeps them, its **cursor set**, so naming it again switches the pointer for the cost of one command; a buffer of the set is not given again by `buffer` until it is forgotten, which gives up what the driver made of it. `cursor -1 0 0` is no pointer, its set and its place kept, until a `cursor` names a buffer again: what `wm` asks for a full-screen window |
| `move X Y` | the pointer's hot spot at X, Y |
| `frames PORT` | from now on, PORT told the display's notices: `frame N` after each frame that showed a change, N counting from 1, and `release ID` once buffer ID is no longer read, having left the stack |
| `capture ID X Y W H` | the screen's pixels in X Y W H, its own, as it shows them, copied into buffer ID, a buffer the driver has, from its top left, rows its stride apart: the layers bottom first, each row less what its corners cut, over black, as the screen composes them, read from their buffers' pages; the pointer, the device's own, left out. Refused for a rectangle off the screen or bigger than the buffer, and for a buffer in the layers. What `wm`'s `capture` and its frozen screen ask ([desktop.md](desktop.md)). `virtio-gpu`, in both modes, and `hvs` serve it alike, by `display_server.l0`'s `captured_into`; on the Pi 5 the HVS only reads the pages, so the CPU's view of them is what it shows, and the pixels a rounded layer's corners cut, whose alpha `hvs` writes 0, are the layer beneath's |

The reply is `ok`, `display W H cursor scale S` for `info`, or
`error: WHY`; a numbered stack's, below, is `stack N DONE`.

**The notices** are sent from the driver to each port `frames` named,
as notices are, a tag of three bytes and u32s, little-endian
(`l0s.l0`'s `shown_notice` and `release_notice`, read with
`display_frame_of` and `display_release_of`):

| Notice | Bytes | Says |
|---|---|---|
| `frame N` | `frm`, N | the Nth frame that showed a change is on the screen: what every `damage` and `layers` answered before it changed |
| `release ID` | `rel`, ID | buffer ID, which a `layers` took off the stack, is read no more: its pages may be painted again |

Both are sent before the reply to the request that caused them, so a
client that waits for the reply, as `wm` does, finds them waiting on
its port after it. `virtio-gpu` counts a frame for each `damage` and
each `layers`, once its commands are answered: its `RESOURCE_FLUSH`es
in 2D mode, or the flushes after its `SUBMIT_3D` in 3D mode. One whose
change shows nowhere, a window's damage under another window, counts
too, so that a client waiting for a frame is never left waiting for a
change of someone else's. It releases a buffer when the `layers` that
left it out is answered: in 2D mode the screen's backing no longer has
its rows, so no transfer reads it again, and in 3D mode no copy reads
its texture, which only a `damage` would bring up to date from its
pages. The driver counts the screen's own pixels; once `info` has
said the scale, the client side, `display.l0`, counts the desktop's, and
makes every place, rectangle, top row and radius the screen's on the way.
A buffer's ID is from 0 to 1,000,000.

### Placing, fading and scaling

A driver that can do more than `layers` says so in `info`, after the
scale: `hz MHZ`, the mode's rate in millihertz (59940 for 59.94 Hz, 0 if
it does not know it), then `can` and a word for each of these it does on
the hardware it runs on:

| Ability | What it stands for |
|---|---|
| `stack` | `stack` |
| `alpha` | an opacity in a stack other than 0 and 4095, and `premult` |
| `resize` | a layer of a stack whose part of its buffer is not the size it is shown at |
| `enlarge` | `resize` of any buffer's layer, packed, `premult` or in columns too, up to four times its part's size each way |
| `fine` | `stackfine` |
| `zoom` | `stackzoom` |
| `stackdone` | `stackdone`, and with `fine`, `stackfinedone`, and with `zoom`, `stackzoomdone` |
| `background` | `background` |
| `yuv` | `nv12` |
| `columns` | `nv12col` |
| `clip` | `clipopen`, `clipframe` and `clipclose` |

`display 1920 1080 scale 1 hz 59940 can stack alpha` is such a reply.
Every word after `can` is an ability, so a new one needs no new reading
(`abilities_of`, `can_do`), and `info_of` reads the reply as it reads the
shorter. A driver that lists none refuses these requests, as it does any
it does not know: `virtio-gpu` says `error: no request stack`, and of
`nv12`, whose last word is no number, `error: nv12's arguments must be
numbers`. A client asks only for what is listed.

| Request | Does |
|---|---|
| `stack ID X Y W H A SX SY SW SH ...` | the screen, bottom first, ten numbers a layer: the part SX SY SW SH of buffer ID, in its own pixels, shown in the screen's rectangle X Y W H, which may go past its edges, at opacity A, from 0, nothing shown, to 4095, the layer whole: A/4095 of it over the rest of what is beneath. A buffer left out is released, as from `layers`; one at opacity 0 is not. Refused, the screen unchanged, for an unknown buffer, an A outside 0 to 4095, an empty rectangle, a part outside its buffer, or what the driver cannot show: without `alpha` an A but 0 and 4095, without `resize` a part that is not W by H |
| `stackfine ID X Y W H A SX SY SW SH FX FY ...` | a `stack`, twelve numbers a layer: its part starts FX and FY 64ths of a pixel, 0 to 63, past SX SY, its pixels made between the buffer's by a filter, so that a slow move need not go by whole pixels. FX and FY of -1 -1 are a layer not filtered, as `stack` shows it. Refused as `stack` is, for any other FX or FY, and for a part that ends within a pixel its buffer does not have |
| `stackzoom ID X Y W H A SX SY SW SH FX FY FW FH ...` | a `stackfine`, fourteen numbers a layer: its part is FW and FH 64ths of a pixel, 0 to 63, larger than SW by SH, so that a zoom's size need not go by whole pixels either. A layer at -1 -1 has 0 and 0. Refused as `stackfine` is, for any other FW or FH, and without `resize` for one that is not 0 |
| `stackdone PORT ...`, `stackfinedone PORT ...`, `stackzoomdone PORT ...` | `stack`, `stackfine` and `stackzoom`, numbered: the reply is `stack N DONE`, N this screen's ticket, a u32 counting from 1, and DONE the last ticket finished before it. That it is accepted is not that it is shown, which PORT is told, below. One refused takes no ticket |
| `premult ID W H VA N S` | a buffer, as `buffer`'s, whose pixels' fourth bytes are their alpha, 0 to 255, and whose colors are already multiplied by it, as a caption is. A stack shows what is beneath through it, by its own alpha and by the layer's opacity both |
| `background R G B` | the color under every layer, each part 0 to 255 |
| `nv12 ID W H VA N YS CS COFF 709 full` | a buffer of a picture in YUV 4:2:0, by BT.709 with every byte's range, the only kind there is: W by H pixels, both even, in the N pages at VA. Its luma is a byte a pixel, rows YS bytes apart from the pages' start; its chroma a Cb and a Cr byte for each 2 by 2 pixels, rows CS bytes apart, CS even, from byte COFF. Refused for a side that is odd, a pitch under W, a COFF before YS × H, or chroma past the pages; the driver then gives up its mapping of them, unless another buffer is in them |
| `nv12col ID W H VA N YR CR COFF 709 full` | such a picture in columns 128 bytes wide, as the Pi 5's H.265 decoder writes a frame. A column holds the first 128 bytes of each row, one row after another, then the next column the next 128, W / 128 of them rounded up. A column of the luma has YR rows, H to 8,192, and its first starts the pages; one of the chroma has CR, H / 2 to 8,192, and its first starts at byte COFF, a multiple of 128. Refused for any other of these, or a side as in `nv12`, a COFF before the end of the luma's last column, or a last column of chroma past the pages; the pages then as `nv12`'s |
| `clipopen CLIP PORT RVA RLEN IVA IPAGES` | an H.265 clip opened: CLIP a number from 1 to 4294967295, which the client makes higher each time (the driver refuses one not above the client's last, as far as it still knows it: not once another client has opened a clip since); PORT for its notices; its record (`GL0WHVR1`), RLEN bytes, 192 to 4 MiB, at RVA, which the driver has copied by its reply; and its input area, IPAGES pages, 1 to 2048, at IVA, for its frames' bytes. Both places start at a page and are shared with the driver. Refused while a clip is not yet drained, while two closed ones are not done with or two of their pictures are live, for a record the decoder can't take, for a picture whose coefficients would need more than one buffer's 64 MiB, some 11 million pixels, for a shown window whose place or size is odd, and once the decoder was given up |
| `clipframe CLIP FRAME ID OFF` | frame FRAME of the clip's record, from 0, queued, its access unit at byte OFF of the input area, its picture to be buffer ID. The reply is `ok SERIAL`, which counts the clip's frames from 1, or `full`, to be asked again after a notice. FRAME is the one after the last queued, or a later one that starts afresh (an IDR). Refused for any other, for a frame the record has wrong, for bytes past the input area or over those of a frame not ended, and for an ID that is a buffer's or in use by a frame |
| `clipclose CLIP` | no more frames of the clip: those in neither of the decoder's phases are dropped, the others as they end, and so is a picture that waits to be shown. One on the screen stays, and may be shown again until a screen leaves it out |

A stack takes the place of the screen before it, whether `layers` or
another stack made that, as a `layers` after it takes its place. Its
buffers are then on the screen: none of them can be forgotten or captured
into. It counts as a frame as a `layers` does. The driver's wallpaper is
not put under it: what it leaves uncovered is the background, black until
one is asked.

A ticket is finished once its screen, or a later one of the same client's,
has been shown. The PORT its request named, and no other, is then told
`stk` and two u32s, the client's pid and the highest ticket finished,
every one before it finished too (`display_stack_done_of`). It says nothing of the buffers, which are still
the `release` notice's.

A clip's PORT is told `clp` and six u32s, the client's pid, CLIP, DONE,
FAILED, LIVE and STATE, whenever one of the last four has changed
(`display_clip_of`). Serials 1 to DONE have ended, decoded or not. Bit i
of FAILED says that serial DONE − i has no picture, and bit i of LIVE that
its picture may still be shown or read. STATE is 0 while the clip may have
frames in the decoder, 1 once it is closed and has none, and 2 if the
decoder stopped and was given up. Each notice says it all again, so only
the newest matters; one that finds the port full is sent again, as it then
is, at the next end of frame, and until it goes `clipframe` answers `full`
rather than push a frame untold of past the 32 bits. A frame's bytes are the client's again once
DONE has reached its serial, and its ID once it is not LIVE either. A
picture is shown as a layer of a stack, by its ID, at most one of the open
clip's and one of a closed clip's on a screen; showing one lets go of
those of its clip queued before it that are not on the screen, and a
screen that shows none of the open clip's, after one that did, of all.

On the client's side these are `display_stack`, of `Stacked` layers,
`display_stack_fine`, of `StackedFine` ones, which asks `stackzoom` only if
a part is larger by 64ths, `display_stack_numbered`,
`display_premult_at`, `display_background`, `display_nv12`,
`display_clipopen`, `display_clipframe` and `display_clipclose`. A stack's
places and sizes are made the screen's at the scale, as `layers`'s are;
the part of a buffer is in the buffer's own pixels and is left as it is.

**The first frame is the wallpaper.** As soon as its mode is set, a
driver registers `display`, so that a client finds it at once and its
first request waits on the port, and reads the wallpaper (`render.l0`'s
`wallpaper_load`: `/etc/wallpaper.qoi`, or at scale 2
`/etc/wallpaper2x.qoi`), draws it into pages of its own the screen's
size, centered and cut to fit on its corner's color, as `wm` draws its
desktop, and shows that buffer, ID 1,000,001, as the only layer. Every
`layers` puts it under the client's, so what they leave uncovered is
wallpaper, until a client's layer covers the whole screen, square: then
it leaves the stack for good, and its pages are given up. `wm`'s first
`layers` has its desktop, the same image, so the screen goes from the
driver's wallpaper to the desktop with nothing black between. A missing
or unreadable wallpaper is said once on standard error, and the first
frame is black. Neither waits for sound, nor sound for it
([Sound](sound.md)).

## virtio-gpu

**What virtio-gpu's 2D mode does for us.** Without virgl, virtio-gpu
neither blends nor blits. `virtio-gpu` uses the three things it does do,
so that the guest copies no pixels at all:

1. **The host composes the screen**, through scatter-gather backing. The
   screen's resource is backed (`RESOURCE_ATTACH_BACKING`) by a list of
   memory runs. The driver builds that list from the layers, row by row:
   each span of a screen row is a run of the pages of the topmost buffer
   covering it, read from its ring's row. Runs that meet in memory are
   merged. `TRANSFER_TO_HOST_2D` then copies straight out of the
   clients' buffers. Raising, moving or scrolling a window rebuilds the
   list, with `DETACH_BACKING` then `ATTACH_BACKING`.
2. **A hardware cursor**, on the cursor queue: `UPDATE_CURSOR` with a
   64×64 resource, then `MOVE_CURSOR` for each move. Moving the pointer
   costs one small command and no screen update. The cursor set is a
   resource for each buffer `cursor` has named, 4 to 15, so 12 at most,
   made, backed and transferred the first time `cursor` names it; after that `cursor` is one
   `UPDATE_CURSOR` and nothing on the control queue, and `forget`
   detaches and unreferences it.
3. **Damage-only updates**: a transfer and a flush of just the rectangle
   that changed.

So `vt` scrolls by changing its window's `top`, with no copying anywhere,
and draws only the new row.

**Commands in flight, waited for by the interrupt.** `virtio-gpu` binds
its virtio-mmio transport's interrupt (`irq_bind`, 48 plus the
transport) to a port of its own as it starts, and waits on it and
`display` as one set (`port_set`). A request's commands go into the
control queue as it is handled, each a chain of descriptors over its
place in the request pages and a response slot of its own, as many at
once as the ring's 64 descriptors and the 62 request pages have room for
(`flight.l0`): a long request, a backing of thousands of runs, waits for
the commands before it to free the pages it needs. The device is told
of them once the request is handled, or when the driver must wait for
room. The driver then takes the next request; its reply is sent once
every command made before it is answered, so replies keep their
requests' order, and one whose request made no command goes as soon as
those before it have. Each interrupt is acknowledged, the device's
status and then the kernel's, and the used ring read: the commands used
are retired in the order they were made, whatever order the device
used them in, and a command answered with other than it wants makes
its request's reply an error. The cursor queue's commands are put in
flight the same way, 16 at most, a `move`'s reply waiting for its
command to be used; a new cursor image waits for the control queue's
commands, which the cursor's update names, to be answered first. Before
the driver gives up pages of its own, the wallpaper's, every command in
flight is waited for. An interrupt for a command already seen used is
ended like any other, and a command the device never uses leaves the
driver waiting.

**virtio-gpu's 3D mode.** If the device offers `VIRTIO_GPU_F_VIRGL`, as
QEMU's `virtio-gpu-gl-device` does, the driver (`gl.l0`) composes the
screen on the host's GPU instead, with virgl but without a shader:

1. **Each buffer a client shares is a texture** (`RESOURCE_CREATE_3D`),
   backed by the client's own pages and filled by `TRANSFER_TO_HOST_3D`
   when it is shared. The host's copy of it changes only when a `damage`
   says so, so a client must damage what it paints, as every one does;
   `wm` damages the launcher's page once it has painted it.
2. **The screen is composed from copies** (`compose.l0`): the planner turns
   the layers, bottom first, into `RESOURCE_COPY_REGION` commands, which a
   `SUBMIT_3D` carries to the GPU, 128 to a request. A ring's wrap is two
   copies; a corner a layer cuts is rows copied shorter, so what it looks
   like is what 2D mode shows, pixel for pixel. What no layer covers is
   copied from a black texture of 64 rows. `layers` composes all of the
   screen, a `damage` only the boxes it shows in, and each box is flushed.
3. **The cursor is as in 2D mode.**

A restack of a window drag takes about 8 ms there, against about 20 ms in
2D mode, both under `egl-headless`. If the device offers no virgl, or gives
no context, the driver is the 2D one. Nothing is blended or drawn by the
GPU: it only copies.

## The display layer

Two Wayland-style changes to the display layer (`user/lib/proto/display.l0`,
`user/sbin/virtio-gpu/virtio-gpu.l0`) came with the toolkit:

- **Shaped layers** (`shape ID TL TR BL BR`), like an opaque region. The
  driver narrows a layer's runs on its corner rows, so a window's 12 px
  corners show what's beneath with no blending. `wm` shapes every window,
  and its hit test (`render.l0`'s `corner_cut`, as the driver cuts) lets a press in
  a cut corner fall through.
- **Batched damage and minimal restacks.** One `damage` takes many rects,
  like `wl_surface.commit`, in the display protocol and the compositor's.
  A `layers` change flushes only the bands of rows that changed, and the
  driver builds again only the rows of the layers that changed.
  `ui_present` sends its boxes in one request.

Since then: **client-side decorations**, `wm`'s `csd` request and its
`move ID` (`xdg_toplevel.move`), so a program draws its own header bars
(`ui_open_csd`, `UiCsdBar`), as Files does; such a window has no chrome
of `wm`'s, so it costs no layer or region of its own beyond its content.

## The display on the Raspberry Pi 5

On the Pi 5 the display protocol is served by `hvs` (`user/sbin/hvs/`),
to `wm` for the desktop or straight to `showoff` for a slideshow. It has
shown the desktop on HDMI0 at 1920×1080, and at 3840×2160 and 60 Hz at
scale 2 on a 4K monitor, the mode set by `hvs` itself, steady with five
windows (below). What it serves of photographs, stacks and clips is
[further down](#photographs-stacks-and-clips). L0 gives the HVS
(0x107C580000), `iommu4` and `iommuc` as regions there (L0 roadmap 0105).
On QEMU it gets none, and says "no HVS on the board" and exits 0.
`pi5/etc/inittab` starts it, with `dev /sbin/hvs`. Before the guard,
the clocks and the IOMMU's setup below, loading it crashed the board, so
`make pi5-shell` still leaves it out (`PI5_SHELL_NO`).

The board's checks found what the driver must guard against:

- **The HVS answers only after a boot with a monitor on HDMI0.** With no
  monitor it is unclocked, and its first read hangs the board silently,
  with no fault and no reset. So before any HVS read, `hvs` asks the
  firmware how many displays it brought up (`GET_NUM_DISPLAYS`, in
  `fw.l0`). If there are none it says "no monitor on HDMI0 at boot; the
  HVS is unclocked" and exits 0.
- **The board's HVS is a D0**: `SCALER6_VERSION` reads 0x00002454.
- **Its clocks are the firmware's.** After it tells the firmware the
  display is its own (`NOTIFY_DISPLAY_DONE`), `hvs` makes sure the
  firmware's CORE (4) and DISP (16) clocks are on, and sets either to
  its highest rate if it reads 0, as Linux's `vc4_hvs_bind` does with
  `clk_prepare_enable`.

It is brought up a stage at a time, by its argument (`start /sbin/hvs
STAGE` in the inittab). Each stage does all of the one before it, then
exits:

| Stage | What it does |
|---|---|
| `hvs mode` | an experiment beside the others: asks the firmware for the monitor's preferred mode (below) and says what the firmware and channel 0's `CTRL0` say after, then exits |
| `hvs hdmi` | beside the others, and beside the `hvs` that serves, opening no HVS region: M2MC and PIXEL_BVB turned on if the firmware left them off, then reads only HDMI0's regions: the HDMI core's, DVP's, PHY's, rate manager's and CSC's registers, the HD block's, pixel valve 0's and DDC0's, and says the mode the core and the pixel valve give |
| `hvs eof` | beside the others, writing no HVS register, so it runs while `hvs` serves (`run hvs eof`): if the firmware brought a display up, opens the display's interrupt controller and binds its interrupt, 129 (below), saying if the board gives neither; masks and clears every line, unmasks channel 0's, counts its ends of frame for two seconds, clearing the line before each `irq_ack`, and puts the mask back. It says the count, the rate and channel 0's `STATUS` frame count before and after |
| `hvs watch [SECONDS]` | beside the others, reading only, so it runs while `hvs` serves (`run hvs watch 60 &`; 30 s by default; where `/` is a volume, only as a line of `/etc/system`, as the kernel then lets a program drive devices only if `boot` starts it): if the firmware brought a display up, samples channel 0's `STATUS` and `DL` as fast as it can (`watch.l0`) and says each frame over 25 ms even less the longest time between two of its samples: when it began, how long it took, the frames `STATUS` counted, the lines its `YLINE` went through, its modes, and the registers before and after; and, while one goes on past 25 ms, what the HVS says of itself (on D0 `CONTROL`, its fetchers' status, `HANDLE_ERROR`, `DL_STATUS` and channel 0's run, QoS and profile words, all in Linux's dump of it). At its end, the frames counted and the longest |
| `hvs probe` | reads only: the firmware's displays, the monitor's EDID (and its bytes) and both clocks; the HVS's version and channel 0's `CTRL0`, `CTRL1`, `BGND`, `LPTRS`, `STATUS` and `DL`; the firmware's list, from `DL.LACT` to its end; and `iommu4`'s and `iommuc`'s registers; and what the firmware's display tags answer (`FRAMEBUFFER_GET_*`, `GET_DISPLAY_SETTINGS`, `GET_DISPLAY_TIMING`, `GET_DISPLAY_CFG`), raw. Then it releases the display and reads the clocks again, touching the HVS no more |
| `hvs list` | releases the display, makes sure of the clocks, sets the background to black, and moves channel 0 to an empty list of its own. Then it says the channel's status and list |
| `hvs iommu` | then sets up `iommu4` as `bcm2712_iommu_init` does, and says its registers |
| `hvs` | all that, then serves `display` |

Every step that could hang says so (`hvs: writing iommu4 CTRL off, ...`)
before it runs. The kernel writes that line to the UART before the call
returns, so the last line before a hang names the access. In the full
driver those lines are debug, kept for `dmesg` but not printed.

It is virtio-gpu's 2D mode done by the BCM2712's HVS, the Hardware Video
Scaler (SCALER6), so no pixel is copied:

1. **The mode is the monitor's.** The firmware brings HDMI0 up, always
   at 1920×1080, whatever the monitor and `config.txt` say, and leaves
   the HVS scanning channel 0. `hvs` reads the monitor's EDID from the
   firmware (`GET_EDID_BLOCK_DISPLAY` for display 2, HDMI0, in
   `sys/monitor.l0`; `edid.l0` reads its modes) and says its name, preferred mode, whether it offers
   3840×2160 and at what rates, and its fastest TMDS. Then it sets HDMI0
   to the preferred mode itself, through the regions L0 gives for
   HDMI0's controller, PHY, pixel valve and DDC (L0 roadmap 0120, asked
   for in [probes/display](../probes/display/REQUEST-pi5-hdmi-mode.md)),
   in Linux `vc4`'s order but changing only what the mode decides
   (`modeset.l0`): the pixel valve stopped, the HVS channel's size, the
   PHY's PLL for the TMDS rate, the HDMI core's and the pixel valve's
   timings, the pixel valve started and the HDMI FIFO recentred; past
   340 MHz, the monitor told over DDC (SCDC, I2C address 0x54) to expect
   scrambling and the core's scrambler on. The rest stays as the
   firmware left it, as `hvs hdmi` read it: the pixel valve at two
   pixels a clock, the CSC, and the clocks, M2MC at 648 MHz and
   PIXEL_BVB at 324 MHz, past what 4K at 60 Hz needs. A card boot has
   found the firmware set HDMI0 up for 1920x1080 in full but left those
   two clocks off, and DISP; `hvs` then asks the firmware to turn them
   on at those rates (`hdmi_clocks_ready`) before it touches HDMI0, and
   sets the mode as above, which on the board gave 4K at 60 Hz. With no
   mode to set, as where the monitor prefers the one the firmware gave
   it, `hvs` turns them on all the same before it serves, for the sound
   ([sound.md](sound.md#sound-on-the-raspberry-pi-5)). The boot
   argument `hdmi=boot` keeps the firmware's mode, and `hdmi=30` asks
   for the preferred size at 30 Hz, if the EDID has a timing of it.
   Without HDMI0's regions, as under an older L0, `hvs` keeps the
   firmware's mode unless `hdmi=` asks, and then asks the firmware with
   firmware KMS's `SET_TIMING`, which it never marks answered but obeys;
   but the firmware then keeps the channel (item 3), so past a few
   windows the pointer flickers. `hvs` never resets the HVS, and only
   sets the channel's background to black.
2. **A list of planes.** Each layer is one plane, fetched unscaled from
   the client's pages (`plane.l0`). A ring read from a row other than
   its first is two planes, one each side of the wrap, and a layer
   hidden whole by those above is none. A plane partly off the screen is
   cut, and the cut moves into its address (`pieces.l0`).
3. **Two lists.** A list is written into the half of the list memory
   the channel isn't fetching (words 32 to 2063, or 2064 to 4095), and
   the channel's `LPTRS` pointed at it, which the channel takes from its
   next frame, as `DL` then shows (`frames.l0`): `hvs` binds channel 0's
   end of frame (below) to a port of its own as it starts serving, waits
   on it and its `display` port as one set, and counts each frame.
   **A restack is answered at once** (`pending.l0`): `layers`, `move`,
   `shape`, `cursor`, and a `buffer` given again under an id the screen
   shows, are planned as they come (their planes, their line memory,
   their corners; a screen that cannot be one list is refused then), and
   their list is written and pointed at now if the last list pointed at
   has been taken (`DL` names it, read as the request comes). If it has
   not, the screen asked is kept, over any kept before, and written at
   the end of frame that shows that one taken, after which `DL` is read,
   polling 2 ms more. So a list is never written into a half the channel
   fetches or may fetch next, at most one list a frame is pointed at,
   requests that come between are coalesced into the latest, and that
   one is the screen shown once frames go by. A list pointed at and not
   taken by an end of frame within 50 ms (an alarm on the same port
   wakes `hvs` for it) is said once and `DL` read once more; if it was
   not taken, the firmware is taken to keep the channel. On a board
   that gives no end-of-frame interrupt, and once the firmware keeps
   the channel, each restack is still written and waited for as it
   comes, its reply sent after: `DL` polled a millisecond apart for up
   to 50 ms, or the firmware's lists written below. After a
   `SET_TIMING`, though, the firmware keeps the channel:
   whatever `LPTRS` is given, from the next frame it is back at one of
   the firmware's two lists, words 32 and 672, between which it flips
   every frame or so, without rewriting them, whether it was told the
   display was the driver's before or after. So once a switch is not
   taken, `hvs` writes each list over the firmware's two instead
   (`fallback.l0`), the one the channel is not fetching first, and the
   other only once the channel is seen on the first: a list rewritten
   while the HVS reads it shows half of each, and its planes' UPM
   garbled, as white columns. If it is not seen there, every list, its
   pages and the screen wanted are kept, nothing is released or given up,
   and the screen is written again each second until it is. Either way the
   new list's planes take line memory (UPM) clear of every list that may
   still be read (`units.l0`), which can be more than one while the
   channel is not seen to take a list: a plane still there as wide keeps
   its units and handle, and any other takes free ones, out of all 1,024
   units and 32 handles. Two such lists may share an allocation only if it
   is the same one, the same units and handle, and in the line buffer
   (LBM), which photographs take, the same layer's. A layer new to the
   line buffer is given units at the outer end of the smallest free piece
   that holds it (`lbm_free_at`), so that what is free stays in large
   pieces: photographs shown in turn, each beside the one before alone,
   always fit while each takes at most half of it, 512 units.
   **Forgotten pages wait for the lists.** As a restack's reply no
   longer means the list before it is no longer read, a `forget` (or a
   buffer given again under its id in other pages, or the wallpaper
   leaving the stack) drops the buffer from what `hvs` answers from at
   once, but unmaps its pages from the aperture and gives them up only
   once no list names them that the channel fetches, is pointed at, or
   is wanted next, nor the list it fetched before the one it fetches,
   until that one is shown: at once if none does, else at the end of
   the frame that shows a list leaving them out. A buffer given again
   in those pages meanwhile keeps them.
4. **The IOMMU.** A plane reads one run of addresses, and a client's
   pages are scattered. So each buffer's pages are mapped one after
   another in a 512 MB aperture of `iommu4` at 40 GB (`iommu.l0`).
   Memory below the aperture passes through as it is. The tables are 129
   of the driver's DMA pages, cleaned with `dma_sync` before the IOMMU
   reads them, and a 130th, zeroed, is the default page `ILLEGAL_ADR`
   sends unmapped addresses to. The registers are written in
   `bcm2712_iommu_init`'s order: `CTRL` off with its sticky bits and TLB
   cleared, `MISC` two-level, `ADDR_CAP`, `BYPASS_START` 0,
   `BYPASS_END`, `PT_PA_BASE`, `ILLEGAL_ADR`, the cache flushed, then
   `CTRL` on. The channel is on the driver's own empty list by then, so
   no plane is fetched while the IOMMU changes. A buffer given again in
   the same pages, as a window resized in its room is, keeps its place.
5. **Damage is a cache clean.** The HVS reads every pixel every frame, but
   the Pi's DMA does not see the CPU's caches. So `damage` only cleans the
   pages of the damaged rows, and `buffer` cleans all of a new buffer's.
6. **The pointer is a plane on top** with its pixels' own alpha. A move
   writes the list again, and so does `cursor`, which only points the
   plane at another buffer: every buffer is already the cursor set
   there. A buffer's pages are cleaned when `cursor` names it, as when
   it is given; before, a pointer painted again into the same buffer
   showed torn, old rows beside new, until the caches wrote back.

7. **Rounded corners are alpha.** Cutting them a row at a time would
   cost a plane per row of each corner, and the HVS has 32 handles (see
   [Limits](#limits)), so a layer whose buffer `shape` rounded is a
   plane with its pixels' own alpha, as the pointer is. The toolkit
   writes every pixel opaque, its fourth byte 0xff (`render.l0`'s
   `canvas_opaque`), and the driver writes that byte 0 in the pixels its
   corners cut, the same ones virtio-gpu leaves out (`corner_cut`;
   `corners.l0`): again after a `damage` that drew over them, before the
   rows are cleaned, and back to 0xff where a new `TOP` or shape no
   longer cuts. A rounded layer still hides what is under it between its
   corners, and is still cut to what shows of it.
8. **The first frame is the wallpaper**, as in the protocol above: once
   the channel is on the driver's list and the IOMMU is on, `hvs`
   registers `display`, draws the wallpaper into `shm_alloc`'s pages of
   its own, the screen's size (8 MB at 1920×1080, 33 MB at 3840×2160),
   through a region it closes at once, so that it keeps none of the 64
   open, and maps them in the aperture as a client's buffer is, cleaned
   out of the caches. That buffer is one plane, under every client's
   layers, over its bottom left corner's color, the background until a
   client asks for one, until a client's layer covers the screen or a
   stack is shown (`wallpaper.l0`). With no `/etc/wallpaper.qoi`, as on a
   slideshow's card, that is said once and the screen is black. Then it
   leaves the screen, and its pages are given up as a forgotten buffer's
   are (item 3): once the list without it is shown, its place in the
   aperture cleared and its pages unmapped. Seen on a Pi 5, before the
   desktop.

**The end of frame.** `hvs` takes channel 0's to point the channel at
the next list (above, Two lists). What is known of it, from Raspberry Pi's Linux
(rpi-6.12.y: `bcm2712.dtsi`, `vc4_hvs.c`, `irq-brcmstb-l2.c`) and,
where it says so, the board:

- The SCALER6 HVS has no interrupt enable or status of its own for a
  channel's end of frame: `vc4_hvs.c` enables and disables the line at
  the display's interrupt controller, `disp_intr`
  (`interrupt-controller@7c502000`, 0x30 bytes, `brcm,bcm2711-l2-intc`,
  on a page of its own beside `mop` and `moplet`).
- Channel 0's end of frame is that controller's line 2 (`ch0-eof`),
  channel 1's line 9, channel 2's line 16. Its registers, level
  triggered: the lines raised at 0x00, a write of 1s clearing them at
  0x08, the mask at 0x0C, a write of 1s masking at 0x10 and one of 1s
  unmasking at 0x14.
- The controller raises GIC SPI 97, the GIC's ID 129, at the GIC-400.
- L0 gives both since its roadmap 0127
  ([probes/display/REQUEST-pi5-hvs-eof.md](../probes/display/REQUEST-pi5-hvs-eof.md)),
  the controller as a region and 129 as a level interrupt, setting
  neither up.
- **Seen** on a Pi 5 at 3840×2160 at 60 Hz, the desktop up (`run hvs
  eof`): the firmware leaves every line unmasked (mask 0). Two seconds
  took 121 interrupts, 120 of them with line 2 raised, 59.9 Hz, and
  `STATUS`'s 6-bit frame count went from 14 to 6, 120 frames on.
- **Seen** with `hvs` serving on it: the wallpaper, and windows opened
  and stacked, every switch taken by an end of frame, none said to have
  waited 50 ms.
- A process that enabled 129 and left a line unmasked as it exited hung
  a Pi 5: the stage now masks every line as it ends, and the kernel
  holds an interrupt nobody binds taken (syscalls.md).

**Which frame showed what** (`shown.l0`). `hvs` counts every frame:
at each end of frame it reads channel 0's `STATUS` and carries its
count on by the 6-bit frame count's step, so the frames that pass while
it serves a request, its interrupt taken and not yet acked, count too
(up to 62 at once). That count goes on about 0.1 ms after a frame ends,
so `STATUS`'s `MODE` is read with it (`dated.l0`): the frame counted has
ended only while `MODE` is 3, and runs while it is 2, and a list seen
taken once the next frame runs is noted in the frame that shows it.
Each change is noted with a number and the frame it is shown by: a list
switched, once `DL` shows it taken, at the end of the frame after the
count then (`STATUS`'s, as the request comes, so an end of frame not yet
taken counts); a `damage`'s clean, a frame later still, as the frame
being fetched may have read some rows before. At each end of
frame the changes due are marked shown, and `hvs` keeps the latest
shown. Every 600th frame it says the count and the changes at the debug
level (`hvs: frame 1200: changes shown to 189 of 189, 0 pending`),
and any gap of over 100 ms between ends of frame it took (`hvs: no end
of frame taken for 714 ms, frames 19310 to 19311`), as more than 62
frames in one would go uncounted.
**Seen** on a Pi 5 at 3840×2160 at 60 Hz: frames 600, 1200 and 1800
said 10.000 s apart, every change shown, none left pending.

**Frames and releases** (the protocol's `frames`). `hvs` keeps the ports `frames` names (`frames.l0`), and at
each end of frame that shows a change, by the bookkeeping above
(`shown.l0`'s `changes_shown`), tells them first a `release` of each
buffer the lists it shows left out, then `frame N`, N counting the
frames that showed a change from 1. A release is told once nothing reads
the pages the buffer was shown over, under any ID (`owed.l0`): those a
list leaves unread are told at the end of the frame that shows it, once
the list before it is read no more, as the HVS reads every pixel of a
buffer it shows every frame. Two IDs over the same pages are released
together; an ID shown again before its release was told is not released
for the screen it left; and a buffer of a screen coalesced away before it
was written is released as soon as nothing reads its pages. A `damage` is a
frame two ends of frame on, as its clean is shown; a pointer's move,
which writes the list again, is one too. Unlike `virtio-gpu`'s, these
notices come after the reply, at the end of the frame. Where the board
gives no end of frame, and `hvs` polls, it tells a frame as each change
is made and a release as its list is taken.
**Seen** on a Pi 5 at 1920×1080 with five windows: each window's
buffer swapped and its frames told (`run windows`), the toolkit's
slowest presents 6.5 to 13 ms, none over 100 ms, nothing torn or
garbled, no fallback; at 3840×2160 the presents as short, the desktop
slowed by the HVS's stalls (Limits) and by painting at scale 2.

**The first runs** go one boot a stage, `probe`, `list`, `iommu` and
then the whole driver, each with `tools/pi5-boot --until 'l0s>'` and its
log kept from `build/pi5-serial.log`. They should check these on the
serial line and `dmesg`, against Linux's view of the same board. None
of them could be confirmed from Linux's source:

- `probe`, **seen**: the release gates no clock. DISP is on at 648 MHz
  before and after it. CORE reads "off" at 500 MHz throughout, and still
  does after `SET_CLOCK_STATE` on, while the HVS answers, so that bit
  says nothing of CORE's gate
- `probe`, **seen**: channel 0 is enabled at 1920×1080 and running
  (`STATUS.MODE` 2), with `BGENB` already set. The firmware's list is at
  word 32: one 4-word plane that reads no memory, then the end.
  `iommu4` is off (`CTRL` 0, `ADDR_CAP` and `BYPASS_END` 0xfff and not
  enabled, `MISC` 0x80003ffc with `SINGLE_TABLE` set), so nothing the
  firmware left fetches through it. `DEBUG_INFO` is 0x20804774, so
  `BYPASS_END` counts in 256 MB units
- the D0 layout `SCALER6_VERSION` picks: **seen** right for channel 0's
  `CTRL0`, `LPTRS`, `STATUS` and `DL`
- `list`, **seen**: `LPTRS.HEADE` is taken, so `DL.LACT` comes to word
  2064, and the screen goes black with the board alive
- `iommu`, **seen**: each write lands as written (`CTRL` 0x04090803,
  `ADDR_CAP` 0x800000a1, `BYPASS_END` 0x800000a0, `MISC` 0x00003ffc,
  `ILLEGAL_ADR` the default page). The TLB clears and the cache flushes
  within their polls, and the channel runs on under it
- the whole driver, **seen**: `wm`'s desktop shows on HDMI0, its planes
  fetched through the aperture in the D0's words, and `gem` and DHCP
  work beside it. Still open: a USB keyboard on `xhci 1`'s port 1 fails
  to be given an address (`address device failed: 4`) in that boot
- `SCALER6_UBM_SIZE` and `CXM_SIZE`: the driver takes 1,024 units of UPM
  (256 KB) and 4,096 words of list memory
- that a plane's UPM can be sized by its width rather than its buffer's
  stride
- the pointer's alpha: not premultiplied, as the toolkit paints it
- that the 9th word of a plane, which CTL0's NEXT counts, is skipped

### Photographs, stacks and clips

`hvs` serves everything in [the protocol](#the-display-protocol), and so
what a slideshow needs: `showoff` asks it through `wm`, or straight, on a
card that starts it in place of the desktop
([pi5/show](../pi5/show/inittab),
[pi5.md](pi5.md#a-card-that-plays-a-slideshow)). What is its own of each
request:

| Request | In `hvs` |
|---|---|
| `info` | `display W H cursor scale S hz 0 can stack alpha fine resize zoom stackdone yuv columns background enlarge clip` on D0: the mode's rate not known, `stackdone` only where the driver has ends of frame to tell a ticket at, and `clip` only there too, where the board's H.265 decoder came up ([pi5.md](pi5.md#the-hevc-decoder)). On C0 no `can`, and none of them is served |
| `nv12` | a photograph's planes fetched as they are, on D0 |
| `nv12col` | the same, on D0, in `layers` and `stack`. A stack's layer of one that starts at an FX and FY but -1 -1 is refused: `this display does not filter an nv12col buffer` |
| `stack`, `stackfine`, `stackzoom` | on D0. Any buffer's layer can be another size than its part, from 2/3 to four times it each way; any other scale is refused. Only an `nv12` buffer's can start or end within a pixel: any other's at an FX and FY but -1 -1 is refused |
| `premult` | on D0; shown by `layers`, such a buffer is as any other, its alpha not read |
| `stackdone`, `stackfinedone`, `stackzoomdone` | on D0, one client at a time: while one waits for a ticket, another's screen is refused, `another numbered stack is on its way`, and so is its own to be told on another port. Its own `layers` or `stack` finishes its tickets |
| `background` | written at the next end of frame, the latest asked by then, and told as a frame |
| `clipopen`, `clipframe`, `clipclose` | where `clip` is listed, one clip open at a time, below. The record's pages are given back with the reply, as are the input area's if the clip is refused, else before the notice that the clip has STATE 1 or 2 |
| `cursor`, `move` | over `layers` and stacks alike. The image is a buffer given with `buffer`: a `premult` one is refused, and an `nv12` one |
| `shape` | of a buffer given with `buffer` alone. In a stack a rounded buffer shows what is beneath its corners |
| `capture` | while the screen is `layers`; refused over a stack, `a stack cannot be captured`, and over layers with an `nv12` buffer among them, whose pixels the copy cannot make |

How it plans them, and what a client can see of it:

- **A stack is shown whole or refused**, with why: too many layers for
  the 32 handles of line memory (UPM), rows too wide for its 1,024 units,
  or photographs and scaled layers too wide for the line buffer (LBM),
  1,024 units of which 1,920 pixels of NV12 take 120, and as many packed
  ones made larger 180, or 240 with alpha. Of `layers` what does not fit is left
  out ([Limits](#limits)), the pointer never; where nothing would be left
  the request is refused and the screen before stays.
- **A stack leaves the pointer room to move**: while there is a pointer, a
  stack that leaves no line memory for two more planes 64 pixels wide is
  refused, `the screen's layers leave the pointer no line memory to move
  in`, and so is a pointer coming over such a stack. A move plans the whole
  screen again, and has that room, so it is not refused; but over the
  firmware's lists, not yet seen taken, it can be, and the pointer then
  stays where it was.
- **What a stack wholly hides is not fetched**: a layer at opacity 4,095
  of a buffer neither premultiplied nor rounded hides what is beneath it.
  A layer partly hidden is fetched whole on a screen less than 2560 wide;
  on a wider one it is cut to what shows, as `layers`'s are, a
  photograph to one rectangle and any other to four at most, unless it is
  scaled or filtered. If the cut screen does not fit, or takes more than
  half of the UPM, the whole one is shown where it fits. A layer at
  opacity 0 is not fetched either, and both are held as any on the screen
  (`stack.l0`).
- **A ticket is told at the end of the frame that shows its list**
  (`tickets.l0`), after that frame's own notice. A list carries the last
  ticket given as it is written, so a screen never written is finished
  with the next that is shown; a screen planned again as it was, for a
  buffer given again, has the ticket it had. If the client's port is full
  the notice is tried again at the next end of frame.
- **A client's exit gives up what it shared.** Each client that gives a
  buffer is watched (`proc_watch`). When it exits its layers leave the
  screen, the rest staying as they were, or the background alone if what
  is left cannot be shown; its tickets are done with, and told no one; and its pages are given up once no list reads
  them. A buffer of a client that cannot be watched is refused.
- **A buffer refused gives its pages back** if no other buffer has any of
  them and no list may read them, and the error then ends `; the pages
  were given back`: they are no longer mapped in the driver. The tables of
  its IOMMUs and its clips' pages are never given back, though a client
  names them, and are refused as a buffer's. A buffer is
  refused too if its pages cannot be cleaned out of the caches.

**Its clips.** `hvs` holds the decoder itself, so one program knows
both who writes a picture and who reads it, and the HVS fetches each where
the decoder wrote it. Which frame may be queued, what is decoded next and
who holds each picture is `hevc_clip.l0`'s and the libraries' under it;
`clips.l0` does what they ask.

- **What the decoder reads is the driver's own copy.** The record is
  copied before any of it is checked, and a frame's slice as its first
  phase starts, so nothing a client writes later reaches the decoder.
- **There is one pool of memory** (`clip_pool.l0`), taken as the first
  clip opens, 85 MB: ten pictures, and three sets of a slice, its commands
  and the two work buffers. Each has room for 1920 by 1080, either way up,
  so clips of any size to that share it. A larger clip has a larger pool
  taken in its place, once no picture of the clips before it is held;
  until then it is refused. If the decoder's IOMMU does not take its
  tables again, the pages are kept for good, and every later clip is
  refused.
- **A picture is a layer of a stack** (`clip_shown.l0`), as an `nv12col`
  buffer is, scaled as one and by whole pixels. Its pixels are those of
  the clip's shown window: a part is counted from the window's corner and
  refused past its edges. `layers` does not show one.
- **A picture is the HVS's** from when a screen that names it is accepted
  until no list that may still be read does, two ends of frame after a
  screen without it as a rule. No `release` is told of it: LIVE says so.
- **A client's exit** takes its pictures off the screen and closes its
  clip.
- **A phase that has not ended in 100 ms**, though the driver looked for
  its end again, ends the decoder's use until the board restarts: the clip
  has STATE 2, and every later one is refused.

**Its planes.** A photograph of 4-byte pixels is a plane as a window is.
An NV12 one is `nv12.l0`'s: its luma and its chroma each fetched from
where the part shown starts (`yuv.l0`), 20 words. One in columns is the same 20
words but for CTL0's `ADDR_MODE`, 1, and the last pointer word of each
plane, which has the rows in a column, bits 15 to 0, and how many fetches
of 32 bytes a row of the part shown takes, less one, bits 26 to 16. Its
line memory is sized for its width rounded up to 128, and damage to its
rows cleans them in each column. A stack's opacity is the
plane's own alpha, 0 to 4,095: `look.l0` gives it to a packed plane, with
pixels whose alpha is none, theirs, or, as a `premult` buffer's, multiplied
in already, on C0 and D0. One that starts within a pixel is 24 words, its
luma going through the HVS's filter too. A scaled one is 24 words too,
filtered both ways even if scaled one way, so a zoom whose frame at the
photograph's own size is asked from 0 and 0 has planes of one shape
throughout; and every plane of 24 words takes the line buffer of the most
it could fetch, half as many pixels again as it is wide or the whole
photograph's width if that is less, whatever it does, so a zoom or a pan
keeps its place there at each step. A packed plane is 9 words, and scaled
18 (`scaled.l0`), the same filter's both ways, its UPM and its line buffer
sized by the pixels it fetches and not by those it shows. Each scaling word's
phase is where the middle of the first pixel shown falls between two
samples, worked out from the sizes. The screen's edge may cut a scaled
layer between two of the photograph's pixels: the whole ones go in the
plane's address and the rest in its phase, at the whole layer's scale
(`yuv.l0`'s `edge_cut`), so that a zoom pushed off the screen does not
shake.
`scaler.l0` has the filter's kernel, a triangle, 11 words of list memory,
which `hvs` writes in its last 11, and the line buffer a plane takes.
`matrix.l0` has BT.709's full range matrix, ten registers, which it writes
as it starts and says as they were and are. The places of all these words
and fields are as Linux's `vc4` driver gives them; the kernel, the phases
and the matrix's factors are worked out here.

## Limits

- **Only `hvs` places, fades and scales**, on D0 alone: `virtio-gpu` lists
  none of the abilities. Two
  programs ask for them: `showoff`, which without them cuts from slide to
  slide ([slideshow.md](slideshow.md#limits)), and the game `scroller`
  ([programs.md](programs.md)), which without them paints its screens.
- **Many small layers have run in one game**: `scroller`'s level at
  3840×2160, a stack of the sky, the hills, the level's strip and up to 20
  sprites of one buffer, was shown at every refresh for 22.6 s, none
  refused, its picture seen by no one. `enlarge` was not in that `hvs`.
- **`hvs` has run the desktop on one Pi 5**, a D0, at 1920×1080 and
  3840×2160, for some minutes each: five windows dragged and
  resized by hand for about a minute at each size, and moved by a program
  at each refresh for five, with nothing refused and no frame over 25 ms by
  `hvs watch`. A window maximized or restored
  at 4K holds its answers for 100 to 200 ms, while the screen goes on as it
  was: giving a buffer of the screen's size takes it about 30 ms and
  forgetting one 15.
- **`hvs` has shown photographs on one Pi 5**, a D0, at 1920×1080, NV12 and
  packed, in cuts, fades, pushes, pans and zooms, with captions, and with
  no desktop; and at 3840×2160, from the desktop, NV12 in fades, a push,
  a pan and a zoom, with captions. No board has been seen to take its
  fallback, the firmware's lists written over, as it now is, or C0.
- **No board has been seen to scale packed pixels, or a picture in
  columns**: those planes' words are as Linux's `vc4` driver orders them,
  and are checked on the host alone. Nor is it known whether the HVS keeps
  up with a whole 4K screen of such layers at 60 Hz.
- **A rounded buffer's layer, scaled, hides nothing**, so what is beneath
  it is fetched too.
- **An `nv12col` buffer has not been shown on a board**: its
  planes' words are checked on the host alone. Nothing here asks for one.
- **Clips have been shown on one Pi 5**, a D0, at 1920×1080:
  eight of them, 130 by 90 to 1920 by 1080, 14 played in three runs, one
  size after another. Every frame was shown, none late, and they looked
  right. None was larger than the pool first taken, so no board has seen
  a pool replaced. Those were `playclip`'s. `showoff`
  ([slideshow.md](slideshow.md#clips-played)) has shown seven others there,
  608 to 1920 pixels wide, over and over among photographs, every frame of
  each that ran to its end.
- **Opening the first clip takes as long as taking its memory does**, and
  the driver answers nothing else meanwhile: 96 ms on that board, when it
  took no end of frame for 107 ms. Those after it opened in 0.4 to 17 ms.
- **The first list `hvs` writes over the firmware's** is the latest
  screen as it was planned, clear of the list pointed at and not of the
  one fetched, which may still be read: until the channel is seen to take
  it, the two may share line memory.
- **Over the firmware's lists `hvs`'s tickets are less exact.** The
  channel may move to a list as it is being written, so the first frame
  told may have shown part of the screen before; and a ticket whose frame
  ends while the driver waits for the next list is told an end of frame
  late.
- **Pages of `hvs`'s that two buffers have in part** are not always
  given up: if the buffer that had more of them is forgotten first, what
  the other does not have stays mapped until the driver ends.
- **The wallpaper is drawn at two sizes**, 1920×1080 and 3840×2160, at
  the build. A screen of another size shows the one its scale picks,
  centered and cut, or on its corner's color where the screen is the
  larger: never scaled. Until it leaves the stack it holds the screen's
  size in pages, 4 MB at 1280×800, 8 MB at 1920×1080, 33 MB at 4K, and
  reading and drawing it delays the answer to the first request: about
  0.1 s of decoding at 1920×1080 on this host's CPU, and some seconds
  on QEMU's at 4K, where `tests/hidpi.sh` sees the desktop after 8 s
  where it saw it after 4.
- **A screen's backing is at most 15,870 runs**, what the virtio-gpu's
  control queue of 64 entries can carry in one request. A 4K desktop
  whose pages are all apart, with a 1280×800 window over it, at scale 2,
  takes 10,500; more windows over pages apart could reach the limit, and
  the driver then says the screen is in too many pieces. Pages given
  together usually lie together, and their runs join.
- **virtio-gpu's cursor set holds 12 cursors**; a thirteenth buffer
  named by `cursor` is refused until one of them is forgotten. `wm`
  makes seven.
- **A capture reads the buffers' pages, not the screen**: what a client
  painted and has not yet damaged is in it, which GL mode does not yet
  show, and it is the CPU's copy of every pixel, row by row.
- **Nothing is drawn by the GPU.** With virgl (the GL device) it copies
  the layers into the screen, and in 2D mode the host composes them
  from the clients' pages, but every pixel in them is painted by the
  guest's CPU, at scale 2 four times as many. Nothing is blended.
- **The Pi 5's display is new** (see
  [The display on the Raspberry Pi 5](#the-display-on-the-raspberry-pi-5)):
  it has shown the desktop on one board, at 1920×1080 and at 3840×2160.
  Every layer is one plane, a scrolled ring two, and a layer hidden
  whole by those above is none. The planes share the HVS's 32 UPM
  handles and 256 KB of line memory (1,024 units) with the list shown:
  a plane still there as wide keeps its own, and any other takes some
  that list does not use, as Linux's `vc6_plane_allocate_upm` does. A
  row 1920 wide takes 61 units and one 3840 wide 121, so a screen holds
  about 16 rows of 1920, or 8 of 3840: at 3840×2160 the desktop and the
  top bar take 242 units, and a window about W/8 for a width of W at
  scale 2, its content and its frame. A list must fit beside the one
  shown: a piece still there as wide keeps its units and handle, and a
  piece new to the list takes over those of one the list shown has and
  this one has not, if exactly as many, as a paced window's other buffer
  does each present (Linux keeps a plane's UPM over a page flip); any
  other takes free ones. Exactly: a handle's units kept for a plane of
  another width blanked the whole screen now and then on a Pi 5. A
  screen past either is shown without the pieces that need units the
  list shown does not give them, the lowest first, and only if none
  does without the lowest (`units.l0`'s `screen_planned`), so what is left
  out for a frame is a window that has just changed size, not what was
  there; the pointer and the windows on top go on, over the HVS's
  background where the pieces left out were, which `hvs` sets to the
  wallpaper's corner's color (its register holds 10 bits each of green,
  blue and red, from bit 20 down) until a client asks another with
  `background`; `hvs` says so once as it begins and
  once as it fits again. Only a screen whose topmost piece alone cannot
  be one list is refused. A window dragged across the screen's right or
  left edge changes width on the screen as it goes, so with other big
  windows open it may be left out a frame at a time. With a few big
  windows the whole screen below the top bar still shows the background
  now and then, for a frame, not from a list that left pieces out, no
  HVS register saying why (goal 0050); and lines where many big windows
  overlap can show black as the HVS fails to fetch them in time, which
  moves with the window that crowds them.
  Resizing windows at 4K still brings gaps of 100 to 170 ms with no end
  of frame now and then, the HVS making frames meanwhile: the kernel's
  calls that allocate, share and give up a window's buffers of 8,000
  to 13,000 pages take tens of ms each on CPU 0, which holds every
  CPU's calls. More than 62 frames in one gap leave `hvs`'s count
  short. `hvs` says, as debug, any request it takes over 4 ms to answer
  (`watch.l0`'s `slow_request`), and cleans out of the caches only the
  pages a buffer's pixels are in, not the room its client keeps past
  them.
  At 4K and scale 2 `hvs` maps every buffer on the screen, a window's
  two contents and `wm`'s two frames for it, about 140 MB for a big
  window, in its device pages, the high user range's 128 GB (see
  [kernel.md](kernel.md)): five big windows resized for minutes have
  had room. A share refused all the same leaves that window as it was,
  its client saying so once (the toolkit's `ui_back_given`).
  A restack is answered before it is shown, and shown by the third end
  of frame after it at the latest, as one list a frame is pointed at:
  only while the channel is the driver's and ends of frame come. Where
  the board gives none, or the firmware keeps the channel, each restack
  is waited for as it comes, up to 50 ms or a frame, and `wm`, which
  waits for each reply, with it.
  On a screen 2560 wide or more a window's frame is fetched only where
  it shows, while that leaves half the handles and line memory free.
  At 3840×2160 and 60 Hz the HVS has shown five windows steady; with
  more the planes it fetches each line may outrun it (black lines,
  seen when the frames were fetched whole). Corners are square there.
- In 2D mode, the display driver attaches a whole new backing, a run list of some
  thousands of entries, for every raise, move or scroll, though it builds
  again only the rows that changed, and finds who shows along them once
  for each run of rows alike. A drag's restack takes about 9 ms with two
  windows on QEMU, about 5 of them building the rows that changed, 3
  joining the run list and attaching it (virtio-gpu's 2D mode has one
  backing for the screen, and replaces it whole), and 1 showing the
  damage, so a drag shows a few dozen positions a second, not every one.
  With virgl a restack is a few commands, and nothing is attached again.
