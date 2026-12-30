#!/usr/bin/env bash
# launcher.sh -- boots tests/screen/etc's initramfs with no window: the
# compositor, wm, and no vt. Clicks the top bar's Applications with the
# tablet, through QMP, and checks, by QEMU's screendump:
#
#   1. the launcher open: Applications on its pill, the page's ground,
#      and Terminal's icon, GNOME Console's dark screen, in the grid's
#      tenth cell
#   2. Esc, on the virtio keyboard, closes it: the desktop shows again
#   3. a click on the page, away from the apps, closes it too
#   4. a click on Terminal starts it: run windows, typed at the serial
#      shell, lists its window, titled /, its shell's folder, in front,
#      and the top bar names the front window's app, Terminal, not its
#      title
#
# The serial line is typed through a FIFO, and the board keeps running
# until this kills it. Run from the top of the project, after make
# screen-initramfs.
set -u
cd "$(dirname "$0")/.."
BUILD=build
sock="$BUILD/launcher.sock"
qmp="$BUILD/launcher.qmp"
fifo="$BUILD/launcher.in"
out="$BUILD/launcher.out"
dump="$BUILD/launcher.ppm"
rm -f "$sock" "$qmp" "$fifo" "$dump"
mkfifo "$fifo"

QEMU_MONITOR="unix:$sock,server=on,wait=off" QEMU_QMP="unix:$qmp,server=on,wait=off" \
  tools/qemu-boot.sh "$BUILD/screen.cpio" < "$fifo" > "$out" 2>&1 &
qemu=$!
trap 'kill $qemu 2> /dev/null; rm -f "$fifo"' EXIT
exec 3> "$fifo"

fail() { echo "not ok - launcher: $1"; sed 's/^/  # /' "$out"; exit 1; }

monitor() { printf '%s\n' "$1" | tools/qsock "$sock" > /dev/null 2>&1; }

# The tablet, through QMP: each argument an input event.
events() {
  local list
  list=$(IFS=,; echo "$*")
  printf '{"execute":"qmp_capabilities"}\n{"execute":"input-send-event","arguments":{"events":[%s]}}\n' "$list" \
    | tools/qsock "$qmp" > /dev/null 2>&1
}
axis() { echo $(( $1 * 32767 / ($2 - 1) )); }
at() {
  echo "{\"type\":\"abs\",\"data\":{\"axis\":\"x\",\"value\":$(axis "$1" 1280)}},{\"type\":\"abs\",\"data\":{\"axis\":\"y\",\"value\":$(axis "$2" 800)}}"
}
button() { echo "{\"type\":\"btn\",\"data\":{\"down\":$1,\"button\":\"left\"}}"; }

# A click at x, y: there, pressed, let go. What it does is waited for
# by what checks it, not here.
click() {
  events "$(at $1 $2)"; sleep 0.1
  events "$(button true)"; sleep 0.1
  events "$(button false)"
}

waits_for() {
  local end=$((SECONDS + 30))
  until [ $SECONDS -ge $end ]; do
    grep -qE "$1" "$out" 2> /dev/null && return 0
    sleep 0.2
  done
  fail "no line like '$1' on the serial line; it showed:"
}

# Where the terminal's window is, as run windows lists it, titled /, its
# shell's folder, the only window there is, and whether it is in front:
# w_x, w_y, w_front. Waits up to 30 s for it to be listed, and up to 5 s
# each time for the shell's prompt after the list.
window() {
  local from line prompt end=$((SECONDS + 30))
  until [ $SECONDS -ge $end ]; do
    from=$(($(wc -c < "$out") + 1))
    printf 'run windows\n' >&3
    prompt=$((SECONDS + 5))
    until [ $SECONDS -ge $prompt ] || tail -c +$from "$out" | grep -aq 'l0s> '; do sleep 0.1; done
    line=$(tail -c +$from "$out" | grep -aE '^[0-9]+ / ' | head -1)
    if [ -n "$line" ]; then
      read -r _ _ w_x w_y _ _ w_front _ <<< "$line"
      return 0
    fi
    sleep 0.2
  done
  fail "run windows never listed the terminal's window, titled /; it showed:"
}

