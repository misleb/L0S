#!/usr/bin/env python3
"""Compare sdhci's read paths and write protection on generated QEMU cards.

qemu.py modes|client|write DIR, DIR one to make for its files. tests/sdhci.sh
runs all three.
"""

import hashlib
import os
from pathlib import Path
import re
import select
import shutil
import subprocess
import sys
import time

import check_written


TOP = Path(__file__).resolve().parents[2]
SECTOR = 512
PATTERN_SECTOR = 64
PATTERN = hashlib.shake_256(b"sdhci test sectors").digest(1024 * SECTOR)
READS = [(64, 1), (65, 2), (71, 7), (128, 8), (177, 9), (253, 17), (511, 63), (769, 128)]
PROGRAMS = {"sh": "bin", "disk": "bin", "uart": "sbin", "pcie": "sbin", "fs": "sbin", "sdhci": "sbin"}
LIBS = (
    "common/abi.l0 common/text.l0 common/initramfs.l0 common/queue.l0 common/klog.l0 "
    "user/lib/sys/cli.l0 user/lib/sys/l0s.l0 user/lib/sys/server.l0 user/lib/format/sha256.l0 "
    "user/lib/proto/disk.l0"
).split()
BASE_CAPS = 0x057832B4  # ADMA2 and a 50 MHz base clock.
CAP_ADMA64 = 0x10000000
CAP_ADMA2 = 0x00080000
CAP_HIGH_SPEED = 0x00200000
CAP_SDR50 = 1 << 32
CAP_TUNE_SDR50 = 1 << 45
PROMPT = b"l0s> "


