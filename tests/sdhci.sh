#!/usr/bin/env bash
# sdhci.sh -- the SD card's driver in every mode, on QEMU's sdhci-pci
# with cards tests/sdhci/qemu.py makes. Three parts, side by side:
#
#   modes   ten boots: one line and four, High Speed and not, reads by
#           ADMA2 and by words, read-only and not, and 1.8 V refused. Sectors and files are
#           read back the same, the trace shows each mode checked by
#           reads before it is kept, and a read-only card is not written
#   client  tests/sdhci/read-bench.l0, which times reads, over three
#           modes, and refused on a card served writable
#   write   tests/sdhci/write-bench.l0, which writes files and runs of
#           sectors, booted twice on one card, the second to read them
#
# Its files are in a directory of its own in build/, kept if a part
# fails. Run from the top of the project, after make images root.
set -u
cd "$(dirname "$0")/.."
mkdir -p build
work=$(mktemp -d build/sdhci-test.XXXXXX)
python3 tests/sdhci/qemu.py modes "$work/modes" > "$work/modes.log" 2>&1 & modes=$!
python3 tests/sdhci/qemu.py client "$work/client" > "$work/client.log" 2>&1 & client=$!
python3 tests/sdhci/qemu.py write "$work/write" > "$work/write.log" 2>&1 & write=$!
bad=0
wait $modes || { bad=1; echo "not ok - sdhci: modes"; tail -30 "$work/modes.log" | sed 's/^/  # /'; }
wait $client || { bad=1; echo "not ok - sdhci: client"; tail -30 "$work/client.log" | sed 's/^/  # /'; }
wait $write || { bad=1; echo "not ok - sdhci: write"; tail -30 "$work/write.log" | sed 's/^/  # /'; }
[ $bad = 0 ] || { echo "  # kept: $work"; exit 1; }
rm -rf "$work"
echo "ok - sdhci: ten modes, the timing client in three, and the write test over two boots"
