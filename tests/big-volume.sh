#!/usr/bin/env bash
# big-volume.sh [GB] -- an L0FS volume far past version 2's 256 MB, on
# the board: of GB gigabytes, 64 unless given, at most 256. Boots
# tests/disks/etc's initramfs, the disk's driver and file server, on a
# blank disk 1 GB larger, a sparse file, so that it takes only what is
# written, and at the serial shell:
#
#   1. erase disk0, partition and mkfs UUID big: /Volumes/big mounted,
#      df saying its size
#   2. a directory and a file written to it and read back
#   3. the board booted again on the same disk: big is mounted, its file
#      read back
#
# It says how long mkfs and the mount at boot took, from what is typed to
# what shows. The serial line is typed through a FIFO, and the board
# keeps running until this kills it. Run from the top of the project,
# after make disks-initramfs.
set -u
cd "$(dirname "$0")/.."
BUILD=build
gb=${1:-64}
fifo="$BUILD/big-volume.in"
out="$BUILD/big-volume.out"
disk="$BUILD/big-volume.img"
qemu=""

fail() { echo "not ok - big-volume: $1"; sed 's/^/  # /' "$out"; exit 1; }
ok() { echo "ok - big-volume: $1"; }

rm -f "$disk"
dd if=/dev/zero of="$disk" bs=1048576 count=0 seek=$(((gb + 1) * 1024)) 2> /dev/null || fail "no sparse file of $((gb + 1)) GB"

boot() {
  rm -f "$fifo"; mkfifo "$fifo"
  QEMU_DISK="$disk" tools/qemu-boot.sh "$BUILD/disks.cpio" < "$fifo" > "$out" 2>&1 &
  qemu=$!
  exec 3> "$fifo"
  waits_for "^l0s> "
}
stop() { kill $qemu 2> /dev/null; wait $qemu 2> /dev/null; exec 3>&-; }
trap 'kill $qemu 2> /dev/null; rm -f "$fifo" "$disk"' EXIT

waits_for() {
  local end=$((SECONDS + 60))
  until [ $SECONDS -ge $end ]; do
    grep -qE "$1" "$out" 2> /dev/null && return 0
    sleep 0.2
  done
  fail "no line like '$1' on the serial line; it showed:"
}

# What the serial shell prints for a command, up to its next prompt,
# waited for up to 60 s.
said() {
  local from end=$((SECONDS + 60))
  from=$(($(wc -c < "$out") + 1))
  printf '%s\n' "$1" >&3
  until [ $SECONDS -ge $end ] || tail -c +$from "$out" | grep -aq 'l0s> '; do sleep 0.1; done
  tail -c +$from "$out"
}

boot
# The file server answers once it has the disk: until then erase finds
# none.
end=$((SECONDS + 30))
while said 'erase disk0' | grep -aq "sh: erase"; do
  [ $SECONDS -lt $end ] || fail "disk0 was not erased; it showed:"
  sleep 0.2
done
uuid=$(said "partition $((gb * 2097152))" | grep -av '^fs: ' | grep -aoE '[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}' | head -1)
[ -n "$uuid" ] || fail "partition said no UUID; it showed:"
t0=$SECONDS
said "mkfs $uuid big" | grep -aq "sh: mkfs" && fail "mkfs refused; it showed:"
waits_for "/Volumes/big mounted"
ok "a volume of $gb GB made in $((SECONDS - t0)) s"

# df's size is the clusters, in K: the volume less its table and a few.
size=$(said df | grep -aoE '/Volumes/big +[0-9]+K' | grep -oE '[0-9]+K$' | tr -d K)
whole=$((gb * 1048576))
[ -n "$size" ] && [ "$size" -le "$whole" ] && [ "$size" -gt $((whole - whole / 500)) ] || fail "df says ${size:-nothing} of $whole K; it showed:"
said 'mkdir /Volumes/big/dir' > /dev/null
said 'write /Volumes/big/dir/hello hi there' > /dev/null
said 'cat /Volumes/big/dir/hello' | grep -aq "^hi there" || fail "the file on big was not read back; it showed:"
ok "df says $size K, and a file on it is read back"

stop
t0=$SECONDS
boot
waits_for "/Volumes/big mounted"
said 'cat /Volumes/big/dir/hello' | grep -aq "hi there" || fail "big's file is gone; it showed:"
ok "booted again, big is served, its file on it, in $((SECONDS - t0)) s"
