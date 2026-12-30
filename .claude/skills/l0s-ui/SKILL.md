---
name: l0s-ui
description: UI conventions for L0S. The toolkit in user/lib/ui (GNOME HIG and libadwaita look, the ui_/Ui naming, theme colors and sizes, widgets, the Elm-style client window loop and ui_run), making a new app from a person's description (apps.md: scaffold, vocabulary, preview, build), the compositor wm (its buffers, layer order, title bars, frames, top bar, geometry, hit testing, input routing, drag), and what the display driver can and can't do. Use when writing an app, or changing anything that draws or takes pointer or keyboard input: user/lib/ui, wm, vt, widgets, todo, procmon, draw, virtio-gpu, display.l0, wm.l0, or the screen tests.
---

# UI in L0S

The look is GNOME's: the [HIG](https://developer.gnome.org/hig/) and
libadwaita's Adwaita style, dark. `spec/toolkit.md` describes the
toolkit for people; `spec/desktop.md` the compositor, and `spec/display.md`
the display. This is the working summary, with the rules.

**Making an app from a description?** Read [apps.md](apps.md) first: the
workflow (`tools/l0s-app-new`, then the view and update from its table
of what a person asks for, then `make preview APP=NAME` and look at the
PNGs before the board), and `user/apps/todo`, the worked example.

## Rules

1. **Colors and sizes come from `user/lib/ui/theme.l0`.** No hex literal or
   pixel size outside it, except a program's own layout arithmetic. A new
   one goes in the theme with a test in `theme_test.l0`. The one exception
   is `render.l0`'s (`user/lib/gfx`) plain color names (`red`, `cyan`...) for `run draw`,
   which predate the toolkit.
2. **Every toolkit name is `ui_…`, every type and constructor `Ui…`.** All
   files are one namespace; the toolkit is linked into `wm`, `vt`, `draw`,
   `widgets`, `procmon` and `disks`, so a bare name there clashes sooner or
   later. Colors' channels are `ppm.l0`'s `rgb`, `rgb_red` and the rest, and
   a corner's cut `render.l0`'s `corner_cut`, shared with the display
   driver.
3. **Follow the HIG's numbers**, already in the theme: spacing 6 between
   related things, 12 between groups, 18 around a page (`ui_space_s/m/l`);
   header bars 46 (`ui_headerbar_h`) with a bold centered title; buttons 34
   high (`ui_button_h`), radius 6 (`ui_button_radius`), round title buttons 24
   (`ui_titlebutton`); window corners 12 (`ui_window_radius`); rows 30.
4. **A click acts on release, over the target it was pressed on.** The focus
   ring shows only after Tab. An insensitive button is drawn faded and is no
   target.
5. **Geometry changes move three things together**: the drawing, `wm`'s hit
   test, and the pixel coordinates in the screen tests (see `l0s-testing`).
   `wm_test.l0` pins exact pixels; recompute them.

## The theme (`theme.l0`)

- **Semantic colors take the style**:
  `(ui_headerbar_bg (ui_style) front)` is `303030` in front and `242424`
  in the backdrop (light: `ebebeb` and `fafafa`). Others: `ui_window_bg`, `ui_view_bg`, `ui_fg`, `ui_dim_fg
  s bg`, `ui_border s bg`, `ui_headerbar_fg`, `ui_headerbar_shade`,
  `ui_selected_bg bg`, `ui_focus_ring bg`, `ui_accent_bg`, the terminal's
  `ui_term_bg`, `ui_term_fg` (GNOME Console's `1e1e1e` and white), and
  `ui_desktop_bg`. `(ui_style)` is dark, and is the one place a light/dark
  setting will be read: never pick a style anywhere else. Host tests that
  pin a style's colors pass `(UiLight)` or `(UiDark)` themselves.
- **Named colors** are libadwaita's palette, in the string `ui_palette`
  (`blue_3`, `dark_4`, `accent`...), found by `ui_color_named`. A color used
  in code also gets a one-line def, `(def ui_blue_3 () int (ui_hex "3584e4"))`.
- **A semantic color** is `(if (ui_is_dark s) DARK LIGHT)`.
- **There is no alpha.** No layer blends, so "10% of the text color" is
  `ui_mix fg bg 10`, against the ground it will be drawn on.
- Colors are ints `0xRRGGBB`; `ui_hex "rrggbb"` reads one; tests compare
  `(hex_digits c 6)`.

## Painting and widgets

- **Rectangles** are `user/lib/gfx/rect.l0`'s `Rect` (x, y, width,
  height) everywhere: layout, painting, the protocols' damage, the
  display driver. Its fields `(.x r)`, `(.y r)`, `(.w r)`, `(.h r)`,
  `rect_x1`/`rect_y1` (just past the end), `rect_clip` (cut to a screen is a clip with `(Rect 0 0 w h)`),
  `rect_union` (`rect_union_all` of a list), `rect_overlaps`, `rect_has`,
  `rect_inset`; an empty one (`rect_empty`, `rect_none`) holds nothing.
  `rect_merge` joins damage until no two rectangles overlap (the display
  driver merges a `damage` request's with it); `rect_minus` and
  `rects_minus` subtract, which `ui_changed`'s `ui_merged` uses to make a
  window's damage disjoint without growing it. Never declare another
  rectangle or another merge.
- **Damage is diffed from paint ops** (`ui_changed` in `window.l0`): old
  and new nodes' ops compared as multisets (`ui_op_key` makes a text its
  drawn characters and extent), a fill only where same-color fills on the
  other side don't cover. Never add damage by hand in an app; an op that
  paints the same pixels must compare equal, or it is repainted for
  nothing.
