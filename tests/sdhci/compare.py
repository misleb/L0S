#!/usr/bin/env python3
"""Compare slow DMA, slow PIO and fast DMA read-bench logs.

All must pass and show the requested bus and read path. Compare the raw
range and file digests, then print throughput and CPU time side by side.
"""

import re
import sys

RANGE = re.compile(r"^BENCH range (\d+) (\d+) ([0-9a-f]{64})$", re.M)
RAW = re.compile(
    r"^BENCH raw bytes=(\d+) ns=(\d+) MB/s=([0-9]+\.[0-9]{3}) sdhci_cpu_ns=(\d+)$",
    re.M,
)
FILE = re.compile(
    r"^BENCH file (\S+) bytes=(\d+) sha256=([0-9a-f]{64}) "
    r"ns=(\d+) MB/s=([0-9]+\.[0-9]{3}) sdhci_cpu_ns=(\d+) fs_cpu_ns=(\d+)$",
    re.M,
)
RESULT = re.compile(r"^BENCH result: (PASS|FAIL)(.*)$", re.M)
DMA = re.compile(r"ADMA2 (?:32|64)-bit")
PIO = re.compile(r"PIO \(")


def fail(msg):
    print(f"compare: {msg}", file=sys.stderr)
    raise SystemExit(1)


def result_of(text, which):
    found = RESULT.findall(text)
    if len(found) != 1:
        fail(f"{which}: expected one BENCH result line, found {len(found)}")
    status, rest = found[0]
    return status, rest.strip()


def main():
    if len(sys.argv) != 4:
        fail("usage: compare.py DMA-LOG PIO-LOG FAST-LOG")
    names = ("dma", "pio", "fast")
    results = [read_bench(name, path) for name, path in zip(names, sys.argv[1:])]
    dma_ranges, _, dma_files = results[0]
    for which, (ranges, _, files) in zip(names[1:], results[1:]):
        if ranges != dma_ranges:
            fail(f"{which}: range sums differ from dma")
        if [row[:3] for row in files] != [row[:3] for row in dma_files]:
            fail(f"{which}: file names, sizes or sums differ from dma")
    row("", names)
    row("raw MB/s", [raw[2] for _, raw, _ in results])
    row("raw sdhci_cpu_ns", [raw[3] for _, raw, _ in results])
    for files in zip(*(files for _, _, files in results)):
        row(files[0][0] + " MB/s", [file[4] for file in files])
        row("  sdhci_cpu_ns", [file[5] for file in files])
        row("  fs_cpu_ns", [file[6] for file in files])


def read_bench(which, path):
    with open(path, errors="replace") as log:
        text = log.read()
    status, why = result_of(text, which)
    if status != "PASS":
        fail(f"{which}: {status} {why}")
    startup = re.search(r"sdhci: disk\d+: [^\n]+", text)
    mode = startup.group(0) if startup else ""
    path_pattern = PIO if which == "pio" else DMA
    bus_pattern = (r"4 lines, \d+ kHz, High Speed" if which == "fast" else
                   r"1 line, \d+ kHz, Default Speed \(slow argument:")
    if not path_pattern.search(mode) or not re.search(bus_pattern, mode):
        fail(f"{which}: unexpected startup mode: {mode}")
    if re.search(r"sdhci: [^\n]*; disk\d+: ", text):
        fail(f"{which}: sdhci changed how it reads during the run")
    ranges, raw, files = RANGE.findall(text), RAW.findall(text), FILE.findall(text)
    if not ranges or len(raw) != 1:
        fail(f"{which}: expected ranges and one raw timing line")
    return ranges, raw[0], files


def row(label, values):
    print(f"{label:<22} " + " ".join(f"{value:>16}" for value in values))


if __name__ == "__main__":
    main()
