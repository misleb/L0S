#!/usr/bin/env bash
# showoff.sh -- plays the sample show tools/mkshow makes, from a FAT32
# disk, with tests/showoff/etc's inittab: the player in place of the
# desktop, on a screen of 1920 by 1080. Checks, by the lines the player
# says and by QEMU's screendump:
#
#   1. slide 1, NV12 the size of the screen, which waits for a key: its
#      first bar and its last, in the colors BT.709 makes of them
#   2. Right, on the virtio keyboard, goes on to slide 2
#   3. pause, typed at the serial line, holds slide 3, packed and smaller
#      than the screen: its pixels, centered, black round them, as
#      virtio-gpu takes no background color; the key 1 leaves captions out
#      meanwhile, and the word captions has them back
#   4. pause again goes on; the three damaged files are each refused, for
#      what is wrong with each
#   5. after five slides it ends with PLAYER result: PASS, and the board
#      stops with status 0
#
# The player reads a photograph of the screen's size in some 2 s here.
# Run from the top of the project, after make showoff-initramfs
# build/showoff.img.
set -u
cd "$(dirname "$0")/.."
BUILD=build
sock="$BUILD/showoff.sock"
dump="$BUILD/showoff.ppm"
fifo="$BUILD/showoff.in"
out="$BUILD/showoff.out"
disk="$BUILD/showoff-test.img"
W=1920
H=1080

fail() { echo "not ok - showoff: $1"; [ -f "$out" ] && sed 's/^/  # /' "$out"; exit 1; }
ok() { echo "ok - showoff: $1"; }

rm -f "$sock" "$dump" "$fifo" "$out"
mkfifo "$fifo"
cp "$BUILD/showoff.img" "$disk" || fail "no $BUILD/showoff.img: make it first"
QEMU_GPU="xres=$W,yres=$H" QEMU_DISK="$disk" QEMU_MONITOR="unix:$sock,server=on,wait=off" \
  tools/qemu-boot.sh "$BUILD/showoff-test.cpio" < "$fifo" > "$out" 2>&1 &
qemu=$!
exec 3> "$fifo"
trap 'kill $qemu 2> /dev/null; rm -f "$fifo" "$sock" "$disk"' EXIT

waits_for() {
  local end=$((SECONDS + 60))
  until [ $SECONDS -ge $end ]; do
    grep -qaE "$1" "$out" && return 0
    sleep 0.2
  done
  fail "no line like '$1' on the serial line; it showed:"
}

monitor() { printf '%s\n' "$1" | tools/qsock "$sock" > /dev/null 2>&1; }

# The screendump's header, "P6\n1920 1080\n255\n", is 17 bytes.
pixel() { od -An -tu1 -j $((17 + ($2 * W + $1) * 3)) -N3 "$dump" | tr -s ' ' | sed 's/^ //; s/ $//'; }

# Waits up to 30 s for each "X Y R G B" to be on the screen.
shows() {
  local name=$1; shift
  local p good got="" px py r g b end=$((SECONDS + 30))
  until [ $SECONDS -ge $end ]; do
    sleep 0.2
    rm -f "$dump"
    monitor "screendump $dump"
    [ "$(head -c 17 "$dump" 2> /dev/null)" = "$(printf 'P6\n%s %s\n255\n' $W $H)" ] || continue
    good=1; got=""
    for p in "$@"; do
      read -r px py r g b <<< "$p"
      got="$got ($px,$py)=$(pixel "$px" "$py")"
      [ "$(pixel "$px" "$py")" = "$r $g $b" ] || good=0
    done
    if [ "$good" = 1 ]; then ok "$name"; return 0; fi
  done
  fail "$name: got$got, wanted $*; the serial line showed:"
}

# Bars of luma 1 and 211 under chroma 137, 121.
waits_for '^PLAYER slide: 1 of 8'
shows "slide 1 fills the screen, in BT.709's colors" "100 540 0 3 18" "1900 540 200 213 228" "1919 1079 200 213 228"

monitor "sendkey right"
waits_for '^PLAYER slide: 2 of 8.*asked by a key'
ok "Right goes on to slide 2"