- **`paint.l0`**: the ops `UiPFill` (`ui_fills rs c` for many),
  `UiPRound` (antialiased only against the color given, or `-1`, the
  pixel already there), `UiPText` (aligned, bold as a double strike,
  ellipsized with `...`, scale 1 or 2), `UiPIcon`. `ui_paint canvas font
  clip ops` runs a list. `ui_buffer w h` makes a shared buffer and its
  `Canvas`.
- **A canvas** (`render.l0`) is over a shared region or, for host tools
  and tests, an array (`canvas_new w h color`, read back with
  `canvas_pixel`). Every drawing and painting function returns the canvas
  drawn on: over a region it is the same one, over an array the only one
  holding the pixels, so pass it on and keep no other. Host tests draw
  this way (`paint_test.l0`, `render_test.l0`), and so does
  `tools/mkicon`.
- **Text** is Source Sans 3, proportional and kerned, in every widget
  and `wm`'s title bars, top bar, launcher and menu (`ui_text_font`,
  `UiSans`); Source Code Pro in cells 8×16 (`ui_char_w`, `ui_char_h`) only
  where columns must line up, `vt`'s terminal and `draw`'s `char`
  (`UiMono`); a program's own face and height is `UiFontAt FACE H`
  (`UiText`, as Fonts uses). Lines of 16, smooth at every scale, ASCII
  only. `ui_text_w s font bold scale` measures, by the advances and
  kerning in `metrics.l0` (written by `tools/mkmetrics`, `make
  metrics`); never count characters times a cell for a width: an entry
  that must hold n of anything is `ui_chars_w n font bold` wide. A
  pixel pinned in a screen test through text comes from the strike's
  glyphs at the pen `ui_text_pen` gives.
- **Icons** are GNOME's own SVGs under `icons/` (Adwaita's symbolic
  ones, each project's license and `SOURCE` beside them), named in
  `icons.l0`'s `ui_icon_names` (`window-close`, `view-refresh`...), drawn
  by the SVG library (`user/lib/gfx/svg.l0`) at build time by
  `tools/mkicons` into `/etc/icons`, smooth at every scale. No icon is
  drawn by hand. `UiPImage` paints a full-color image with alpha, an
  app's `icon.face` (mkicon draws it from the bundle's `icon.svg`).
- **Full-color icons** (`icons.l0`'s `ui_image_names`: folder,
  text-x-generic, application-x-executable, drive-harddisk,
  drive-multidisk, computer) are Adwaita's `icons/adwaita/scalable/NAME.svg`,
  drawn by `mkicon --image` into `/etc/images/NAME.face`. A program
  loads the ones it shows once, `(ui_images_load names (ui_win_scale w))`
  (only the sizes its scale paints: they are a word a pixel), keeps the
  `UiImages`, and passes `(ui_image im NAME)` on: to `UiSideRow`'s last
  field, a `UiCellImage`, or a `UiTileDrawn`'s `UiPImage`.
  `ui_icon_or_image` falls back to the symbolic icon when none was
  loaded, as on the host. Files and Disks do this; status pages stay
  symbolic, as GNOME's are.
- **`controls.l0`, `list.l0`, `page.l0`**: `UiSwitch`, `UiCheck`,
  `UiScale` (its node's action `NAME.scale.MIN.MAX` holds no value, so
  the focus survives a change; press and drag `NAME.set.N`, keys
  `NAME.step.±1`, `ui_scale_value`), `UiSpinner` (turned by the app's
  alarm); `UiList`, a boxed list of `UiListRow`s with widgets at their
  start and end, a scroller like lines; and the composites apps share,
  `ui_page`, `ui_toolbar_page`, `ui_with_footer`, `ui_heading_row`,
  `ui_split`, `ui_confirm`, `ui_entry_w`, `ui_toggles`, `ui_without`,
  `ui_key_after`. Use them before writing a layout of your own.
