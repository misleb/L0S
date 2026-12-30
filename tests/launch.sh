#!/usr/bin/env bash
# launch.sh -- boots tests/disks/etc's initramfs, the compositor with no
# window and the disk's driver and file server, on a fresh disk from
# tools/mkdisk, and launches apps from the launcher, by the tablet
# through QMP, and with open at the serial shell, checking what run
# windows lists and, by QEMU's screendump, what shows:
#
#   1. Files clicked in the launcher twice: two Files windows, of one
#      client, the second in front, as the running Files was asked to
#      open and opened a window more (roadmap 0032)
#   2. Disks clicked twice: one Disks window, in front
#   3. Terminal clicked: its window over Disks; Disks clicked again:
#      Disks in front once more, still one window, and no other process
#   4. run open files /Volumes: a third Files window, of the same
#      client, in front, at /Volumes, its sidebar's Volumes row selected
#      and Computer's not
#   5. Terminal clicked again: a second window of the same vt, in
#      front, with a tab of its own, so a shell of its own, which ps
#      lists as the vt's second child sh (both windows are titled /,
#      their shells' folder), and wm never said an app did not answer
#      its open
#
# Pids are read from run windows, never fixed. The serial line is typed
# through a FIFO, and the board keeps running until this kills it. Run
# from the top of the project, after make disks-initramfs.
set -u
cd "$(dirname "$0")/.."
BUILD=build
sock="$BUILD/launch.sock"
qmp="$BUILD/launch.qmp"
fifo="$BUILD/launch.in"
out="$BUILD/launch.out"
dump="$BUILD/launch.ppm"
disk="$BUILD/launch-test.img"
rm -f "$sock" "$qmp" "$fifo" "$dump"
mkfifo "$fifo"
tools/mkdisk "$disk"

QEMU_DISK="$disk" QEMU_MONITOR="unix:$sock,server=on,wait=off" QEMU_QMP="unix:$qmp,server=on,wait=off" \
  tools/qemu-boot.sh "$BUILD/disks.cpio" < "$fifo" > "$out" 2>&1 &
qemu=$!
trap 'kill $qemu 2> /dev/null; rm -f "$fifo"' EXIT
exec 3> "$fifo"

fail() { echo "not ok - launch: $1"; sed 's/^/  # /' "$out"; exit 1; }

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

# A click on the launcher's app at x, and y if given, else $icon_y:
# Applications clicked, and the launcher's pill waited for (launcher.sh),
# then the app.
launches() {
  local end=$((SECONDS + 30))
  click $apps_x 16
  until [ $SECONDS -ge $end ]; do
    rm -f "$dump"; monitor "screendump $dump"
    [ -s "$dump" ] && [ "$(pixel 40 16)" = "64 64 64" ] && break
    sleep 0.2
  done
  click $1 ${2:-$icon_y}
}

waits_for() {
  local end=$((SECONDS + 30))
  until [ $SECONDS -ge $end ]; do
    grep -qE "$1" "$out" 2> /dev/null && return 0
    sleep 0.2
  done
  fail "no line like '$1' on the serial line; it showed:"
}

# The windows, as run windows lists them, front first: each line ID
# TITLE X Y W H front-or-- PID, the pointer's line left out; in $wins.
# Waits up to 5 s for the shell's prompt after them.
listed() {
  local from end=$((SECONDS + 5))
  from=$(($(wc -c < "$out") + 1))
  printf 'run windows\n' >&3
  until [ $SECONDS -ge $end ] || tail -c +$from "$out" | grep -aq 'l0s> '; do sleep 0.1; done
  wins=$(tail -c +$from "$out" | tr -d '\r' | grep -aE '^[0-9]+ [^ ]+ -?[0-9]+ -?[0-9]+ [0-9]+ [0-9]+ (front|-) [0-9]+ buffer [0-9]+ frames [0-9]+$')
}

# How many windows titled $1 there are, and how many clients they have.
count() { printf '%s\n' "$wins" | grep -cE "^[0-9]+ $1 " ; }
clients() { printf '%s\n' "$wins" | grep -E "^[0-9]+ $1 " | awk '{print $8}' | sort -u | grep -c . ; }

# The front window's title.
front() { printf '%s\n' "$wins" | grep -E ' front [0-9]+ ' | awk '{print $2}'; }

# Waits up to 40 s for run windows to list n windows titled t, of one
# client, the front one titled f.
expects() {
  local name=$1 t=$2 n=$3 f=$4 end=$((SECONDS + 40))
  until [ $SECONDS -ge $end ]; do
    listed
    if [ "$(count "$t")" = "$n" ] && [ "$(clients "$t")" = 1 ] && [ "$(front)" = "$f" ]; then
      echo "ok - launch: $name"
      return 0
    fi
    sleep 0.2
  done
  echo "not ok - launch: $name: run windows listed:"
  printf '%s\n' "$wins" | sed 's/^/  # /'
  exit 1
}

