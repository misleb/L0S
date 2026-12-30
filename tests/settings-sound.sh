#!/usr/bin/env bash
# settings-sound.sh -- boots tests/settings-sound/etc's initramfs, copied
# onto the System volume of a disk and booted from it with root=, so that
# / is writable: the compositor, and the audio server with two of QEMU's
# USB speakers. Through QMP's usb-tablet and the serial shell, it checks:
#
#   1. the first speaker is the default output
#   2. the status menu's settings button opens Settings, and again brings
#      its one window forward, opening no other
#   3. in its Sound panel, a click on the second speaker makes it the
#      default at once, as sound lists it
#   4. /etc/audio keeps it, the volume line it held before still there
#   5. after a reboot it is the default still
#
# The serial line is typed through a FIFO, and the board keeps running
# until this kills it. Run from the top of the project, after make
# settings-sound-initramfs.
set -u
cd "$(dirname "$0")/.."
BUILD=build
qmp="$BUILD/settings-sound.qmp"
fifo="$BUILD/settings-sound.in"
out="$BUILD/settings-sound.out"
disk="$BUILD/settings-sound.img"
uuid=018f4c30-0000-7000-8000-000000000001
rm -f "$qmp" "$fifo" "$disk"
mkfifo "$fifo"
tools/mkdisk "$disk" 131072 "System:40:110000:$BUILD/settings-sound.cpio:$uuid" data:110040:20998 > /dev/null \
  || { echo "not ok - settings-sound: mkdisk failed"; exit 1; }

QEMU_INPUT=usb QEMU_USB="tablet audio audio" QEMU_DISK="$disk" QEMU_APPEND="root=$uuid" \
  QEMU_QMP="unix:$qmp,server=on,wait=off" \
  tools/qemu-boot.sh "$BUILD/settings-sound.cpio" < "$fifo" > "$out" 2>&1 &
qemu=$!
trap 'kill $qemu 2> /dev/null; rm -f "$fifo"' EXIT
exec 3> "$fifo"

fail() { echo "not ok - settings-sound: $1"; sed 's/^/  # /' "$out"; exit 1; }
ok() { echo "ok - settings-sound: $1"; }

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

# Waits up to 60 s for the serial line to show N lines like REGEX.
waits_for() {
  local end=$((SECONDS + 60))
  until [ $SECONDS -ge $end ]; do
    [ "$(grep -acE "$2" "$out")" -ge "$1" ] && return 0
    sleep 0.2
  done
  fail "not $1 lines like '$2' on the serial line; it showed:"
}

# What a line typed at the serial shell answered: the text after it up
# to the shell's next prompt, waited for up to 30 s.
said() {
  local from end=$((SECONDS + 30))
  from=$(($(wc -c < "$out") + 1))
  printf '%s\n' "$1" >&3
  until [ $SECONDS -ge $end ]; do
    tail -c +$from "$out" | grep -aq 'l0s> ' && { tail -c +$from "$out"; return 0; }
    sleep 0.1
  done
  return 1
}

# Types LINE until it answers a line like REGEX, up to 30 s.
says() {
  local end=$((SECONDS + 30)) v=""
  until [ $SECONDS -ge $end ]; do
    v=$(said "$1")
    echo "$v" | tr -d '\r' | grep -aqE "$2" && return 0
    sleep 0.2
  done
  fail "'$1' never said '$2', but '$v'; the serial line showed:"
}

first='^1 out usb-46f4:0002-speaker 2 48000'
second='^2 out usb-46f4:0002-speaker-2 2 48000'

waits_for 1 "^l0s> "
waits_for 1 "serving compositor"
waits_for 1 "device 2: usb-46f4:0002-speaker-2"
says "run sound" "$first default\$"
ok "the first speaker is the default"
said "write /etc/audio volume usb-46f4:0002-speaker 40" > /dev/null

# The status button's power icon is at 1262, 16 with or without the
# speaker beside it; the card's settings button at 1201, 65.
click 1262 16; sleep 0.5; click 1201 65
says "run windows" "^[0-9]+ Settings .* front"
line=$(said "run windows" | tr -d '\r' | grep -aE '^[0-9]+ Settings ')
read -r _ _ x y _ <<< "$line"
ok "the settings button opened Settings, in front"

click 1262 16; sleep 0.5; click 1201 65
sleep 1
n=$(said "run windows" | grep -acE '^[0-9]+ Settings ')
[ "$n" = 1 ] || fail "pressed again, there are $n Settings windows, not 1"
ok "pressed again, it is still one window"

# In the window's content, 2 in and 46 down from its corner: Sound, the
# sidebar's second row, 48 high from 54, its middle at 110, 78; and the
# outputs' second row, 50 high from 168, its middle at 193.
click $((x + 2 + 110)) $((y + 46 + 78))
sleep 1
click $((x + 2 + 500)) $((y + 46 + 193))
says "run sound" "$second default\$"
said "run sound" | tr -d '\r' | grep -aqE "$first\$" || fail "the first speaker is a default still"
ok "a click on the second speaker made it the default"

says "cat /etc/audio" "^output usb-46f4:0002-speaker-2\$"
says "cat /etc/audio" "^volume usb-46f4:0002-speaker 40\$"
ok "/etc/audio keeps it, and the line that was there"

printf 'reboot\n' >&3
waits_for 2 "serving compositor"
waits_for 2 "device 2: usb-46f4:0002-speaker-2"
says "run sound" "$second default\$"
ok "after a reboot it is the default still"
