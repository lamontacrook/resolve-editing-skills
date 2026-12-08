#!/usr/bin/env python3
"""Find and build room tone from production audio. Needs ffmpeg/ffprobe and numpy.

Never modifies the source files. Run on the computer that has the footage.

  analyze  find the steadiest quiet stretches (no speech, no bumps) in one or more files
      python3 roomtone.py analyze --out candidates.json [--avoid speech.json] [--channel N]
                                  [--min-len 1.5] FILE [FILE ...]

  build    stitch chosen stretches into a seamless room tone file of a given length
      python3 roomtone.py build --candidates candidates.json --length 120 --out tone.wav
                                [--top 4] [--pick FILE@START-END ...] [--crossfade 0.4]

--avoid: JSON with speech to skip, either a list of {"file", "start_s", "end_s"} or the
transcripts folder layout from resolve-pull-selects ({"<file name>": [{"start_s","end_s"}]}).
"""
import argparse
import json
import os
import random
import subprocess
import sys

import numpy as np

SR = 48000
WIN = 0.05          # analysis window, seconds
DIGITAL_SILENCE = -85.0


def probe_channels(path):
    out = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "a:0", "-show_entries",
                          "stream=channels", "-of", "csv=p=0", path], capture_output=True, text=True)
    try:
        return int(out.stdout.strip().split("\n")[0])
    except ValueError:
        return 0