# 1001 by 777 lies from 459, 151 to 1459, 927. Column c is 255 - c red, 3
# green and 4c + 3 blue, each mod 256.
waits_for '^PLAYER slide: 3 of 8'
printf 'pause\n' >&3
waits_for '^PLAYER paused'
# Its 1.5 s are long over once the next slide is read, and it stays.
waits_for '^PLAYER read: 5 of 8'
sleep 2
grep -qa '^PLAYER slide: 5 of 8' "$out" && fail "slide 5 came while paused; it showed:"
shows "slide 3 is centered, held by pause" "458 500 0 0 0" "459 151 255 3 3" "559 500 155 3 147" "1459 927 23 3 163" "1460 500 0 0 0"
monitor "sendkey 1"
waits_for '^PLAYER set: Captions off'
printf 'captions\n' >&3
waits_for '^PLAYER set: Captions on'
ok "the key 1 and the word captions change that setting"
monitor "sendkey 3"
waits_for '^PLAYER set: Slide time 2 seconds'
printf 'longer\n' >&3
waits_for '^PLAYER set: Slide time 3 seconds'
monitor "sendkey 2"
waits_for '^PLAYER set: Slide time 2 seconds'
ok "the keys 2 and 3 and the word longer change the slide time"
printf 'transitions\n' >&3
waits_for '^PLAYER set: Transitions cut'
printf 'length\n' >&3
waits_for '^PLAYER set: Transition length 0.5 seconds'
printf 'pans\n' >&3
waits_for '^PLAYER set: Pans and zooms pans only'
printf 'repeat\n' >&3
waits_for '^PLAYER set: Repeat on'
printf 'shuffle\n' >&3
waits_for '^PLAYER set: Shuffle on'
printf 'readout\n' >&3
waits_for '^PLAYER set: Readout on'
monitor "sendkey 0"
waits_for '^PLAYER settings: no menu on this display'
ok "the words for the other settings do theirs, and the key 0 finds no menu on this display"
printf 'reset\n' >&3
waits_for '^PLAYER set: Everything as made'
printf 'readout\n' >&3
end=$((SECONDS + 30))
while [ "$(grep -ac '^PLAYER set: Readout on' "$out")" -lt 2 ]; do [ $SECONDS -lt $end ] || fail "no second 'Readout on'; it showed:"; sleep 0.2; done
ok "the word reset puts everything back"
printf 'pause\n' >&3
waits_for '^PLAYER resumed'

waits_for '^PLAYER slide: 8 of 8'
for line in '4 of 8, [0-9a-f]{32}\.raw: the second plane.s CRC is wrong' \
            '6 of 8, [0-9a-f]{32}\.raw: the file ends early' \
            '7 of 8, [0-9a-f]{32}\.raw: bytes after the last plane'; do
  grep -qaE "^PLAYER refused: $line" "$out" || fail "no 'refused: $line'; it showed:"
done
[ "$(grep -ac '^PLAYER refused:' "$out")" = 3 ] || fail "more than the three damaged files were refused; it showed:"
ok "the three damaged files are refused, for what is wrong with each"

waits_for '^PLAYER result: PASS'
end=$((SECONDS + 10))
while kill -0 $qemu 2> /dev/null && [ $SECONDS -lt $end ]; do sleep 0.2; done
kill -0 $qemu 2> /dev/null && fail "the board did not stop once the player ended; it showed:"
wait $qemu
status=$?
[ $status = 0 ] || fail "the board stopped with status $status; it showed:"
ok "five slides shown, PLAYER result: PASS, and the board stops"

# The last settings written are on the disk, in one piece: they are shorter
# than a sector.
python3 - "$disk" <<'EOF' || fail "the last settings are not on the disk; it showed:"
import sys
want = (b"showoff-settings 1\ncaptions on\nslide-seconds 0\ntransitions made\n"
        b"transition-ms 0\npans made\nshuffle off\nrepeat made\nreadout on\n")
sys.exit(0 if want in open(sys.argv[1], "rb").read() else 1)
EOF
grep -qa '^PLAYER the settings could not be kept' "$out" && fail "the settings could not be kept; it showed:"
ok "what was set last is on the disk"
