#!/usr/bin/env bash
# scroller.sh -- boots tests/screen/etc's initramfs with no window, the
# compositor and no vt, and plays the side-scroller (user/apps/scroller),
# an app over the whole screen, by QEMU's keyboard. Checks, by QEMU's
# screendump, run windows and what the game says on the log:
#
#   1. run open Scroller shows its level over the whole 1280 by 800, the
#      top bar's rows too: the sky, the grass, and the player at the
#      start; and run windows names it, in front
#   2. Right held moves the level: the player is then in the screen's
#      middle, where before was none
#   3. Space jumps, which the game counts; Esc pauses it, its panel shown;
#      Space goes on, the panel gone; and Esc twice ends it, the desktop as
#      it was, every pixel
#   4. started again, F11 closes it, the desktop back, and no process of
#      it left
#
# What rate it kept is shown and not judged: this display is painted by
# the board's CPU, which is QEMU's.
#
# Run from the top of the project, after make screen-initramfs.
set -u
cd "$(dirname "$0")/.."
BUILD=build
sock="$BUILD/scroller.sock"
fifo="$BUILD/scroller.in"
out="$BUILD/scroller.out"
dump="$BUILD/scroller.ppm"
before="$BUILD/scroller-before.ppm"
rm -f "$sock" "$fifo" "$dump" "$before"
mkfifo "$fifo"

QEMU_MONITOR="unix:$sock,server=on,wait=off" \
  tools/qemu-boot.sh "$BUILD/screen.cpio" < "$fifo" > "$out" 2>&1 &
qemu=$!
trap 'kill $qemu 2> /dev/null; rm -f "$fifo" "$sock"' EXIT
exec 3> "$fifo"

fail() { echo "not ok - scroller: $1"; sed 's/^/  # /' "$out"; exit 1; }
ok() { echo "ok - scroller: $1"; }

monitor() { printf '%s\n' "$1" | tools/qsock "$sock" > /dev/null 2>&1; }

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

# What the shell answers to $1, from the serial line, in $got.
answered() {
  local from end=$((SECONDS + 5))
  from=$(($(wc -c < "$out") + 1))
  printf '%s\n' "$1" >&3
  until [ $SECONDS -ge $end ] || tail -c +$from "$out" | grep -aq 'l0s> '; do sleep 0.1; done
  got=$(tail -c +$from "$out" | tr -d '\r')
}

# Waits up to 30 s for run windows to list a line like $1.
lists() {
  local end=$((SECONDS + 30))
  until [ $SECONDS -ge $end ]; do
    answered 'run windows'
    printf '%s\n' "$got" | grep -aqE "$1" && return 0
    sleep 0.2
  done
  fail "run windows never listed $1; it showed:"
}

# Pixel x, y of the screendump, a 1280 by 800 PPM whose header is 16 bytes.
pixel() { od -An -tu1 -j $((16 + ($2 * 1280 + $1) * 3)) -N3 "$dump" | tr -s ' ' | sed 's/^ //; s/ $//'; }

# Waits up to $1 s for each "X Y R G B" given after to be on the screen;
# what was, in $seen, if they are not.
seen_within() {
  local end=$((SECONDS + $1)) p same px py c; shift
  until [ $SECONDS -ge $end ]; do
    rm -f "$dump"
    monitor "screendump $dump"
    if [ -s "$dump" ]; then
      same=1; seen=""
      for p in "$@"; do
        read -r px py c <<< "$p"
        seen="$seen ($px,$py)=$(pixel "$px" "$py")"
        [ "$(pixel "$px" "$py")" = "$c" ] || same=0
      done
      [ "$same" = 1 ] && return 0
    fi
    sleep 0.1
  done
  return 1
}
shows() {
  local name=$1; shift
  seen_within 30 "$@" || fail "$name: got$seen, wanted $*"
  ok "$name"
}

# Waits up to 30 s for the screen to be the dump $before, every pixel.
restored() {
  local end=$((SECONDS + 30))
  until [ $SECONDS -ge $end ]; do
    rm -f "$dump"
    monitor "screendump $dump"
    cmp -s "$dump" "$before" && { ok "$1"; return 0; }
    sleep 0.2
  done
  fail "$1: the screen is not as it was"
}

# The level's foot is the screen's, 1,088 - 800 = 288 down: its ground,
# from 14 x 64, is at 608, the grass's first row all one green, 5bbf5a; the
# sky's first is 4a90d8. The player stands in tile 3, 13, at 192, 544, and
# the white of its face, 7 and 5 of its pixels in, 4 each, is at 221, 565;
# once the level moves its box is in the middle, from 620, its tile 12
# before that, and that white at 637.
start=("0 0 74 144 216" "640 608 91 191 90" "221 565 255 255 255")
middle="637 565 255 255 255"
# The panel, 640 by 224 in the middle, from 320, 288, its edge ffd24a and
# its ground 1f2033.
panel=("321 289 255 210 74" "330 300 31 32 51")
game='^[0-9]+ Scroller 0 0 1280 800 front [0-9]+$'
told='scroller: [0-9]+ screens in .* coins [0-9]+, jumps [1-9][0-9]*, hurts [0-9]+'

waits_for 1 "^l0s> "
lists '^pointer '
# The desktop still, twice the same dump: nothing of the boot to come.
end=$((SECONDS + 30))
until [ $SECONDS -ge $end ]; do
  monitor "screendump $before"; sleep 0.5; monitor "screendump $dump"
  [ -s "$before" ] && cmp -s "$before" "$dump" && break
done

printf 'run open Scroller\n' >&3
waits_for 1 "scroller: 1280 by 800, painted"
shows "the level over the whole screen, the player at its start" "${start[@]}"
lists "$game"
ok "run windows lists it, in front"

# Held 1.2 s the player runs some 560 pixels, and is still there until the
# first foe reaches it, more than a second after; it is then at the start,
# and this is tried again.
moved=0
for n in 1 2 3 4 5; do
  monitor "sendkey right 1200"
  seen_within 3 "$middle" && { moved=1; break; }
done
[ $moved = 1 ] || fail "Right held did not move the level: got$seen, wanted $middle"
ok "Right held moves the level, the player in the middle"

monitor "sendkey spc 300"
sleep 1
monitor "sendkey esc"
shows "Esc pauses it" "${panel[@]}"
monitor "sendkey spc"
shows "Space goes on" "0 0 74 144 216" "330 300 121 175 230"
monitor "sendkey esc"
shows "Esc pauses it again" "${panel[@]}"
monitor "sendkey esc"
waits_for 1 "$told"
restored "and Esc ends it, the desktop as it was"
ok "it counted the jump"

printf 'run open Scroller\n' >&3
waits_for 2 "scroller: 1280 by 800, painted"
shows "started again" "0 0 74 144 216" "640 608 91 191 90"
monitor "sendkey f11"
waits_for 2 "scroller: [0-9]+ screens in"
restored "F11 closes it, the desktop as it was"
answered 'ps'
printf '%s\n' "$got" | grep -aqE ' wm( |$)' || fail "ps listed nothing; it showed:"
printf '%s\n' "$got" | grep -aq 'scroller' && fail "a process of it is left; it showed:"
ok "ps lists none of it"
grep -a "scroller: [0-9]* screens in" "$out" | tr -d '\r' | sed 's/^/# /'