def decode(path, channel=None, start=None, dur=None):
    """Mono float32 at 48 kHz. channel=None picks the channel with the most signal."""
    nch = probe_channels(path)
    if nch == 0:
        raise RuntimeError(f"no audio stream: {path}")
    cmd = ["ffmpeg", "-v", "error"]
    if start is not None:
        cmd += ["-ss", f"{start:.3f}"]
    if dur is not None:
        cmd += ["-t", f"{dur:.3f}"]
    cmd += ["-i", path, "-map", "0:a:0", "-ar", str(SR), "-f", "f32le", "-acodec", "pcm_f32le", "-"]
    raw = subprocess.run(cmd, capture_output=True, check=True).stdout
    data = np.frombuffer(raw, dtype=np.float32)
    data = data[: len(data) // nch * nch].reshape(-1, nch)
    if channel is None:
        rms = np.sqrt(np.mean(data.astype(np.float64) ** 2, axis=0) + 1e-20)
        channel = int(np.argmax(rms))
    return data[:, min(channel, nch - 1)].copy(), channel


def window_db(x):
    n = int(SR * WIN)
    k = len(x) // n
    if k == 0:
        return np.array([])
    w = x[: k * n].reshape(k, n).astype(np.float64)
    return 10 * np.log10(np.mean(w ** 2, axis=1) + 1e-20)


def load_avoid(path):
    if not path:
        return {}
    with open(path) as fh:
        data = json.load(fh)
    out = {}
    if isinstance(data, list):
        for s in data:
            out.setdefault(os.path.basename(s["file"]), []).append((float(s["start_s"]), float(s["end_s"])))
    else:
        for name, segs in data.items():
            out[os.path.basename(name)] = [(float(s["start_s"]), float(s["end_s"])) for s in segs]
    return out


def analyze(args):
    avoid = load_avoid(args.avoid)
    results = []
    for path in args.files:
        try:
            x, ch = decode(path, args.channel)
        except Exception as e:  # keep going with the other files
            results.append({"file": path, "error": str(e)})
            continue
        db = window_db(x)
        if len(db) == 0:
            continue
        usable = db > DIGITAL_SILENCE
        for a, b in avoid.get(os.path.basename(path), []):
            usable[max(0, int((a - 0.3) / WIN)): int((b + 0.3) / WIN) + 1] = False
        live = db[usable]
        if len(live) < 10:
            results.append({"file": path, "channel": ch, "candidates": [], "note": "no usable quiet audio"})
            continue
        floor = float(np.percentile(live, 10))
        # quiet = within 4 dB of this file's noise floor
        quiet = usable & (db < floor + 4.0)
        need = int(args.min_len / WIN)
        cands, i = [], 0
        while i < len(db):
            if not quiet[i]:
                i += 1
                continue
            j = i
            while j < len(db) and quiet[j]:
                j += 1
            if j - i >= need:
                seg = db[i:j]
                # split long runs into pieces of up to 6 s, score each
                step = int(6.0 / WIN)
                for s in range(i, j, step):
                    e = min(j, s + step)
                    if e - s < need:
                        continue
                    part = db[s:e]
                    cands.append({
                        "start_s": round(s * WIN + 0.1, 3),
                        "end_s": round(e * WIN - 0.1, 3),
                        "level_db": round(float(np.mean(part)), 1),
                        "steadiness_db": round(float(np.std(part)), 2),
                        "bump_db": round(float(np.max(part) - np.median(part)), 1),
                    })
            i = j
        for c in cands:
            # lower is better: steady, close to the floor, no bumps, longer is better
            c["score"] = round(c["steadiness_db"] + 0.5 * max(0.0, c["level_db"] - floor) + 0.3 * c["bump_db"]
                               - 0.1 * min(6.0, c["end_s"] - c["start_s"]), 3)
        cands.sort(key=lambda c: c["score"])
        results.append({"file": path, "channel": ch, "noise_floor_db": round(floor, 1),
                        "duration_s": round(len(x) / SR, 2), "candidates": cands[: args.keep]})
    best = sorted(((c["score"], r["file"], c) for r in results for c in r.get("candidates", [])), key=lambda t: t[0])
    summary = [{"file": f, "channel": next(r["channel"] for r in results if r["file"] == f), **c} for _, f, c in best[:10]]
    out = {"files": results, "best": summary}
    with open(args.out, "w") as fh:
        json.dump(out, fh, indent=2)
    print(f"Wrote {args.out}")
    print(f"{sum(len(r.get('candidates', [])) for r in results)} quiet stretches in {len(results)} file(s). Best:")
    for c in summary[:5]:
        print(f"  {os.path.basename(c['file'])}  {c['start_s']:.1f}-{c['end_s']:.1f}s  "
              f"level {c['level_db']} dBFS  steadiness {c['steadiness_db']} dB  score {c['score']}")
    if not summary:
        print("  none found. Try a lower --min-len, other files, or a dedicated room tone recording.")


def equal_power(n):
    t = np.linspace(0, np.pi / 2, n, dtype=np.float64)
    return np.sin(t), np.cos(t)


def build(args):
    pieces = []
    for p in args.pick or []:
        f, rng = p.rsplit("@", 1)
        a, b = (float(v) for v in rng.split("-"))
        pieces.append((f, a, b, args.channel))
    if args.candidates:
        with open(args.candidates) as fh:
            best = json.load(fh)["best"]
        for c in best[: args.top]:
            pieces.append((c["file"], c["start_s"], c["end_s"], c.get("channel")))
    if not pieces:
        sys.exit("Nothing to build from: give --candidates or --pick.")

    clips = []
    for f, a, b, ch in pieces:
        x, _ = decode(f, ch, start=a, dur=b - a)
        if len(x) > SR * 0.5:
            clips.append(x.astype(np.float64))
    if not clips:
        sys.exit("The chosen stretches are too short.")

    target_len = int(args.length * SR)
    xf = int(args.crossfade * SR)
    fade_in, fade_out = equal_power(xf)
    rng = random.Random(7)
    out = np.zeros(0, dtype=np.float64)
    used = []
    order = list(range(len(clips)))
    while len(out) < target_len:
        rng.shuffle(order)
        for k in order:
            seg = clips[k]
            if rng.random() < 0.5:       # reversed noise sounds the same and hides repeats
                seg = seg[::-1]
            if len(out) == 0:
                out = seg.copy()
            else:
                n = min(xf, len(seg) // 2, len(out) // 2)
                fi, fo = equal_power(n) if n != xf else (fade_in, fade_out)
                out[-n:] = out[-n:] * fo + seg[:n] * fi
                out = np.concatenate([out, seg[n:]])
            used.append(k)
            if len(out) >= target_len:
                break
    out = out[:target_len]
    # gentle fade at both ends so the file can start and stop anywhere
    edge = min(int(0.05 * SR), len(out) // 4)
    out[:edge] *= np.linspace(0, 1, edge)
    out[-edge:] *= np.linspace(1, 0, edge)

    level = float(10 * np.log10(np.mean(out ** 2) + 1e-20))
    os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
    pcm = (np.clip(out, -1, 1) * 8388607).astype(np.int32)
    b = pcm.astype("<i4").tobytes()
    b24 = b"".join(b[i:i + 3] for i in range(0, len(b), 4))
    with open(args.out, "wb") as fh:
        fh.write(wav_header(len(b24)))
        fh.write(b24)
    meta = {"file": os.path.abspath(args.out), "length_s": args.length, "level_db": round(level, 1),
            "sources": [{"file": f, "start_s": a, "end_s": bb} for f, a, bb, _ in pieces]}
    with open(os.path.splitext(args.out)[0] + ".json", "w") as fh:
        json.dump(meta, fh, indent=2)
    print(f"Wrote {args.out}: {args.length:.1f} s, mono 48 kHz 24-bit, level {level:.1f} dBFS")
    print(f"Built from {len(clips)} stretch(es); details in {os.path.splitext(args.out)[0]}.json")


def wav_header(nbytes, ch=1, bits=24):
    import struct
    br = SR * ch * bits // 8
    return (b"RIFF" + struct.pack("<I", 36 + nbytes) + b"WAVEfmt " + struct.pack("<IHHIIHH", 16, 1, ch, SR, br, ch * bits // 8, bits)
            + b"data" + struct.pack("<I", nbytes))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    a = sub.add_parser("analyze")
    a.add_argument("files", nargs="+")
    a.add_argument("--out", required=True)
    a.add_argument("--avoid")
    a.add_argument("--channel", type=int)
    a.add_argument("--min-len", type=float, default=1.5)
    a.add_argument("--keep", type=int, default=5)
    b = sub.add_parser("build")
    b.add_argument("--candidates")
    b.add_argument("--pick", action="append")
    b.add_argument("--top", type=int, default=4)
    b.add_argument("--channel", type=int)
    b.add_argument("--length", type=float, required=True)
    b.add_argument("--crossfade", type=float, default=0.4)
    b.add_argument("--out", required=True)
    args = ap.parse_args()
    analyze(args) if args.cmd == "analyze" else build(args)


if __name__ == "__main__":
    main()