# Pixel x, y of the screendump, a 1280 by 800 PPM whose header is 16 bytes.
pixel() { od -An -tu1 -j $((16 + ($2 * 1280 + $1) * 3)) -N3 "$dump" | tr -s ' ' | sed 's/^ //; s/ $//'; }

# Waits up to 30 s for each "X Y R G B" given to be on the screen.
shows() {
  local name=$1; shift
  local p ok got px py r g b end=$((SECONDS + 30))
  until [ $SECONDS -ge $end ]; do
    rm -f "$dump"
    monitor "screendump $dump"
    if [ -s "$dump" ]; then
      ok=1; got=""
      for p in "$@"; do
        read -r px py r g b <<< "$p"
        got="$got ($px,$py)=$(pixel $px $py)"
        [ "$(pixel $px $py)" = "$r $g $b" ] || ok=0
      done
      [ "$ok" = 1 ] && { echo "ok - launcher: $name"; return 0; }
    fi
    sleep 0.2
  done
  echo "not ok - launcher: $name: got$got, wanted $*"
  exit 1
}

# The top bar is 32 rows; Applications is its first 94 columns,
# its label 70 in Source Sans 3 and 12 either side, and
# while the launcher is open a pill, 404040, from 4 to 90 across and 4
# to 28 down, is behind its label, which starts at 12. The page is under
# the bar, 242424. Its apps, About, Agent, Disks, Files, Fonts,
# Installer, System Monitor, Scroller, Settings, Slideshow, Terminal, To Do
# and Widgets, in the archive's order, are cells 136 wide and 104 high, eight a row,
# (1280 - 2 * 48) / 136, from (1280 - 8 * 136) / 2 = 96, 64 below the
# bar, the last five in the second row: Terminal's cell, the eleventh, is
# 368 to 504 across and 200 to 304 down on the screen, its icon 48
# square at 412, 212, GNOME Console's (its icon.svg): its screen,
# 241f31, holds 444, 242, 32 in and 30 down, below its prompt.
# The desktop's wallpaper at 0, 32 is 15 26 39, as gpu-screen.sh pins it.
# The front window's app's name starts at 94, 8 down: Source Sans 3's
# T at 16 has its box at the pen, 2 down, its crossbar's top row 2, 4,
# 4, 4, 4, 4, 3 of 15 from 94, so 95, 10 is white at 27% on black.
pill="64 64 64"; page="36 36 36"; screen="36 31 49"
desk="15 26 39"
headerbar="48 48 48"; ink="255 255 255"

waits_for "^l0s> "
# wm says it serves once the display has drawn the wallpaper, which may
# come after the prompt: wait, so the launcher's click reaches it.
waits_for "serving compositor"
shows "closed, at the start" "40 16 0 0 0" "0 32 $desk"

click 60 16
shows "Applications opened it: the pill, the page, Terminal's icon" \
  "40 16 $pill" "100 700 $page" "0 32 $page" "444 242 $screen"

monitor "sendkey esc"
shows "Esc closed it" "40 16 0 0 0" "0 32 $desk"

click 60 16
shows "opened again" "40 16 $pill" "0 32 $page"
click 100 700
shows "a click on the page closed it" "40 16 0 0 0" "0 32 $desk"

click 60 16
shows "opened a third time" "444 242 $screen"
click 436 254
window
[ "$w_front" = "front" ] || fail "the terminal's window opened, but not in front"
echo "ok - launcher: a click on Terminal started it, its window titled /, in front"
# T's crossbar, row 10 at 127, is partly covered: the smooth glyph's level, not white.
shows "its window shown, the launcher closed, the bar naming Terminal" \
  "$((w_x + 6)) $((w_y + 6)) $headerbar" "0 32 $desk" "40 16 0 0 0" "95 10 69 69 69"
