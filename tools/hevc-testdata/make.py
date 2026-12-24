"""make.py -- makes the HEVC decoder's test clips again, and all that goes with them.

    python3 make.py OUT

writes to the directory OUT each file of user/lib/media/testdata: for each clip, hevc-pattern and hevc-extended, its
stream, .hevc, its record, .record, what it holds, .facts, and the command lists of its frames, .list; and the .list of
the two .facts written by hand, hevc-variants and hevc-large, which it copies. It needs x265 and ffmpeg, which make test
does not: the files there are the reference, since another x265, or another machine's, may code the pictures otherwise.
"""

import hashlib
import os
import subprocess
import sys

import extend
import facts
import oracle
import pattern

DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../user/lib/media/testdata")

# 136 x 96 coded and 130 x 90 shown, 12 frames, 4 a second. The scene changes at frame 4, too soon after the first IDR
# for another, so it is an I picture that is none; the second IDR is frame 8.
WIDTH, HEIGHT, FRAMES, CUT = 130, 90, 12, 4
INPUT = ["--input", "-", "--input-res", f"{WIDTH}x{HEIGHT}", "--fps", "4/1", "--input-csp", "i420", "--input-depth", "8",
         "--frames", str(FRAMES), "--log-level", "error", "--no-progress"]
# What the decoder takes (user/lib/media/hevc_setup.l0), an IDR every 8 frames, and the color a clip says it has.
SETTINGS = ("--preset slow --crf 24 --profile main --output-depth 8 --no-wpp --ctu 64 --bframes 0 --no-weightp "
            "--no-temporal-mvp --keyint 8 --min-keyint 8 --no-open-gop --radl 0 --repeat-headers --aud --no-info "
            "--colorprim bt709 --transfer iec61966-2-1 --colormatrix bt709 --range full --chromaloc 1").split()


def run(*cmd, **kw):
    return subprocess.run(cmd, check=True, capture_output=True, **kw).stdout


def read(path):
    with open(path, "rb") as f:
        return f.read()


def write(path, b):
    with open(path, "wb") as f:
        f.write(b)


def pictures(stream):
    """Every picture ffmpeg decodes, as shown, one after another."""
    raw = run("ffmpeg", "-v", "error", "-nostdin", "-f", "hevc", "-i", stream, "-fps_mode", "passthrough", "-f", "rawvideo", "-pix_fmt", "yuvj420p", "-")
    if len(raw) != FRAMES * WIDTH * HEIGHT * 3 // 2:
        raise facts.Wrong(f"ffmpeg decodes {len(raw)} bytes of {stream}, not {FRAMES} pictures")
    return raw


def covers(name, clip, frames):
    """Fails unless the clip has what the tests want of it, which another x265 might leave out."""
    idrs = [n for n, f in enumerate(frames) if f["nal"] in facts.IDRS]
    inner = [n for n, f in enumerate(frames) if f["type"] == facts.I and f["nal"] not in facts.IDRS]
    asked = {
        "coded and shown sizes that differ": clip["coded"] != clip["shown"][2:],
        "a P frame with several references": any(len(set(f["refs"])) > 1 for f in frames),
        "an I picture that is no IDR": bool(inner),
        "a later frame that refers past it": any(p < frames[i]["poc"] for i in inner for n, f in enumerate(frames)
                                                 if n > i and not any(i < d <= n for d in idrs) for p in f["refs"]),
        "a second IDR": len(idrs) > 1,
    }
    if name == "hevc-extended":
        asked["an emulation-prevention byte in every slice header"] = all(f["slice"][0] > f["rbsp"] for f in frames)
    missing = [k for k, v in asked.items() if not v]
    if missing:
        raise facts.Wrong(f"{name} lacks " + ", ".join(missing))


def finish(name, out, made):
    """The record, the facts and the lists of the stream OUT/NAME.hevc."""
    path = os.path.join(out, name)
    b = read(path + ".hevc")
    clip, frames = facts.stream_facts(b, facts.trace(path + ".hevc"))
    covers(name, clip, facts.slotted(frames))
    rec = facts.record(clip, frames)
    about = [
        f"{name}.facts -- what {name}.hevc holds, for tests of its record and of the HEVC",
        "decoder's command lists. Made by tools/hevc-testdata/make.py, from ffmpeg's trace",
        "of the stream and the stream's own bytes. A pattern a program draws, no footage.",
        *made,
        f"{name}.hevc SHA-256 {hashlib.sha256(b).hexdigest()}",
        f"{name}.record SHA-256 {hashlib.sha256(rec).hexdigest()}",
        "clip: the coded size; the window shown, x y width height. fixed: the record's",
        "bytes from 52, in order, offsets signed. frame: places are offset and length in",
        "the stream as stored; crc is the slice data's CRC-32; refs are slot:order count.",
    ]
    text = facts.facts_text(b, clip, frames, about).encode()
    write(path + ".record", rec)
    write(path + ".facts", text)
    write(path + ".list", oracle.render(text, name + ".facts", b))


def main(args):
    if len(args) != 1:
        print(__doc__, file=sys.stderr)
        return 2
    out = args[0]
    os.makedirs(out, exist_ok=True)
    base, ext = (os.path.join(out, f"{n}.hevc") for n in ("hevc-pattern", "hevc-extended"))
    run("x265", *INPUT, *SETTINGS, "-o", base, input=pattern.clip(FRAMES, WIDTH, HEIGHT, CUT))
    write(ext, extend.extended(read(base), facts.trace(base)))
    if pictures(base) != pictures(ext):
        raise facts.Wrong("the extension changes the pictures")
    x265 = subprocess.run(["x265", "--version"], capture_output=True, text=True).stderr.split("version ")[1].split()[0]
    made = [f"x265 {x265}, ffmpeg {run('ffmpeg', '-version').decode().split()[2]}."]
    finish("hevc-pattern", out, made)
    finish("hevc-extended", out, made + ["hevc-pattern.hevc, with a slice header extension of 4 zero bytes (extend.py)."])
    for name in ("hevc-variants", "hevc-large"):
        b = read(os.path.join(DATA, name + ".facts"))
        write(os.path.join(out, name + ".facts"), b)
        write(os.path.join(out, name + ".list"), oracle.render(b, name + ".facts", variants=True))
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except facts.Wrong as e:
        sys.exit(f"make.py: {e}")
