#!/usr/bin/env bash
# slideshow.sh -- boots tests/disks/etc's initramfs with no window, the
# compositor and the disk's file server, on a screen of 1920 by 1080 and
# a disk with the sample show tools/mkshow makes, and plays it from the
# desktop: the app Slideshow, which runs showoff in a full-screen window
# of wm's. Checks, by the lines the player says, run windows, ps and
# QEMU's screendump:
#
#   1. a click on Slideshow in the launcher shows slide 1 over the whole
#      screen, the top bar's rows too; run windows names it, in front; and
#      wm counts it as the app's window
#   2. Right, on the virtio keyboard, goes on to slide 2, and Esc ends the
#      show, a pass, its buffers given back: the desktop then as it was,
#      every pixel under the top bar, whose clock goes on
#   3. played three times more, F11 closing each: the player ends by its
#      own word, a pass, and the desktop is as it was; and ps then lists
#      no process the shows left
#   4. the player killed: the desktop is back, and the app says so in a
#      window of its own
#   5. with the show's volume taken away, the app's window at once, and no
#      player started
#
# The menu Esc opens is not seen here: this display cannot draw it, and
# Esc ends the show instead (spec/slideshow.md, Limits).
#
# Run from the top of the project, after make disks-initramfs
# build/showoff.img.
set -u
cd "$(dirname "$0")/.."
BUILD=build
sock="$BUILD/slideshow.sock"
qmp="$BUILD/slideshow.qmp"
fifo="$BUILD/slideshow.in"
out="$BUILD/slideshow.out"
dump="$BUILD/slideshow.ppm"
before="$BUILD/slideshow-before.ppm"
disk="$BUILD/slideshow-test.img"
W=1920
H=1080
rm -f "$sock" "$qmp" "$fifo" "$dump" "$before"
mkfifo "$fifo"

fail() { echo "not ok - slideshow: $1"; [ -f "$out" ] && sed 's/^/  # /' "$out"; exit 1; }
ok() { echo "ok - slideshow: $1"; }

cp "$BUILD/showoff.img" "$disk" || fail "no $BUILD/showoff.img: make it first"
QEMU_GPU="xres=$W,yres=$H" QEMU_DISK="$disk" \
QEMU_MONITOR="unix:$sock,server=on,wait=off" QEMU_QMP="unix:$qmp,server=on,wait=off" \
  tools/qemu-boot.sh "$BUILD/disks.cpio" < "$fifo" > "$out" 2>&1 &
qemu=$!
trap 'kill $qemu 2> /dev/null; rm -f "$fifo" "$sock" "$qmp" "$disk"' EXIT
exec 3> "$fifo"

monitor() { printf '%s\n' "$1" | tools/qsock "$sock" > /dev/null 2>&1; }

# A click at x, y of the screen, through QMP.
axis() { echo $(( $1 * 32767 / ($2 - 1) )); }
events() {
  printf '{"execute":"qmp_capabilities"}\n{"execute":"input-send-event","arguments":{"events":[%s]}}\n' "$1" |
    tools/qsock "$qmp" > /dev/null 2>&1
}
button() { events "{\"type\":\"btn\",\"data\":{\"down\":$1,\"button\":\"left\"}}"; }
click() {
  events "{\"type\":\"abs\",\"data\":{\"axis\":\"x\",\"value\":$(axis "$1" $W)}},{\"type\":\"abs\",\"data\":{\"axis\":\"y\",\"value\":$(axis "$2" $H)}}"
  sleep 0.1; button true; sleep 0.1; button false
}

# Waits up to 30 s for a count of at least $1 lines like $2 on the serial
# line.
waits_for() {
  local end=$((SECONDS + 30))
  until [ $SECONDS -ge $end ]; do
    [ "$(grep -acE "$2" "$out")" -ge "$1" ] && return 0
    sleep 0.2
  done
  fail "not $1 lines like '$2' on the serial line; it showed:"
}

# What run windows lists, from the serial line, in $got.
listed() {
  local from end=$((SECONDS + 5))
  from=$(($(wc -c < "$out") + 1))
  printf 'run windows\n' >&3
  until [ $SECONDS -ge $end ] || tail -c +$from "$out" | grep -aq 'l0s> '; do sleep 0.1; done
  got=$(tail -c +$from "$out" | tr -d '\r')
}

# Waits up to 30 s for run windows to list a line like $1, left in $line;
# or, with - before it, to list none.
lists() {
  local end=$((SECONDS + 30)) want=1 re=$1
  [ "$1" = - ] && { want=0; re=$2; }
  until [ $SECONDS -ge $end ]; do
    listed
    line=$(printf '%s\n' "$got" | grep -aE "$re" | head -1)
    if printf '%s\n' "$got" | grep -aq '^pointer '; then
      if [ "$want" = 1 ]; then [ -n "$line" ] && return 0; else [ -z "$line" ] && return 0; fi
    fi
    sleep 0.2
  done
  fail "run windows never listed $*; it showed:"
}

# The screendump's header, "P6\n1920 1080\n255\n", is 17 bytes.
pixel() { od -An -tu1 -j $((17 + ($2 * W + $1) * 3)) -N3 "$dump" | tr -s ' ' | sed 's/^ //; s/ $//'; }

