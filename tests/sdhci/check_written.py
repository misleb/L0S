#!/usr/bin/env python3
"""check_written.py DIR -- whether DIR, a card's wtest, holds what
write-bench.l0 left there, worked out here anew from each file's number."""
import sys
from pathlib import Path

BLOCK = 65521
# write-bench.l0's files_left: name, number, size.
FILES = [("a", 1, 1), ("b", 2, 512), ("c", 13, 4097), ("d", 4, 65537), ("e", 5, 1048577), ("f", 6, 9830400)]


def block(seed):
    out = bytearray()
    for _ in range(BLOCK):
        seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF
        out.append((seed >> 16) & 255)
    return bytes(out)


def contents(seed, size):
    return (block(seed) * (size // BLOCK + 1))[:size]


def main():
    if len(sys.argv) != 2:
        raise SystemExit("usage: check_written.py DIR")
    folder = Path(sys.argv[1])
    bad = 0
    for name, seed, size in FILES:
        path = folder / name
        same = path.is_file() and path.read_bytes() == contents(seed, size)
        bad += not same
        print(f"{'ok' if same else 'not ok'} - {name}, {size} bytes")
    names = {p.name for p in folder.iterdir() if not p.name.startswith(".")}
    extra = names - {name for name, _, _ in FILES}
    if extra:
        bad += 1
        print("not ok - also there:", *sorted(extra))
    raise SystemExit(1 if bad else 0)


if __name__ == "__main__":
    main()
