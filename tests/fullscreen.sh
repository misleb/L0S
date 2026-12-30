#!/usr/bin/env bash
# fullscreen.sh -- boots tests/screen/etc's initramfs with no window: the
# compositor, wm, and no vt. Runs testcard (user/bin/testcard), a
# full-screen window of wm's, from the serial shell, and checks, by QEMU's
# screendump, run windows, and QEMU's trace of the pointer, which a
# screendump leaves out:
#
#   1. its eight bars over the whole screen, the top bar's rows too, with
#      no pointer, and none after the tablet moves; run windows naming it
#      first, in front, the screen's size; and a second refused
#   2. Space, on the keyboard, showing its other buffer, the bars the
#      other way round, and Esc closing it: it was told frames, and the
#      release of the buffer given up; the screen then as it was before,
#      every pixel, and the pointer back
#   3. with System Monitor behind it: the monitor told frames though none
#      of it is shown; a rectangle drawn on the desktop meanwhile not on
#      the screen until q ends the card with no close asked, and then
#      there; and the keys the monitor's again
#   4. F11 closing one that heeds closes, at once; and one that heeds
#      nothing, testcard hang, killed 2 s after it; and one killed from
#      the shell gone too, the desktop back each time
#   5. testcard time asking the display through wm and straight, saying
#      how long each took, its numbers shown and not judged
#
# Run from the top of the project, after make screen-initramfs.
set -u
cd "$(dirname "$0")/.."
BUILD=build
sock="$BUILD/fullscreen.sock"
qmp="$BUILD/fullscreen.qmp"
fifo="$BUILD/fullscreen.in"
out="$BUILD/fullscreen.out"
dump="$BUILD/fullscreen.ppm"
before="$BUILD/fullscreen-before.ppm"
trace="$BUILD/fullscreen.trace"
rm -f "$sock" "$qmp" "$fifo" "$dump" "$before" "$trace"
mkfifo "$fifo"

QEMU_MONITOR="unix:$sock,server=on,wait=off" QEMU_QMP="unix:$qmp,server=on,wait=off" \
QEMU_TRACE=virtio_gpu_update_cursor QEMU_TRACE_LOG="$trace" \
  tools/qemu-boot.sh "$BUILD/screen.cpio" < "$fifo" > "$out" 2>&1 &
qemu=$!
trap 'kill $qemu 2> /dev/null; rm -f "$fifo"' EXIT
exec 3> "$fifo"

fail() { echo "not ok - fullscreen: $1"; sed 's/^/  # /' "$out"; exit 1; }
ok() { echo "ok - fullscreen: $1"; }

monitor() { printf '%s\n' "$1" | tools/qsock "$sock" > /dev/null 2>&1; }

# The tablet at x, y of the screen, through QMP.
axis() { echo $(( $1 * 32767 / ($2 - 1) )); }
moved() {
  printf '{"execute":"qmp_capabilities"}\n{"execute":"input-send-event","arguments":{"events":[{"type":"abs","data":{"axis":"x","value":%s}},{"type":"abs","data":{"axis":"y","value":%s}}]}}\n' \
    "$(axis "$1" 1280)" "$(axis "$2" 800)" | tools/qsock "$qmp" > /dev/null 2>&1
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

# Pixel x, y of the screendump, a 1280 by 800 PPM whose header is 16 bytes.
pixel() { od -An -tu1 -j $((16 + ($2 * 1280 + $1) * 3)) -N3 "$dump" | tr -s ' ' | sed 's/^ //; s/ $//'; }

# Waits up to 30 s for each "X Y R G B" given to be on the screen.
shows() {
  local name=$1; shift
  local p same seen px py c end=$((SECONDS + 30))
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
      [ "$same" = 1 ] && { ok "$name"; return 0; }
    fi
    sleep 0.2
  done
  fail "$name: got$seen, wanted $*"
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

# Waits up to 30 s for the pointer last shown to be none (hidden) or some
# image (shown), as the device was told.
pointer() {
  local last end=$((SECONDS + 30))
  until [ $SECONDS -ge $end ]; do
    last=$(grep -a 'update_cursor' "$trace" 2> /dev/null | tail -1)
    case "$1 $last" in
      "hidden "*"res 0x0") ok "$2"; return 0 ;;
      "hidden "*) ;;
      "shown "*"res 0x0" | "shown ") ;;
      "shown "*) ok "$2"; return 0 ;;
    esac
    sleep 0.2
  done
  fail "$2: the device was last told: $last"
}