def image_digest(path):
    digest = hashlib.sha256()
    with path.open("rb") as image:
        for chunk in iter(lambda: image.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.digest()


def prepare(work):
    subprocess.run(["make", "-s", "build/kernel.img", "build/mkfs",
                    *(f"build/bin/{program}.img" for program in PROGRAMS)], check=True)
    root = work / "root"
    (root / "bin").mkdir(parents=True)
    (root / "sbin").mkdir()
    for program, directory in PROGRAMS.items():
        shutil.copy2(f"build/bin/{program}.img", root / directory / program)
    subprocess.run([os.environ.get("L0", "l0"), "build", "--target", "proc", *LIBS,
                    "tests/sdhci/read-bench.l0",
                    "tests/sdhci/read-bench-main.l0",
                    "-o", str(root / "bin/read-bench")], check=True)
    subprocess.run([os.environ.get("L0", "l0"), "build", "--target", "proc", *LIBS,
                    "user/lib/format/uuid.l0", "user/lib/proto/fs.l0",
                    "tests/sdhci/read-bench.l0",
                    "tests/sdhci/write-bench.l0",
                    "tests/sdhci/write-bench-main.l0",
                    "-o", str(root / "bin/write-bench")], check=True)
    media = work / "media"
    media.mkdir()
    manifest = {}
    for size in (1, 511, 513, 4093, 65537):
        name = f"odd-{size}"
        content = hashlib.shake_256(name.encode()).digest(size)
        (media / name).write_bytes(content)
        manifest[name] = size, hashlib.sha256(content).hexdigest()
    archive = work / "media.cpio"
    subprocess.run(["bsdtar", "--format", "newc", "-cf", archive, *manifest], cwd=media, check=True)
    card = work / "reference.img"
    subprocess.run(["build/mkfs", card, "131072", "1797180000000",
                    f"data:2048:126976:{archive}:019b0000-0000-7000-8000-000000000001"], check=True)
    with card.open("r+b") as image:
        image.seek(PATTERN_SECTOR * SECTOR)
        image.write(PATTERN)
    (work / "events").write_text("sdhci_adma*\nsdcard_normal_command\nsdcard_app_command\nsdcard_write_block\n")
    return root, card, manifest


class Console:
    """Send one command and wait for its next complete shell prompt."""

    def __init__(self, proc, log):
        self.proc = proc
        self.log = log
        self.pending = b""

    def prompt(self):
        deadline = time.monotonic() + 20
        while PROMPT not in self.pending:
            left = deadline - time.monotonic()
            if left <= 0 or not select.select([self.proc.stdout], [], [], left)[0]:
                raise RuntimeError("no QEMU shell prompt")
            chunk = os.read(self.proc.stdout.fileno(), 65536)
            if not chunk:
                raise RuntimeError("QEMU exited before its shell prompt")
            self.log.write(chunk)
            self.pending += chunk
        answer, self.pending = self.pending.split(PROMPT, 1)
        return answer

    def command(self, text):
        self.proc.stdin.write((text + "\n").encode())
        self.proc.stdin.flush()
        return self.prompt()


def check_sectors(console, sector, count):
    reply = console.command(f"run read-bench disk0 {sector} {count}")
    start = (sector - PATTERN_SECTOR) * SECTOR
    wanted = hashlib.sha256(PATTERN[start:start + count * SECTOR]).hexdigest()
    assert f"sum {wanted}".encode() in reply, reply


def check_mode_probes(events, slow, high_speed, dma):
    commands = re.findall(r"^sdcard_(normal|app)_command .*?/ *A?CMD(\d+) arg (0x[0-9a-f]+)", events, re.M)
    width = ("app", "06", "0x00000002")
    query = ("normal", "06", "0x00fffff1")
    switch = ("normal", "06", "0x80fffff1")
    assert (width in commands) == (not slow), commands[:25]
    assert (query in commands) == high_speed and (switch in commands) == high_speed, commands[:30]
    if not slow:
        scr = commands.index(("app", "51", "0x00000000"))
        index = commands.index(width)
        # The generated card is SDSC, so CMD17 takes byte addresses.
        probes = [("normal", "17", addr) for addr in ("0x00000000", "0x03fffe00")]
        bulk = [("normal", "18", "0x00000000"), ("normal", "12", "0x00000000")]
        assert commands[scr - 8:scr] == probes * 3 + bulk and scr < index, commands[:25]
        assert commands[index + 1:index + 7] == probes * 2 + bulk, commands[:25]
        if high_speed:
            assert commands[index + 7:index + 15] == [query, switch] + probes * 2 + bulk, commands[:34]
        # Check the mode probes themselves used ADMA when selected,
        # independently of the client reads later in the trace.
        wide_at = events.index("ACMD06 arg 0x00000002")
        bulk_at = events.index("CMD18 arg 0x00000000", wide_at)
        end = events.index("CMD12", bulk_at)
        assert ("sdhci_adma" in events[bulk_at:end]) == dma
        if high_speed:
            speed_at = events.index("CMD06 arg 0x80fffff1", end)
            bulk_at = events.index("CMD18 arg 0x00000000", speed_at)
            end = events.index("CMD12", bulk_at)
            assert ("sdhci_adma" in events[bulk_at:end]) == dma


def boot(work, root, reference, manifest, name, caps, flags, expected_mode, dma, uhs=""):
    """uhs, if given, is the sd-card's spec_version, on a UHS-I controller."""
    case = work / name
    etc = case / "etc"
    etc.mkdir(parents=True)
    (etc / "inittab").write_text(
        "start /bin/sh\nstart /sbin/uart noecho\nstart /sbin/pcie virt\n"
        f"start /sbin/sdhci pci {flags}\nstart /sbin/fs\n"
        "dev /sbin/uart\ndev /sbin/pcie\ndev /sbin/sdhci\n"
    )
    cpio = case / "boot.cpio"
    subprocess.run(["tools/mkinitramfs", cpio, etc, root], check=True)
    card = case / "card.img"
    shutil.copy2(reference, card)
    read_only = "ro" in flags.split()
    before = image_digest(card) if read_only else None
    trace = case / "trace"
    qemu = [
        os.environ.get("L0_QEMU", "qemu-system-aarch64"), "-M", "virt,virtualization=on", "-cpu", "cortex-a76",
        "-smp", "1", "-m", "2G", "-display", "none", "-monitor", "none", "-net", "none", "-no-reboot",
        "-serial", "stdio", "-semihosting", "-kernel", "build/kernel.img", "-append", "debug",
        "-device", f"sdhci-pci,capareg={caps}" + (",uhs=1,sd-spec-version=3" if uhs else ""), "-drive", f"file={card},if=none,format=raw,id=sd0",
        "-device", "sd-card,drive=sd0" + (f",spec_version={uhs}" if uhs else ""), "-device", f"loader,addr=0x4ffffff8,data={cpio.stat().st_size},data-len=8",
        "-device", f"loader,file={cpio},addr=0x50000000,force-raw=on",
        "-trace", f"events={work / 'events'},file={trace}",
    ]
    with (case / "stderr").open("wb") as err, (case / "console").open("wb") as log:
        with subprocess.Popen(qemu, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=err) as proc:
            console = Console(proc, log)
            try:
                console.prompt()
                console.command("sleep 500")
                for sector, count in READS:
                    check_sectors(console, sector, count)
                for file, (size, digest) in manifest.items():
                    observed = console.command(f"run read-bench 4 5 /Volumes/data/{file} {size} {digest}")
                    assert f"bytes={size} sha256={digest} read_ns=".encode() in observed, observed
                result = console.command("run disk disk0 write 3 sdhci test write")
                assert (b"disk: the disk is read-only" if read_only else b"disk: wrote sector 3") in result, result
                if not read_only:
                    assert b"|sdhci test write" in console.command("run disk disk0 read 3")
                proc.stdin.write(b"exit\n")
                proc.stdin.flush()
                assert proc.wait(timeout=10) == 0
            finally:
                if proc.poll() is None:
                    proc.kill()
    diagnostics = (case / "stderr").read_text()
    assert expected_mode in diagnostics, diagnostics
    assert "after a transfer error" not in diagnostics and "controller offline" not in diagnostics, diagnostics
    events = trace.read_text()
    check_mode_probes(events, "slow" in flags.split(), ", High Speed" in expected_mode, dma)
    completed = events.count("sdhci_adma_transfer_completed")
    assert bool(completed) == dma, completed
    writes = 0 if read_only else 1
    if writes:
        # Written by DMA it is read back before it is answered, and then
        # the command reads it again.
        at = re.search(r"^sdcard_normal_command .* CMD24 ", events, re.M).end()
        taken = events.index("sdcard_write_block ", at)
        assert ("sdhci_adma" in events[at:taken]) == dma, events[at:taken]
        reads = re.findall(r"^sdcard_normal_command .* CMD17 arg 0x00000600", events[taken:], re.M)
        assert len(reads) == (2 if dma else 1), reads
    assert len(re.findall(r"^sdcard_normal_command .* CMD2[45] ", events, re.MULTILINE)) == writes
    assert events.count("sdcard_write_block ") == writes
    if read_only:
        assert image_digest(card) == before
    else:
        with card.open("rb") as image:
            image.seek(3 * SECTOR)
            assert image.read(SECTOR) == b"sdhci test write\n".ljust(SECTOR, b"\0")
    print(f"{name}: {len(READS)} sector ranges, {len(manifest)} file digests, "
          f"{completed} DMA completions, {'writes refused' if read_only else 'one write verified'}")


def modes_main(work):
    print(f"QEMU artifacts: {work}", flush=True)
    root, reference, manifest = prepare(work)
    fast = "4 lines, 50000 kHz, High Speed"
    slow = "1 line, 25000 kHz, Default Speed (slow argument: four lines and High Speed disabled)"
    for case in [
        ("slow-pio", BASE_CAPS, "ro pio slow", f"{slow}, PIO (forced by argument), ro", False),
        ("slow-dma", BASE_CAPS, "ro slow", f"{slow}, ADMA2 32-bit, ro", True),
        ("fast-pio", BASE_CAPS, "ro pio", f"{fast}, PIO (forced by argument), ro", False),
        ("fast-dma", BASE_CAPS | CAP_ADMA64, "ro", f"{fast}, ADMA2 64-bit, ro", True),
        ("no-adma", BASE_CAPS & ~CAP_ADMA2, "ro", f"{fast}, PIO (no ADMA2 capability), ro", False),
        ("no-high-speed", BASE_CAPS & ~CAP_HIGH_SPEED, "ro",
         "4 lines, 25000 kHz, Default Speed (no host High Speed capability), ADMA2 32-bit, ro", True),
        ("fast-write", BASE_CAPS | CAP_ADMA64, "", f"{fast}, ADMA2 64-bit", True),
        ("write-32-bit", BASE_CAPS, "", f"{fast}, ADMA2 32-bit", True),
        ("pio-write", BASE_CAPS, "pio", f"{fast}, PIO (forced by argument)", False),
        # QEMU's card never takes 1.8 V, so this is the way back from asking.
        ("uhs-refused", BASE_CAPS | CAP_ADMA64 | CAP_SDR50, "uhs",
         f"{fast} (no SDR50: the card offers no 1.8 V), ADMA2 64-bit", True, "3"),
    ]:
        boot(work, root, reference, manifest, *case)


def manifest_text(manifest):
    return "".join(f"/Volumes/data/{name} {size} {digest}\n" for name, (size, digest) in manifest.items())


def read_until(proc, log, token, timeout):
    """Read qemu's combined output until token is followed by a newline."""
    pending = b""
    deadline = time.monotonic() + timeout
    while True:
        at = pending.find(token)
        if at >= 0 and b"\n" in pending[at:]:
            return pending
        left = deadline - time.monotonic()
        if left <= 0 or not select.select([proc.stdout], [], [], left)[0]:
            raise RuntimeError("timed out waiting for " + token.decode())
        chunk = os.read(proc.stdout.fileno(), 65536)
        if not chunk:
            raise RuntimeError("QEMU exited before " + token.decode())
        log.write(chunk)
        pending += chunk


def boot_client(work, root, reference, manifest, name, caps, flags, client="read-bench", keep=False):
    """Boot the self-running client. flags is the sdhci argument tail, such as 'ro'.
    keep boots reference itself, which the client may write, not a copy."""
    case = work / name
    etc = case / "etc"
    etc.mkdir(parents=True)
    sdhci = "start /sbin/sdhci pci" + (f" {flags}" if flags else "")
    (etc / "inittab").write_text(
        "start /bin/sh\nstart /sbin/uart noecho\nstart /sbin/pcie virt\n"
        f"{sdhci}\nstart /sbin/fs\nstart /bin/{client}\n"
        "dev /sbin/uart\ndev /sbin/pcie\ndev /sbin/sdhci\n"
    )
    (etc / "read-bench").write_text(manifest)
    cpio = case / "boot.cpio"
    subprocess.run(["tools/mkinitramfs", cpio, etc, root], check=True)
    card = reference if keep else case / "card.img"
    if not keep:
        shutil.copy2(reference, card)
    before = None if keep else image_digest(card)
    qemu = [
        os.environ.get("L0_QEMU", "qemu-system-aarch64"), "-M", "virt,virtualization=on", "-cpu", "cortex-a76",
        "-smp", "1", "-m", "2G", "-display", "none", "-monitor", "none", "-net", "none", "-no-reboot",
        "-serial", "stdio", "-semihosting", "-kernel", "build/kernel.img",
        "-device", f"sdhci-pci,capareg={caps}", "-drive", f"file={card},if=none,format=raw,id=sd0",
        "-device", "sd-card,drive=sd0", "-device", f"loader,addr=0x4ffffff8,data={cpio.stat().st_size},data-len=8",
        "-device", f"loader,file={cpio},addr=0x50000000,force-raw=on",
    ]
    log_path = case / "log"
    with log_path.open("wb") as log:
        # stderr joins stdout so the driver's startup line and the client's
        # BENCH lines are one log, as they are on the Pi's UART.
        with subprocess.Popen(qemu, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT) as proc:
            try:
                read_until(proc, log, b"BENCH result:", 180)
                proc.stdin.write(b"exit\n")
                proc.stdin.flush()
                # The shell's exit stops the kernel. Keep what follows the result.
                deadline = time.monotonic() + 30
                while time.monotonic() < deadline:
                    left = deadline - time.monotonic()
                    if not select.select([proc.stdout], [], [], left)[0]:
                        break
                    chunk = os.read(proc.stdout.fileno(), 65536)
                    if not chunk:
                        break
                    log.write(chunk)
                if proc.poll() is None:
                    proc.wait(timeout=10)
            finally:
                if proc.poll() is None:
                    proc.kill()
    if not keep and image_digest(card) != before:
        raise RuntimeError(f"{name}: the card image changed")
    return log_path


def outside_volume(card):
    """Every byte of write_main's card before its one partition and after it."""
    data = card.read_bytes()
    return data[:2048 * SECTOR], data[(2048 + 126976) * SECTOR:]


def write_main(work):
    """write-bench on a card it may write, booted twice: the second boot
    reads what the first left, whose sums are worked out here too. FAT32,
    as a Pi's card is."""
    print(f"QEMU artifacts: {work}", flush=True)
    root, _, _ = prepare(work)
    card = work / "written.img"
    subprocess.run(["build/mkfs", card, "131072", "1797180000000", "mbr",
                    "DATA:2048:126976:fat32"], check=True)
    with card.open("r+b") as image:
        image.seek(PATTERN_SECTOR * SECTOR)
        image.write(PATTERN)
    outside = outside_volume(card)
    client = f"write-bench /Volumes/DATA {PATTERN_SECTOR + 1} 4"
    for name, said in (("first", "BENCH writing"), ("second", "BENCH checking")):
        text = boot_client(work, root, card, "", name, BASE_CAPS | CAP_HIGH_SPEED, "", client, True).read_text(errors="replace")
        if said not in text or "BENCH result: PASS" not in text:
            raise SystemExit(f"{name}: expected {said} and PASS\n" + text[-1500:])
        for file, seed, size in check_written.FILES:
            digest = hashlib.sha256(check_written.contents(seed, size)).hexdigest()
            if f"BENCH read /Volumes/DATA/wtest/{file} bytes={size} sha256={digest} " not in text:
                raise SystemExit(f"{name}: {file} is not what check_written.py works out")
        print(f"{name}: passed", flush=True)
    if outside_volume(card) != outside:
        raise SystemExit("the sectors outside the volume are not as they were")


def client_main(work):
    """DMA and PIO on one generated card, then the three failures."""
    print(f"QEMU artifacts: {work}", flush=True)
    root, reference, manifest = prepare(work)
    text = manifest_text(manifest)
    dma = boot_client(work, root, reference, text, "dma", BASE_CAPS, "ro slow")
    pio = boot_client(work, root, reference, text, "pio", BASE_CAPS, "ro pio slow")
    fast = boot_client(work, root, reference, text, "fast", BASE_CAPS, "ro")
    compared = subprocess.run([sys.executable, "tests/sdhci/compare.py", dma, pio, fast])
    if compared.returncode != 0:
        raise SystemExit(compared.returncode)
    print("compare: passed", flush=True)
    noro = boot_client(work, root, reference, text, "noro", BASE_CAPS, "")
    noro_text = noro.read_text(errors="replace")
    if "BENCH result: FAIL the disk is not read-only" not in noro_text or "BENCH range " in noro_text:
        raise SystemExit("without ro: expected a refusal and no range read\n" + noro_text[-800:])
    print("without ro: refused", flush=True)
    bad = text.replace(next(iter(manifest.values()))[1], "0" * 64, 1)
    wrong = boot_client(work, root, reference, bad, "wrong", BASE_CAPS, "ro")
    wrong_text = wrong.read_text(errors="replace")
    if "BENCH result: FAIL" not in wrong_text or "manifest mismatch:" not in wrong_text:
        raise SystemExit("wrong sum: expected FAIL\n" + wrong_text[-800:])
    others = [name for name in manifest if name != next(iter(manifest))]
    for name in others:
        if f"BENCH file /Volumes/data/{name} " not in wrong_text:
            raise SystemExit(f"wrong sum: {name} did not still run\n" + wrong_text[-800:])
    print("wrong sum: failed, the other files ran", flush=True)
    tampered = work / "tampered.log"
    fast_text = fast.read_text(errors="replace")
    tampered.write_text(fast_text.replace(
        re.search(r"BENCH range \d+ \d+ ([0-9a-f]{64})", fast_text).group(1),
        "f" * 64, 1))
    changed = subprocess.run([sys.executable, "tests/sdhci/compare.py", dma, pio, tampered])
    if changed.returncode == 0:
        raise SystemExit("changed sum: compare.py passed")
    print("changed sum: compare.py failed, as it should", flush=True)
    print(f"client checks passed: {work}", flush=True)


if __name__ == "__main__":
    parts = {"modes": modes_main, "client": client_main, "write": write_main}
    if len(sys.argv) != 3 or sys.argv[1] not in parts:
        raise SystemExit("usage: qemu.py modes|client|write DIR")
    os.chdir(TOP)
    directory = Path(sys.argv[2]).resolve()
    directory.mkdir(parents=True)
    parts[sys.argv[1]](directory)