- **`widget.l0`**: a `UiWidget` tree (`UiLabel`, `UiButton`, `UiBox`,
  `UiExpand`, `UiPad`, `UiSeparator`, `UiHeaderBar`, `UiView`, `UiLevel`,
  `UiStatus`, `UiStatusPage`, `UiGrid`, `UiSpace`, and `panes.l0`'s
  `UiSidebar`, `UiSegmentBar`, `UiProps`, `UiModal`, `entry.l0`'s
  `UiEntry`, `nav.l0`'s `UiTabBar`, and `UiDrawingArea`, an area the
  program paints itself, which the toolkit never paints or damages,
  or `UiDrawingRows`, the same scrolled by rows, as `vt`'s terminal:
  the toolkit routes its wheel and scrollbar as any scroller's,
  `NAME.scrollto.N`, and the program paints the scrollbar's nodes from
  `ui_drawing_scrollbar` over what it draws). `ui_layout widget rect
  state bg` lays it out into `UiNode`s; `ui_paint_nodes` paints them,
  each node's ops cut to the node at the pixel, so an op never paints
  past its node (a focus ring round a widget needs a node that holds it);
  `ui_hit nodes x y` gives the action under a point.
- **`grid.l0`**: the data grid, typed cells, sorting, selection, keys,
  the wheel, down and, when its columns are wider than it, across
  (`NAME.across...`, `NAME.acrossbar...`, `NAME.acrossto.N`, how far in
  `UiGridState`'s last field; its nodes no wider than it, so painting
  cuts its cells at its edges), and overlay scrollbars whose sliders
  drag. QEMU's
  tablet sends no wheel across: a screen test drags the slider.
