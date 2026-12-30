#!/usr/bin/env bash
# launcher-install.sh -- boots tests/launcher-install/etc's initramfs, copied
# onto the System volume of a disk and booted from it with root=, so that
# / is writable: the compositor, wm, with no window. At the serial shell it
# installs an app, a bundle Extra.app in /Applications, made of a copy of
# Terminal's program and icon and a manifest of its own, and checks, by
# QEMU's screendump, that the launcher shows it once it is opened again:
#
#   1. the launcher opened: Terminal's icon in the eleventh cell, the
#      third of the second row, and none where Extra's will be
#   2. Esc closes it; Extra.app is installed from the shell
#   3. Applications opens it again: another app, Extra, in the fourth
#      cell, with Terminal's icon, and Terminal in the twelfth, the fourth
#      of the second row
#   4. a click on Extra starts it: run windows lists its window, titled
#      /, its shell's folder, in front, and the top bar names the front
#      window's app, Extra
#
# The serial line is typed through a FIFO, and the board keeps running
# until this kills it. Run from the top of the project, after make
# launcher-install-initramfs.
set -u
cd "$(dirname "$0")/.."
BUILD=build
sock="$BUILD/launcher-install.sock"
qmp="$BUILD/launcher-install.qmp"
fifo="$BUILD/launcher-install.in"
out="$BUILD/launcher-install.out"
dump="$BUILD/launcher-install.ppm"
disk="$BUILD/launcher-install.img"
uuid=018f4c30-0000-7000-8000-000000000001
rm -f "$sock" "$qmp" "$fifo" "$dump"
mkfifo "$fifo"
tools/mkdisk "$disk" 131072 "System:40:110000:$BUILD/launcher-install.cpio:$uuid" data:110040:20998 > /dev/null

QEMU_DISK="$disk" QEMU_APPEND="root=$uuid" \
  QEMU_MONITOR="unix:$sock,server=on,wait=off" QEMU_QMP="unix:$qmp,server=on,wait=off" \
  tools/qemu-boot.sh "$BUILD/launcher-install.cpio" < "$fifo" > "$out" 2>&1 &
qemu=$!
trap 'kill $qemu 2> /dev/null; rm -f "$fifo"' EXIT
exec 3> "$fifo"

fail() { echo "not ok - launcher-install: $1"; sed 's/^/  # /' "$out"; exit 1; }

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
  local end=$((SECONDS + 60))
  until [ $SECONDS -ge $end ]; do
    grep -qE "$1" "$out" 2> /dev/null && return 0
    sleep 0.2
  done
  fail "no line like '$1' on the serial line; it showed:"
}

# Types a line at the serial shell, and waits for it to answer with its
# prompt again, up to 60 s.
typed() {
  local before end=$((SECONDS + 60))
  before=$(grep -ac '^l0s> ' "$out")
  printf '%s\n' "$1" >&3
  until [ $SECONDS -ge $end ]; do
    [ "$(grep -ac '^l0s> ' "$out")" -gt "$before" ] && return 0
    sleep 0.1
  done
  fail "the shell did not answer '$1' with a prompt; it showed:"
}

# Where Extra's window is, as run windows lists it, titled /, its shell's
# folder, the only window there is, and whether it is in front: w_x,
# w_y, w_front. Waits up to 30 s for it to be listed, and up to 5 s each
# time for the shell's prompt after the list.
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
  fail "run windows never listed Extra's window, titled /; it showed:"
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
      [ "$ok" = 1 ] && { echo "ok - launcher-install: $name"; return 0; }
    fi
    sleep 0.2
  done
  echo "not ok - launcher-install: $name: got$got, wanted $*"
  exit 1
}

# The geometry is launcher.sh's. The apps, About, Agent, Disks, Files,
# Fonts, Installer, System Monitor, Scroller, Settings, Slideshow, Terminal,
# To Do and Widgets, are cells 136 wide, eight a row, (1280 - 2 * 48) / 136, from
# (1280 - 8 * 136) / 2 = 96, so the second cell starts at 232, its icon,
# 48 square, 44 in, at 276, and its pixel 268, 138 is the page's;
# Terminal, the eleventh, third in the second row, a cell's 104 lower, at
# 368 across and 200 down, has its icon at 412, 212, so 444, 242, 32 in
# and 30 down, is on its screen, 241f31. Another app, the volume's
# listing being sorted by name, About, Agent, Disks, Extra, Files, Fonts,
# Installer, System Monitor, Scroller, Settings, Slideshow, Terminal..., puts
# Terminal fourth in the second row, at 504 across, its icon at 548, 212, so 580, 242 is
# on it. Extra's cell is 504 across, its icon, Terminal's, at 548, so
# 580, 138 is on it; and 1030, 138, between Installer's icon, 956 to
# 1004, and System Monitor's, 1092 to 1140, is the page's.
page="36 36 36"; screen="36 31 49"; headerbar="48 48 48"; ink="255 255 255"
desk="15 26 39"

waits_for "^l0s> "
# wm says it serves once the display has drawn the wallpaper, which may
# come after the prompt: wait, so the launcher's click reaches it.
waits_for "serving compositor"
shows "closed, at the start" "40 16 0 0 0" "0 32 $desk"

click 60 16
shows "opened: Terminal's icon, and none at the second cell's edge" \
  "0 32 $page" "444 242 $screen" "268 138 $page"

monitor "sendkey esc"
shows "Esc closed it" "40 16 0 0 0" "0 32 $desk"

typed "mkdir /Applications/Extra.app"
typed "cp /Applications/Terminal.app/vt /Applications/Extra.app/vt"
typed "cp /Applications/Terminal.app/icon.ppm /Applications/Extra.app/icon.ppm"
typed "write /Applications/Extra.app/manifest name Extra"
typed "append /Applications/Extra.app/manifest exec vt"
typed "append /Applications/Extra.app/manifest icon icon.ppm"
echo "ok - launcher-install: Extra.app installed from the shell"

click 60 16
shows "opened again: Extra's icon in the fourth cell, Terminal's in the twelfth" \
  "0 32 $page" "580 138 $screen" "580 242 $screen" "1030 138 $page"

click 572 150
window
[ "$w_front" = "front" ] || fail "Extra's window opened, but not in front"
echo "ok - launcher-install: a click on Extra started it, its window titled /, in front"
# The bar names the window's app, Extra, from 94: Source Sans 3's E at
# 16 has its box a pixel past the pen, 2 down; its top arm is lit along
# row 10, 4 of 15 at 96, as T's crossbar is, and its stem down the left
# of its box, 12 of 15 at 95, 16, where T has none; each pixel is the
# smooth glyph's partial cover on black, 27% and 80%, not white.
shows "its window shown, the launcher closed, the bar naming Extra" \
  "$((w_x + 6)) $((w_y + 6)) $headerbar" "0 32 $desk" "96 10 69 69 69" "95 16 204 204 204"