# The bars, 160 wide each, in the middle of the first, the third and the
# last, in the top bar's rows and the last ones; and turned round.
bars=("80 10 255 255 255" "400 400 0 255 255" "1200 790 0 0 0" "240 0 255 255 0")
turned=("80 10 0 0 0" "400 400 255 0 0" "1200 790 255 255 255" "240 0 0 0 255")
card='^[0-9]+ Test Card 0 0 1280 800 front [0-9]+$'

waits_for 1 "^l0s> "
lists '^pointer '
# The desktop still, twice the same dump: nothing of the boot to come.
end=$((SECONDS + 30))
until [ $SECONDS -ge $end ]; do
  monitor "screendump $before"; sleep 0.5; monitor "screendump $dump"
  [ -s "$before" ] && cmp -s "$before" "$dump" && break
done
pointer shown "the desktop's pointer"

printf 'run testcard &\n' >&3
shows "the bars over the whole screen" "${bars[@]}"
pointer hidden "no pointer"
told=$(wc -l < "$trace")
moved 600 300
lists '^pointer (599|600) (299|300)'
[ "$(wc -l < "$trace")" = "$told" ] || fail "the pointer moved on the screen: $(tail -1 "$trace")"
ok "none after the tablet moves"
lists "$card"
ok "run windows lists it, in front"
printf 'run testcard\n' >&3
waits_for 1 "testcard: another window is full screen"
ok "a second is refused"

monitor "sendkey spc"
shows "Space turns the bars round" "${turned[@]}"
monitor "sendkey esc"
restored "Esc closes it, the desktop as it was"
pointer shown "the pointer back"
waits_for 1 "testcard: [1-9][0-9]* frames, [1-9][0-9]* releases"
ok "it was told frames and a release"

# System Monitor behind it, its frames counted though none is shown.
printf 'run procmon &\n' >&3
lists '^[0-9]+ .* front [0-9]+ buffer [0-9]+ frames [1-9]'
mon=${line%% *}
printf 'run testcard &\n' >&3
shows "the bars over a window" "${bars[@]}"
lists "^$mon .* - [0-9]+ buffer"
had=${line##* }
end=$((SECONDS + 30))
until [ "${line##* }" -ge $((had + 2)) ]; do
  [ $SECONDS -lt $end ] || fail "the window behind was told no frame after $had"
  sleep 0.5
  lists "^$mon .* - [0-9]+ buffer"
done
ok "the window behind told frames"
printf 'run draw fill 1200 740 40 30 ff0000\n' >&3
lists "$card"
shows "what is drawn on the desktop not shown" "${bars[@]}" "1220 755 0 0 0"
monitor "sendkey q"
shows "q ends it, what was drawn there" "1220 755 255 0 0"
lists "^$mon .* front "
ok "the window behind in front again"

# F11, a card that heeds a close, and two that do not.
printf 'run testcard &\n' >&3
shows "the bars again" "${bars[@]}"
monitor "sendkey f11"
waits_for 3 "testcard: [0-9]+ frames"
shows "F11 asks it to close" "1220 755 255 0 0"
printf 'run testcard hang &\n' >&3
shows "one that heeds nothing" "${bars[@]}"
monitor "sendkey esc"
lists "$card"
monitor "sendkey f11"
shows "F11 ends it" "1220 755 255 0 0"
lists - "$card"
printf 'run testcard hang &\n' >&3
shows "and another" "${bars[@]}"
lists "$card"
printf 'kill %s\n' "${line##* }" >&3
shows "killed, the desktop is back" "1220 755 255 0 0"
lists - "$card"
printf 'run testcard time\n' >&3
waits_for 1 "testcard: layers through wm [0-9]+/[0-9]+/[0-9]+ us, straight [0-9]+/[0-9]+/[0-9]+ us"
grep -a "testcard: .* through wm" "$out" | tr -d '\r' | sed 's/^/# /'
shows "requests timed through wm and straight, and the desktop back" "1220 755 255 0 0"
lists - "$card"
pointer shown "and its pointer"