# Waits up to 30 s for each "X Y R G B" given to be on the screen.
shows() {
  local name=$1; shift
  local p same seen px py c end=$((SECONDS + 30))
  until [ $SECONDS -ge $end ]; do
    rm -f "$dump"
    monitor "screendump $dump"
    if [ "$(head -c 17 "$dump" 2> /dev/null)" = "$(printf 'P6\n%s %s\n255\n' $W $H)" ]; then
      same=1; seen=""
      for p in "$@"; do
        read -r px py c <<< "$p"
        seen="$seen ($px,$py)=$(pixel "$px" "$py")"
        [ "$(pixel "$px" "$py")" = "$c" ] || same=0
      done
      [ "$same" = 1 ] && { ok "$name"; return 0; }
    fi
    sleep 0.2
  done
  fail "$name: got$seen, wanted $*"
}

# Whether dumps $1 and $2 are the same under the top bar's 32 rows.
alike() { cmp -s -i $((17 + 32 * W * 3)) "$1" "$2"; }

# Waits up to 30 s for the screen to be the dump $before, under the bar.
restored() {
  local end=$((SECONDS + 30))
  until [ $SECONDS -ge $end ]; do
    rm -f "$dump"
    monitor "screendump $dump"
    [ -s "$dump" ] && alike "$dump" "$before" && { ok "$1"; return 0; }
    sleep 0.2
  done
  fail "$1: the screen is not as it was"
}

# Slide 1's bars, in the first of the top bar's rows and the last of the
# screen: luma 1 and 211 under chroma 137, 121 (showoff.sh).
slide1=("100 0 0 3 18" "100 540 0 3 18" "1900 540 200 213 228" "1919 1079 200 213 228")
full='^[0-9]+ Slideshow 0 0 1920 1080 front [0-9]+$'
said='^[0-9]+ Slideshow [0-9]+ [0-9]+ 560 320 front [0-9]+'

waits_for 1 "serving compositor"
waits_for 1 "/Volumes/media mounted"
lists '^pointer '
# The desktop still, twice the same dump: nothing of the boot to come.
end=$((SECONDS + 30))
until [ $SECONDS -ge $end ]; do
  monitor "screendump $before"; sleep 0.5; monitor "screendump $dump"
  [ -s "$before" ] && alike "$before" "$dump" && break
done

# The launcher's thirteen apps, About, Agent, Disks, Files, Fonts,
# Installer, System Monitor, Scroller, Settings, Slideshow, Terminal, To Do
# and Widgets, are in one row here, cells 136 wide from (1920 - 13 * 136) / 2
# = 76, so the tenth is from 1300, its icon, 48 square, 44 in and 12
# down (launcher.sh), from 1344, 108. Its ground is e01b24, left of its
# picture.
click 60 16
shows "Slideshow in the launcher" "1348 132 224 27 36"
click 1368 132
shows "a click plays the show over the whole screen" "${slide1[@]}"
lists "$full"
ok "run windows lists it, in front"

monitor "sendkey right"
waits_for 1 "^PLAYER slide: 2 of 8.*asked by a key"
ok "Right goes on to slide 2"
monitor "sendkey esc"
waits_for 1 "^PLAYER result: PASS: quit asked; .*buffers not given back 0"
restored "Esc ends it, the desktop as it was"

for n in 2 3 4; do
  printf 'run open Slideshow\n' >&3
  waits_for $n "^PLAYER slide: 1 of 8"
  lists "$full"
  monitor "sendkey f11"
  waits_for $n "^PLAYER result: PASS: quit asked; .*buffers not given back 0"
  restored "F11 closes it, the desktop as it was, time $n"
done
from=$(($(wc -c < "$out") + 1))
printf 'ps\n' >&3
end=$((SECONDS + 10))
until [ $SECONDS -ge $end ] || tail -c +$from "$out" | grep -aq ' fs  *fs '; do sleep 0.1; done
tail -c +$from "$out" | grep -aq ' fs  *fs ' || fail "ps listed nothing; it showed:"
tail -c +$from "$out" | grep -aqE 'showoff|slideshow' && fail "a show left a process; it showed:"
ok "ps lists nothing the shows left"

printf 'run open Slideshow\n' >&3
waits_for 5 "^PLAYER slide: 1 of 8"
lists "$full"
printf 'kill %s\n' "${line##* }" >&3
lists "$said"
ok "the player killed, the app's window says so"
printf 'kill %s\n' "$(printf '%s\n' "$line" | cut -d' ' -f8)" >&3
restored "and closed, the desktop as it was"

printf 'unmount media\n' >&3
waits_for 1 "/Volumes/media unmounted"
printf 'run open Slideshow\n' >&3
lists "$said"
[ "$(grep -ac 'PLAYER started' "$out")" = 5 ] || fail "a player was started with no show; it showed:"
ok "with no volume with a show, the app's window, and no player"

grep -aq "opened no window" "$out" && fail "wm did not count the show as the app's window; it showed:"
ok "wm counted each show as the app's window"
