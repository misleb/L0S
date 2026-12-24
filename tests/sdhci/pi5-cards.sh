#!/bin/sh
# pi5-cards.sh MANIFEST OUT -- three read-only Pi 5 builds that run read-bench.
# dma and pio force the slow bus. fast negotiates the bus and DMA.
# The etc is a copy of pi5/show; pi5/show itself is not changed. Each staged
# start of sdhci must say ro, and there must be exactly one.
set -eu
if [ $# -ne 2 ]; then
  echo "usage: pi5-cards.sh MANIFEST OUT" >&2
  exit 1
fi
manifest=$1
out=$2
if [ ! -f "$manifest" ]; then
  echo "pi5-cards: $manifest: no such file" >&2
  exit 1
fi
top=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
cd "$top"

# The programs the card's volume needs, the shell, and the benchmark.
# No display, player, network or installer.
make -s build/kernel-pi5.img build/bin/sh.img build/bin/uart.img build/bin/sdhci.img build/bin/fs.img

libs="common/abi.l0 common/text.l0 common/initramfs.l0 common/queue.l0 common/klog.l0 \
  user/lib/sys/cli.l0 user/lib/sys/l0s.l0 user/lib/sys/server.l0 \
  user/lib/format/sha256.l0 user/lib/proto/disk.l0 \
  tests/sdhci/read-bench.l0 tests/sdhci/read-bench-main.l0"
work=$(mktemp -d "$top/build/pi5-cards.XXXXXX")
l0 build --target proc $libs -o "$work/read-bench"

boot=${PI5_BOOT:-$top/pi5-boot}
stage_one() {
  mode=$1
  flags=$2
  dest=$out/$mode
  etc=$work/$mode-etc
  root=$work/$mode-root
  rm -rf "$dest" "$etc" "$root"
  mkdir -p "$dest" "$root/bin" "$root/sbin" "$etc"
  cp -R pi5/show/. "$etc/"
  cat > "$etc/inittab" <<EOF
# Read-only SD card benchmark. The client starts itself. Nothing here
# writes the card: no display, player, network or installer.
start /bin/sh
start /sbin/uart
start /sbin/sdhci pi5 $flags
start /sbin/fs ram
start /bin/read-bench
dev /sbin/uart
dev /sbin/sdhci
EOF
  cat > "$etc/system" <<EOF
# read-bench and the shell are started from the inittab. boot is not
# started, so this file is not read.
EOF
  cp "$manifest" "$etc/read-bench"
  cp build/bin/sh.img "$root/bin/sh"
  cp "$work/read-bench" "$root/bin/read-bench"
  cp build/bin/uart.img "$root/sbin/uart"
  cp build/bin/sdhci.img "$root/sbin/sdhci"
  cp build/bin/fs.img "$root/sbin/fs"
  chmod 755 "$root/bin/sh" "$root/bin/read-bench" "$root/sbin/uart" "$root/sbin/sdhci" "$root/sbin/fs"
  # Exactly one start of sdhci, and it says ro. A dev line is not a start.
  lines=$(grep -hE '^start[[:space:]].*/sdhci([[:space:]]|$)' "$etc/inittab" "$etc/system" || true)
  count=$(printf '%s\n' "$lines" | grep -c . || true)
  if [ "$count" -ne 1 ]; then
    echo "pi5-cards: $mode: expected one sdhci start line, found $count" >&2
    printf '%s\n' "$lines" >&2
    exit 1
  fi
  printf '%s\n' "$lines" | grep -Eq '[[:space:]]ro([[:space:]]|$)' || {
    echo "pi5-cards: $mode: sdhci line lacks ro: $lines" >&2
    exit 1
  }
  echo "pi5-cards: $mode inittab:"
  cat "$etc/inittab"
  echo "pi5-cards: $mode system:"
  cat "$etc/system"
  tools/mkinitramfs "$work/$mode.cpio" "$etc" "$root"
  if [ -f "$boot/bcm2712-rpi-5-b.dtb" ] && [ -f "$boot/bcm2712d0-rpi-5-b.dtb" ]; then
    cp "$boot/bcm2712-rpi-5-b.dtb" "$boot/bcm2712d0-rpi-5-b.dtb" "$dest/"
  else
    echo "pi5-cards: no device trees in $boot (set PI5_BOOT); the card is built without them" >&2
  fi
  l0 card build/kernel-pi5.img "$dest" < "$work/$mode.cpio"
  echo "pi5-cards: $dest"
}

mkdir -p "$out"
stage_one dma "ro slow"
stage_one pio "ro pio slow"
stage_one fast "ro"
rm -rf "$work"