- **`panes.l0`**: what a window of panes needs:
  `UiSidebar` (rows of an icon, title and line on the sidebar's ground),
  `UiSegmentBar` (a whole in parts by weight, `ui_shares`, each part
  `UiSegPlain` or `UiSegMuted`; any height, showing a title and a line,
  the title alone, or no text, as a usage bar; prefix `""` for a bar
  nothing in is chosen; Left and Right with `ui_segbar_key`), `UiProps`
  (a dimmed name, then any widget), and
  `UiModal` with `ui_alert` (a card over the window, everything beneath
  mixed with black by `ui_scrim` and no longer a target; `ui_alert_form`
  puts widgets, such as properties with entries, between its lines and
  its buttons). Rows and parts carry `PREFIX.select.KEY`; `ui_select_key`
  reads it back. `user/apps/disks` uses them all.
- **Entries** (`entry.l0`): `UiEntry NAME TEXT PLACEHOLDER WIDTH`, the
  text and cursor a `UiEntryText` in the program's state. Its node's
  action is `NAME.entry`; a press focuses it and sets off `NAME.place.N`;
  with the focus on it (and it laid out), `ui_route` sends every key but
  Tab and Esc to it, Enter as `NAME.activate` and the rest as
  `NAME.edit`, so Space types. The update passes the action and event to
  `ui_entry_update NAME text action ev`. A dialog focuses its entry as it
  opens with `ui_win_focusing w "NAME.entry"` before presenting. A
  focused entry shows its ring whenever it has the focus, not only after
  Tab. No scrolling or selection: make it as wide as it must hold.
- **Scrollers** (`widget.l0`): a widget that scrolls keeps how it is
  scrolled in its nodes' actions, `NAME.scroll.FIRST.MOST.SHOWN.STEP` for
  its area (STEP its row height, rows laid out from the area's top) and
  `NAME.scrollbar.FIRST.MOST.SPAN.SLIDER` for its scrollbar's strip,
  since the view cannot write state. `ui_route` reads them for the wheel
  and drags and sets off `NAME.scrollto.N`; keys that move a selection
  take `ui_win_scroller w NAME` to scroll it into view. The layout does
  not keep a selection in view by itself. `ui_present` sees FIRST move by
  less than SHOWN (`ui_scroll_moved`), moves the area's pixels
  (`canvas_copy_rows`) and paints only what came into view
  (`ui_scrolled_changed`).
- **Actions, not callbacks.** L0 passes a function to a parameter but
  keeps none in a field, a list or a binding, so a widget that does
  something carries an action name, as GActions are named:
  `"app.refresh"`, `"procs.sort.2"`, `"procs.select.6"`, `"win.close"`.

## A client window (`window.l0`)

The Elm architecture: a `data` for the state, a `view` from state to a
`UiWidget`, an `update` from state, action, event and window to a
`UiStepped` (the window and the state). A program of one window writes
no loop: `ui_run` (`run.l0`) runs it, its update given `app.start` once
as the window opens, a close it does not keep ending the program:

```
(def widgets () int
  (ui_run "widgets" "Widgets" 640 440 (gallery_new) gallery_view gallery_step))
```

What `ui_run` does, and what Disks, Files and Terminal still write:

```
(match (ui_open "Widgets" 640 400) ...)     once: UiOpenedWin or UiOpenFailed
(ui_win_next w)                             (UiWinNext w1 event), put together
(ui_route w1 event)                         (UiRouted w2 action), action "" for none
(gallery_update g action event)             the new state
(ui_present w2 (gallery_view g2))           repaints and damages only what changed
```

`ui_present` paces the window (roadmap 0006): it paints the buffer not
shown (`UiDb`'s `UiBack`, what it lacks copied over first), asks `frame
ID`, gives it to `wm` with `attach` and a `damage` (or a `resize`
naming it), and paints nothing more until `wm` tells the frame and the
release of the other, which `ui_route` takes (`ui.frame`,
`ui.release`). While resized it waits for no frame and makes a third
buffer rather than wait for a release, given up (`detach`) once it is
not resized (roadmap 0039). A program drawing a `UiDrawingArea` (`vt`)
draws on the canvas `ui_win_drawing w AREAS` gives (the buffer painted
next, its areas brought up to date; never copy outside them, where a
corner `hvs` cut in the buffer shown would land in a grown window's
header bar), or later while the window waits, keeping what is
due; tells `ui_win_drew`; then calls `ui_present`, which shows it. It
draws all of the area again when `ui_win_lost` changes. Never draw on
`.canvas`, the buffer shown. A client-decorated window is outlined
(`ui_outlined`, a `UiPRing` in `ui_window_outline` over everything);
what is laid out after a drawing area, the outline, is painted again
over what the program drew there (`ui_overlaid`). A program's watched
process's exit is `ui_exit_of`.

Events are `UiKey`, `UiPress`, `UiRelease`, `UiMotion` (window coordinates),
`UiLeave`, `UiFocus front`, `UiScroll x y dx dy` (the wheel, in steps, down
and right positive), `UiExit pid status`, `UiOpen`, `UiReply tag message`
(an answer to the program's ask, tag -1 the toolkit's own: a strike
came, present again), `UiIdle` (idle work's turn) and `UiOther`;
`ui_event_lost` says the port is gone. A window that must also refresh
on a timer sets an alarm on its port (`ui_win_alarm`) and takes it as an
event (`ui_is_alarm`), as System Monitor does. `ui_key_pressed ev`
is the code of a key pressed or repeated, -1 for anything else, and
`ui_grid_page` the toolbar-over-grid page `widgets` and `procmon` share.
Linking a window needs `RENDER`, `UI_CORE`, `UI_WINDOW` and `WMLIB`
(`LIBS_widgets`).

## A responsive app (`uiloop.l0`, roadmap 0033)

A window answers only as fast as one step: the message routed, the
app's update and view, the layout, the paint and the present. GTK keeps
its windows answering with a main loop that compresses motion, lays out
only what changed, and takes servers' answers as events; the toolkit's
loop does the same, and an app keeps to these:

- **Take messages through the toolkit**: `ui_win_next`, or `ui_app_next`
  for a `UiApp`, never `port_receive` on the window's port. The loop
  takes everything waiting first and puts it together: a window's run of
  pointer moves is its last, its wheel's turns one summed, its sizes the
  last; presses, releases, keys and everything else stay in order. It
  also waits on the toolkit's reply ports, so strikes come, and hands
  out replies and idle work's turn. A program with ports of its own
  (`vt`'s tabs) gives them to the loop, `ui_win_ports w PORTS` or
  `ui_app_ports`, again whenever they change, and takes what comes on
  one as `UiPort PORT MESSAGE` (`ui_port_of`); it never makes a set of
  its own. A set holds 32 ports, three of them the loop's.
- **A step makes no request that waits on a server**: no `port_ask`, no
  `fs_list`, no `fs_df`, no `read_whole` of a volume's file, no
  `font_open`'s ask, nothing whose answer could take long. Ask with
  `ui_win_ask w TAG PORT BODY` (or `ui_app_ask`) and take the answer as
  `UiReply TAG MESSAGE` (`ui_reply_of`), keeping in the state what the
  step was waiting for, its tag the window's id and a count (Files'
  `fl_tag`), so an older answer is told apart. One request out at a
  time, the next asked as each answer comes, as a data type of where
  the chain is: Disks' `DkWait` and `DkRead` (the GPT's header, its
  entries, each partition's first sector, each volume's `df`), Files'
  `FlJobs` (a listing a reply at a time, `/Volumes` a `df` a volume, a
  change then the refresh, a file as `open`, `read` a piece at a time
  and `close`, told). The bodies and reply readers are the protocol
  library's, `fs_list_body`, `fs_open_body`, `fs_read_of`, `fs_df_of`
  and the rest, and `disk_read_body`, `disk_reply_why`; a port of 0, no
  server, is answered `RecvFailed` at once. Meanwhile the window shows
  what it had, or says what it waits for (Disks' "Reading disk0...",
  its buttons insensitive). The toolkit's own strikes are asked so
  already: text in a strike not yet come is drawn once it does.
- **Work too long for a step goes to idle work**, a bounded piece each:
  keep what is left in the state, say `ui_win_idling w true` (or
  `ui_app_idling`), do one piece on `UiIdle` and present, and say false
  when none is left (Files' `fl_looked`, a file stat'ed or an app's icon
  read a piece). A piece is short: a message waiting is taken before
  the next.
- **Key what is big and changes seldom**: a part of the view that shows
  the same while the pointer moves elsewhere is `UiKeyed KEY CHILD`, KEY
  what it shows (Fonts' page, `face.NAME`), or `ui_keyed_self NAME W` to
  key it by its own hash (`ui_grid_page`'s grid). It keeps its layout
  and paint while its key, its place and the state its look depends on
  are the same, and is left out of the diff. Never hash images: key a
  part holding them by what it shows (Files' `fl_items_key`). Keys are
  unique in a window.
- **Read the slow step's line**: a step over 16 ms is said once at the
  debug level, in `dmesg`, as `NAME: slow step: T ms: route R, update
  and view U, layout L, wait W, paint P, present E`. Update and view is
  the app's own code (with `fv_view` and the like); layout and paint are
  the toolkit's, high when a big part is not keyed, or text is measured
  over and over; wait is a request the toolkit made in the step (a
  strike, before 0033); present is the damage told, or a resize. A
  first present that is slow says so too.

Every notice `wm` sends names its window (`l0s.l0`'s `win_notice`,
read in place with `win_notice_of` and the `_at` readers). An app of
many windows is a `UiApp` (`uiapp.l0`): `ui_app_open`, `ui_app_next` ->
`(UiAppNext app (UiAppEvent ID EVENT))`, `ui_app_route`, `ui_app_present` and
`ui_app_close` by id, its state per window kept by the app (Files'
`fl_loop`); `ui_open` is a `UiApp` of one window. A close, `wm`'s button
or the window's own, is the action `win.close`: close the window, or
`ui_win_close_kept`; one presented again unanswered is closed by the
toolkit, which asks `wm` to `end` the program.

## The compositor (`user/sbin/wm/wm.l0`)

It owns the screen through the display protocol and keeps windows for its
clients. It never copies a window's pixels: each is a shared buffer, and the
driver composes them.

- **The status menu** (`user/sbin/wm/status.l0`), GNOME's quick
  settings: its button at the bar's right end (`status_button_x`, the
  speaker by the volume, then power), and a card 360 wide, 4 in and 4
  under the bar, laid out with toolkit widgets (`status_view`: round
  buttons `status.snip`, `status.settings`, `status.power`; power opens a
  `UiList` of Restart and Shut Down; a `UiScale` volume row), painted by
  `status_paint` into one buffer given as `status_id` 100000 at its
  closed height and `status_open_id` 99999 at its open one, layered by
  `status_layered` only while shown. Its state is `Bar`'s `Status`,
  targets are action strings (`status_target`, `ui_hit`), clicks are
  `status_act`, and the slider is held and dragged (`status_slider_at`).
  It asks the audio server on a port of its own (`Status`'s `reply`,
  `took` routes it to `audio_heard`), one ask at a time
  (`status_answered`, `status_set`). `pointer_held` keeps windows off the
  pointer while it, a screenshot's area or the launcher is up.
- **Screenshots** (`user/sbin/wm/snip.l0`, `/bin/snip`): the screen
  frozen in a buffer of its own (`snip_id`) by the display's `capture`,
  shown alone, an area dragged out and outlined (`snip_outlined`), then
  `/bin/snip X Y W H` asks `wm`'s `capture` and saves a deflated PNG.
- **Buffers**: desktop 0, pointer 1, top bar 2, launcher 3, and window
  `i`'s content `4 + 4i + 2k` and chrome `5 + 4i + 2k` (its title bar with
  the frame under it, one buffer the window's size), k its bank
  (`launcher_id`, `content_id i k`, `chrome_id i k`; `win_bank`); a
  content's third bank, 2, is `third_id` + i, for the client's third
  buffer, and `Bufs`'s `spares` its other buffers, each with its bank
  (`bank_free`, `bank_made`). A resize
  gives the display the window's buffers under another bank and forgets
  the old ids after the restack: the display refuses to forget a buffer
  on the screen. `Bufs` keeps each buffer's pages and where the display
  has them, so a size that fits is given again in the same pages
  (`display_buffer_at`); the driver keeps pages mapped while any id is
  over them.
- **Resizing** (`edges_at`, `resize_geometry`, `Drag`'s `Resizing`,
  `resize_asked`, `resize_replied`): the frame's sides and foot and a
  6-pixel border outside the window are `OnEdge win edges` (bits
  `edge_left`...); within `resize_corner` (20) of a corner, wherever the
  window has nothing of its own (`free_at`: outside, cut corners, frame,
  the content's cut corners), both edges. Dragging asks the client with
  `size_notice` and never has two asks out (`Sizing`'s `asking`); the
  client answers with the wm protocol's `resize ID W H` (in place,
  `window_resize_in_place`) or `resize ID W H VA N` (a new buffer,
  `window_resize`). `wm` answers once the display has the content, asks
  for the next size at once, then makes the chrome, restacks and gives up
  what is unused, moving the window for a left or top edge so the
  opposite edge stays. A toolkit window takes `UiResize` in `ui_route`
  (`ui_resized`: in its buffer if it has room, `UiInPlace`, else a new one
  with `ui_grown` room, the old kept as `UiSwap` until wm has the new) and
  the next `ui_present` paints what changed and the exposed strip, or all
  of a new buffer (`ui_swapped`). The canvas is the whole buffer, its
  stride its width; `UiMem` keeps the window's size. Apps need no code;
  `vt`, which paints its terminal in a `UiDrawingArea` itself, rewraps
  its cells and draws the area whole (its `View` changed) through
  `ui_win_drawing` before `ui_present`. The cost that matters is pages shared and
  given up, not pixels: keep resizes in place.
- **The pointers** (`with_pointers`, `pointer_shaped`, `pointer_wanted`,
  `resize_cursor`): `ui_cursor_names`, each painted once at start into
  one region (`ui_paint_cursor_at`) and given as a buffer of its own
  (`pointer_id`: the arrow 1, the rest from 100001), the display's cursor
  set; switching is one `display_cursor` with its hot spot
  (`ui_cursor_hot_x`), only when it changes: `ew-resize`, `ns-resize`,
  `nwse-resize`, `nesw-resize` over edges or while they are dragged,
  over a content what its client asked with `cursor ID NAME` (`Ptr`'s
  map; the toolkit asks `text` over an entry and the resize pointer
  inside a CSD edge, `ui_pointer_at`), the arrow `""` elsewhere;
  `windows` reports the name. A new pointer needs its name in
  `ui_cursor_names`, its 1x art in `ui_cursor_art`, its hot spot, and
  its shapes as `cursor NAME` in `fonts/cursors.paths`.
- **Layers**, bottom first (`layers ws shown`): the desktop; each window from the back,
  its chrome at `x, y`, its content at `x + edge, y + 46`; then the top
  bar over everything. While the launcher is shown: the desktop, the
  launcher at `0, 32`, the bar, and no window. The pointer is the
  driver's cursor, not a layer.
- **Window geometry**: `Win` keeps the content's size `cw` by `ch`, as the
  client asked and as `windows` reports it. The window is `outer_w cw` = `cw +
  2·edge` wide; its frame is `frame_h ch` = `ch + edge` high under the 46-row
  title bar, `edge` = 2, the chrome `chrome_h ch` high. The frame is painted
  only where it shows: the sides, the foot, and its bottom corners
  (`frame_rects`, in the chrome's rows), in the title bar's ground
  (`frame_ops`), and those same rectangles are its damage.
- **Corners**: `display_shape` rounds the chrome's top corners
  (`top_radius`, 12) and bottom ones (`bottom_radius`), and the content's
  inside them (`inner_radius`, 12 − edge); `shape_window`. `cut_off` uses the
  driver's own formula (`render.l0`'s `corner_cut`), so a press in a cut
  corner is no window's but grabs that corner's edges.
- **Hit testing**: `hit` gives `OnEdge win edges`, `OnClose`, `OnTitle`,
  `OnContent win cx cy` (content coordinates), `OnFrame` or `OnDesktop`,
  frontmost first; `on_bar` is checked before it. A new kind of region
  means a new `Hit` constructor, and every match on `Hit` gains an arm.
- **Title bars** are toolkit header bars (`title_nodes`, with
  `UiState`'s `.backdrop` set for the back windows) repainted by `titles` whenever
  the front window changes; `titles` also repaints the frames and the top
  bar.
- **The top bar** (`bar_ops`, `draw_bar`): 32 rows, black. At its start
  Applications, `bar_apps_w` (94) wide, on a pill (`ui_bar_active_bg`)
  while the launcher is open; then, from 94, the front window's app's
  name (`Win`'s last field, from `client_app`: `proc_info`'s entry, its
  path, the manifest of the bundle it is in, `app.l0`), or its title if
  it is no app's (`bar_title`); and `clock_text` of the time, bold, in
  its middle, in the zone `rtc clock` serves (`zone_local`, `Bar`'s
  `zone`, asked again once a minute's time passes its until). `rtc
  clock` tells `wm` the time, UTC, each minute (`user/lib/proto/clock.l0`). `Bar` also keeps the apps, read once at start
  (`app_bundles`), and the `Launcher`. Windows open below it (`cascade`
  starts at 40), and a drag keeps their top at `below_bar`. At its end
  the status menu's button.
- **The launcher** (`user/sbin/wm/launcher.l0`, and wm's section "the
  launcher"): GNOME Shell's app grid, a page `w` by `h − 32` under the
  bar, `ui_launcher_bg`, painted once in `with_launcher`. Cells
  `ui_app_cell_w` by `ui_app_cell_h` (136×104), in rows from 64, in the
  middle (`launcher_cell`); the 48×48 icon 44 in and 12 down, the name
  under it. Icons are PPMs blitted as they are: no alpha, so
  `tools/mkicon` draws them on the launcher's ground. A press is noted as
  a target (`launcher_target`: Applications −2, the bar −3, the page −4,
  an app its index), and the release acts (`launcher_act`): an app
  starts (`started`, watched as a client), Applications toggles, the
  page closes. While it is shown, or a press on Applications holds the
  pointer (`launcher_busy`), no window gets the pointer, wheel or keys;
  Esc closes it.
- **Input**: keys go to the front window's port. The pointer goes, relative
  to the content, to the window whose content it is in, or to the one a press
  in its content grabbed until every button is up, with a leave notice when
  it goes. A title bar press raises and starts a drag; the close button asks
  the client with the close notice, and kills it 2 s later if the window
  is still open (`close_pressed`, `closes_due` on wm's alarm); the frame and content raise. The wheel
  (`wheeled`) goes to the window the pointer would. The tablet's driver
  sends a report's `WheelEvent` before its `PointerEvent`, so a client has
  scrolled before the pointer's next place is hit-tested, and the hover
  shows what is under the pointer now.
- **Drags** move the window on every event but rebuild the screen only once
  `drag_ns` (20 ms) has passed since the last rebuild *ended*. Timing from
  its start made every queued event rebuild once more, and the window fell
  further and further behind.
- **State**: `Wm`, `Win` and `UiWin` are big records whose fields are
  named: a function reads one with `(.wins v)` and replaces one with
  `(.bar v b)`, and matches in full only where it takes several apart. A
  new field still changes every positional match and construction, which
  `l0 check` names.

## The display (`user/lib/proto/display.l0`, `user/sbin/virtio-gpu/virtio-gpu.l0`)

virtio-gpu's 2D mode: the host composes the screen from a list of memory
runs that the driver builds from the layers, so no guest code copies pixels.

- **No blending**, no alpha layers, no shadows. Corners are cut whole pixels
  by shaped layers (`shape ID TL TR BL BR`); the layer beneath shows through.
- **`damage`** is a transfer and a flush of rectangles; batch them into one
  request (`ui_present` does).
- **A restack** (`layers`) rebuilds the backing. The driver keeps every
  screen row and rebuilds only the rows of layers that moved, scrolled or
  changed buffer (`rows_restacked`, `dirty_rows`); a change of layer order
  rebuilds them all; rows alike (`Stripe`) share who shows along them. With
  two windows a drag's restack takes about 9 ms on QEMU: 5 building the
  changed rows, 3 on the run list and the attach (one backing, replaced
  whole), 1 showing. More layers make every restack dearer: think twice before adding one
  per window.
- **Scrolling** is a ring: a client can change its window's `top` row
  instead of copying, but only one with no header bar of its own, which
  would scroll too: `vt`, client-decorated, copies its rows with
  `canvas_copy_rows`, once a batch of output.
- **The cursor** is the device's own, 64×64, moved without touching the
  screen; a new image is a `cursor` request again, a few commands.
- **The 64-region limit** (`l0s-dev`): at most 64 open at once. `wm`
  opens one region a window, its chrome's, closed with `ui_buffer_free`
  when it closes, and keeps four of its own: desktop, pointer, top bar,
  launcher. A buffer remade, as for a resize past its room, frees the old
  one the same way.
- **`buffer ID W H VA N S`** gives a buffer N pages, more than W×H may
  take, its rows S pixels apart (`Buffer`'s stride; 2D `layer_runs`
  addresses rows by it, GL makes the texture S wide), and the driver takes
  their addresses with one `dma_addresses` call; the same pages may be
  another ID at another size, and `forget` unmaps them only with the
  last. A width change with the same S keeps every row in place, which a
  stride equal to the width did not: that tore width drags in 2D mode.
- **3D mode** (`user/sbin/virtio-gpu/gl.l0`, `compose.l0`, `virgl.l0`): on
  QEMU's `virtio-gpu-gl-device` the driver makes each buffer a texture and
  composes the screen with virgl copies (`make demo` does when
  `tools/qemu-gl` says gl; `GPU=2d` doesn't). The host's texture is
  updated **only by `damage`**: whatever a client or `wm` paints after
  giving a buffer must be damaged, or GL mode shows the old pixels while
  2D mode, which reads the pages at every restack, hides the omission.
  Same look, same protocol; only copies, no blending.
- **The Pi 5** (`user/sbin/hvs/`): the
  same protocol served by the HVS's planes, each layer a plane fetched
  from the client's pages through the IOMMU, so `damage` is only a cache
  clean there. What every display driver reads from requests alike
  (`Layer`, `Corners`, `scale_of`, `info_reply`) is
  `user/lib/proto/display_server.l0`. A screen has 32
  handles of line memory for its planes, a window taking one or more, so
  another layer per window costs more there than in 2D mode. A rounded
  layer is a plane with pixel alpha: every pixel a region canvas writes
  is opaque, 0xff in its fourth byte (`render.l0`'s `canvas_opaque`;
  `put_argb` alone keeps an alpha, for the pointer), and `hvs` writes
  that byte 0 in the pixels `corner_cut` cuts (`hvs/corners.l0`).
- **No GPU drawing.** The GPU only composes (2D mode: the host; 3D mode:
  copies). Every pixel is the guest's.

## Scale (`face.l0`, `spec/desktop.md`'s "A large screen")

On a screen of 2560×1440 or more (or boot argument `scale=2`), `info`
says scale 2. Layout is in the desktop's pixels, half the screen's each
way; buffers and painting are in the screen's.

- **Logical everywhere above the canvas**: theme sizes, `UiNode`s, hit
  tests, `wm`'s geometry, the wm protocol's sizes, damage, top rows and
  pointer, `draw`'s coordinates. Never multiply by the scale in a layout.
- **Where the scale is applied**: `ui_paint` (ops and clip ×s, rounds at
  radius ×s, text and icons from the face); `ui_buffer_at w h s`; `display.l0`
  (places, rectangles, top rows, radii and moves ×s; a buffer's W H are its
  own pixels); `draw_cmd.l0`'s `ui_draw_*` (render.l0's shapes, s thick);
  `vt` (cells ×s, its rows copied ×s); the launcher's `icon2x.ppm`.
- **The face**, a `UiFace`: scale, the icons of `/etc/icons` at the
  sizes the scale paints (`icon.NAME.N`, N = 16·k·s, `ui_icon_sizes`;
  coverage 0–15, 16 levels a word), and the text's strikes, asked of the
  font service `font` (`user/sbin/font`, `proto/font.l0`):
  `glyph.FACE.H`, FACE `code`, `code-bold`, `sans` or `sans-bold`
  (`ui_font_face`), H = 16·text scale·s (16, 32, 64),
  each a `UiStrike` over the pages `font` shares, read in place, each
  glyph its ink's box (`format/strike.l0`): `UiStrikeIn REGION VA OFF`,
  the region over the `font` arena at VA that holds it, opened once for
  every strike in that arena, so strikes cost a region an arena, not a
  strike (`ui_strike_regions`). `font` answers strikes as they are made,
  not in the order asked, each answer naming its strike, which is how
  `ui_face_answered` matches it. Only `wm` adds `/etc/face`'s
  `cursor` tables, at scale 2 (`ui_face_pointers`). A pixel is mixed with
  what is under it by its level (`ui_cov_put`); a missing strike or icon
  is not drawn (`ui_face_has_text`, and a window that cannot say so does
  not open). A boot that starts `wm` starts `/sbin/font` before it.
  Host tests make one with `ui_face_none` (no tables) or `(UiFace s
  tables strikes)` with their own (`paint_test.l0`'s `box_face`, and
  `face1_glyphs`, a strike as bytes, `UiStrikeBytes`).
- **Bold at 2** is the bold face, not a double strike; widths are still the
  logical `ui_text_w`, and each glyph's pen is placed in the screen's
  pixels from the sum of the advances (`ui_strike_chars`).
- **A new icon** is GNOME's SVG of it copied unchanged into
  `icons/adwaita/symbolic/NAME-symbolic.svg` (listed in that `SOURCE`), or
  another GNOME project's `icons/PROJECT/symbolic/` with its license, and
  NAME added to `ui_icon_names`. `make icon-sheet` shows it at every
  size. If the SVG library refuses it, it names what it cannot draw.