# How many shells process $1 has started, as ps lists them: lines whose
# PARENT is $1 and PROGRAM sh, each tab's. Waits up to 5 s for the
# shell's prompt after the list.
shells_of() {
  local from end=$((SECONDS + 5))
  from=$(($(wc -c < "$out") + 1))
  printf 'ps\n' >&3
  until [ $SECONDS -ge $end ] || tail -c +$from "$out" | grep -aq 'l0s> '; do sleep 0.1; done
  tail -c +$from "$out" | tr -d '\r' | awk -v p="$1" '$2 == p && $5 == "sh"' | grep -c .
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
      [ "$ok" = 1 ] && { echo "ok - launch: $name"; return 0; }
    fi
    sleep 0.2
  done
  echo "not ok - launch: $name: got$got, wanted $*"
  exit 1
}

# Applications is at 60, 16 on the top bar. The launcher's apps, About,
# Agent, Disks, Files, Fonts, Installer, System Monitor, Scroller, Settings,
# Slideshow, Terminal, To Do and Widgets, are cells 136 wide, eight a row, from
# (1280 - 8 * 136) / 2 = 96, their icons 48 square 44 in and 12 down from
# 96, a row 104 below the last (launcher.sh): Disks's icon is at 412 to
# 460, Files's at 548 to 596, each clicked at its middle, 150 down;
# Terminal's, the eleventh, the third of the second row, at 412 to 460 and
# 212 down, clicked at 436, 254.
apps_x=60; disks_x=436; files_x=572; terminal_x=436; terminal_y=254; icon_y=150

# Files's windows are 880 by 560, its content at the x, y run windows
# gives: its sidebar's rows from 52, 48 each, Computer's middle 76 down
# and Volumes's 124, the row selected 434347, the others 2e2e32
# (files.sh).
sidebar="46 46 50"; side_sel="67 67 71"

waits_for "^l0s> "
waits_for "serving compositor"
sleep 2

# 1. Files, twice: one client, two windows.
launches $files_x
expects "Files launched: its window, in front" Files 1 Files
launches $files_x
expects "Files again: two windows of one client, the new one in front" Files 2 Files

# 2. Disks, twice: one window.
launches $disks_x
expects "Disks launched: its window, in front" Disks 1 Disks
launches $disks_x
sleep 2
expects "Disks again: still one window, in front" Disks 1 Disks

# 3. Terminal over Disks, then Disks again: Disks in front, with the
# keyboard's focus, which goes to the front window.
launches $terminal_x $terminal_y
end=$((SECONDS + 40))
until [ $SECONDS -ge $end ]; do
  listed
  f=$(front)
  [ -n "$f" ] && [ "$f" != Disks ] && [ "$f" != Files ] && break
  sleep 0.2
done
[ -n "$f" ] && [ "$f" != Disks ] && [ "$f" != Files ] || fail "Terminal's window never came in front"
echo "ok - launch: Terminal launched, its window over Disks"
disks_pid=$(printf '%s\n' "$wins" | grep -E '^[0-9]+ Disks ' | awk '{print $8}')
launches $disks_x
expects "Disks again, from behind Terminal: in front, one window" Disks 1 Disks
now_pid=$(printf '%s\n' "$wins" | grep -E '^[0-9]+ Disks ' | awk '{print $8}')
[ "$now_pid" = "$disks_pid" ] || fail "Disks is pid $now_pid now, not $disks_pid: it was started again"
echo "ok - launch: the same Disks, pid $disks_pid"

# 4. open files /Volumes: a third window of the one Files, there.
printf 'run open files /Volumes\n' >&3
expects "open files /Volumes: a third Files window, in front" Files 3 Files
line=$(printf '%s\n' "$wins" | grep -E ' front [0-9]+ ')
read -r _ _ fx fy _ <<< "$line"
shows "at /Volumes: its Volumes row selected, Computer's not" \
  "$((fx + 200)) $((fy + 124)) $side_sel" "$((fx + 200)) $((fy + 76)) $sidebar"

# 5. Terminal again: a second window of the one vt, in front, with a
# tab of its own, so a shell of its own, and no wait on wm's 2 seconds
# for an open vt never answered (roadmap 0032's last step). Both
# windows are titled /, their shells' folder, so the tabs are told
# apart by their shells.
term_pid=$(printf '%s\n' "$wins" | grep -vE '^[0-9]+ (Files|Disks) ' | awk '{print $8}' | sort -u | head -1)
[ -n "$term_pid" ] || fail "no Terminal window listed"
launches $terminal_x $terminal_y
end=$((SECONDS + 40))
until [ $SECONDS -ge $end ]; do
  listed
  n=$(printf '%s\n' "$wins" | awk -v p="$term_pid" '$8 == p' | grep -c .)
  fp=$(printf '%s\n' "$wins" | grep -E ' front [0-9]+ ' | awk '{print $8}')
  [ "$n" = 2 ] && [ "$fp" = "$term_pid" ] && break
  sleep 0.2
done
if [ "$n" != 2 ] || [ "$fp" != "$term_pid" ]; then
  echo "not ok - launch: Terminal again: run windows listed:"
  printf '%s\n' "$wins" | sed 's/^/  # /'
  exit 1
fi
shells=$(shells_of "$term_pid")
[ "$shells" = 2 ] || fail "vt $term_pid has $shells shells, not one for each window's tab"
echo "ok - launch: Terminal again: two windows of one vt, pid $term_pid, each its own tab's shell, the new one in front"
grep -q "did not answer its open" "$out" && fail "wm waited on an open no app answered"
echo "ok - launch: every open answered"
