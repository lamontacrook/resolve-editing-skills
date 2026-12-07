# Put a room tone file on its own track in the current DaVinci Resolve timeline.
# For the `run_script` tool (sandboxed Python, `resolve` and `project` pre-injected).
# Edit SETTINGS, run, read `result`. Needs DaVinci Resolve Studio.
#
# Modes
#   "plan"    work out where tone goes and at what level; changes nothing
#   "apply"   import the tone, add a "Room Tone" audio track, place the tone, set its level
#   "retire"  undo without deleting: disable the room tone track and rename it "...-DELETE"
#
# Placement
#   "gaps"  fill silences between dialogue clips, overlapping each side slightly (default)
#   "bed"   one continuous layer from the first to the last dialogue clip, a few dB lower

SETTINGS = {
    "mode": "plan",
    "tones": [                        # one entry per location; times in seconds from the timeline start
        {"file": "/path/to/_logs/room_tone/location_roomtone.wav", "from_s": None, "to_s": None,
         "source_files": []},         # files the tone came from (its .json "sources"), used to match level
    ],
    "placement": "gaps",
    "dialogue_tracks": None,          # audio track numbers holding dialogue; None = enabled tracks not named music/sfx/room tone...
    "skip_names": ["music", "score", "sfx", "fx", "room tone", "roomtone", "room-tone", "ambience", "ambient", "atmos", "wild"],
    "track_name": "Room Tone",
    "bin_name": "Room Tone",
    "min_gap_s": 0.04,                # ignore gaps shorter than this
    "overlap_s": 0.25,                # extend each fill under the neighbouring clips
    "bed_offset_db": -6.0,            # bed sits this far below the matched level
    "volume_db": None,                # None = match the gain the leveling gave the dialogue
}

S = SETTINGS


def median(v):
    v = sorted(v)
    if not v:
        return 0.0
    m = len(v) // 2
    return v[m] if len(v) % 2 else (v[m - 1] + v[m]) / 2


def skipped_name(name):
    n = (name or "").lower()
    return any(k in n for k in S["skip_names"])


def vol(item):
    try:
        return float(item.GetProperty("AudioVolume"))
    except (TypeError, ValueError):
        return 0.0


def main():
    tl = project.GetCurrentTimeline()
    if tl is None:
        return {"error": "No timeline is open."}
    fps = float(tl.GetSetting("timelineFrameRate") or 24)
    t0 = tl.GetStartFrame()
    na = tl.GetTrackCount("audio")
    existing = [t for t in range(1, na + 1) if (tl.GetTrackName("audio", t) or "").strip().lower() == S["track_name"].lower()]

    if S["mode"] == "retire":
        done = []
        for t in existing:
            tl.SetTrackEnable("audio", t, False)
            tl.SetTrackName("audio", t, S["track_name"] + "-DELETE")
            done.append(t)
        return {"mode": "retire", "tracks_retired": [f"A{t}" for t in done]}

    # Dialogue tracks and their clips
    if S["dialogue_tracks"] is not None:
        dtracks = list(S["dialogue_tracks"])
    else:
        dtracks = [t for t in range(1, na + 1)
                   if tl.GetIsTrackEnabled("audio", t) and not skipped_name(tl.GetTrackName("audio", t))]
    # Room tone already on the timeline (clips named room tone on any enabled track) counts as filled
    covered = []
    for t in range(1, na + 1):
        if not tl.GetIsTrackEnabled("audio", t):
            continue
        for it in tl.GetItemListInTrack("audio", t) or []:
            n = (it.GetName() or "").lower()
            if any(k in n for k in ("room tone", "roomtone", "room-tone")):
                covered.append((it.GetStart(), it.GetEnd()))
    dialog = []
    for t in dtracks:
        for it in tl.GetItemListInTrack("audio", t) or []:
            if skipped_name(it.GetName()):
                continue
            mpi = it.GetMediaPoolItem()
            path = mpi.GetClipProperty("File Path") if mpi else ""
            dialog.append((it.GetStart(), it.GetEnd(), vol(it), path))
    if not dialog:
        return {"error": "No dialogue clips found. Set dialogue_tracks."}

    plans = []
    for tone in S["tones"]:
        lo = t0 + int(round(tone["from_s"] * fps)) if tone.get("from_s") is not None else -10 ** 12
        hi = t0 + int(round(tone["to_s"] * fps)) if tone.get("to_s") is not None else 10 ** 12
        inr = sorted(d for d in dialog if d[1] > lo and d[0] < hi)
        if not inr:
            plans.append({"file": tone["file"], "error": "no dialogue in this range"})
            continue
        # union of dialogue intervals, then the gaps between them
        spans = []
        for s, e, _, _ in inr:
            s, e = max(s, lo), min(e, hi)
            if spans and s <= spans[-1][1]:
                spans[-1][1] = max(spans[-1][1], e)
            else:
                spans.append([s, e])
        ov = int(round(S["overlap_s"] * fps))
        if S["placement"] == "bed":
            fills = [(spans[0][0], spans[-1][1])]
        else:
            fills = []
            for (a, b), (c, d) in zip(spans, spans[1:]):
                if c - b >= S["min_gap_s"] * fps:
                    fills.append((max(spans[0][0], b - ov), min(spans[-1][1], c + ov)))
        # take out stretches that existing room tone already covers
        trimmed, already = [], 0
        for s, e in fills:
            pieces = [(s, e)]
            for cs, ce in covered:
                nxt = []
                for a, b in pieces:
                    if ce <= a or cs >= b:
                        nxt.append((a, b))
                        continue
                    already += min(b, ce) - max(a, cs)
                    if cs > a:
                        nxt.append((a, cs))
                    if ce < b:
                        nxt.append((ce, b))
                pieces = nxt
            trimmed += [(a, b) for a, b in pieces if b - a >= max(1, S["min_gap_s"] * fps)]
        fills = trimmed
        srcs = set(tone.get("source_files") or [])
        gains = [g for _, _, g, p in inr if p in srcs] or [g for _, _, g, _ in inr]
        level = S["volume_db"] if S["volume_db"] is not None else median(gains)
        if S["placement"] == "bed":
            level += S["bed_offset_db"]
        plans.append({"file": tone["file"], "fills": fills, "volume_db": round(level, 1),
                      "seconds": round(sum(e - s for s, e in fills) / fps, 1),
                      "already_covered_s": round(already / fps, 1)})

    summary = {
        "timeline": tl.GetName(),
        "placement": S["placement"],
        "dialogue_tracks": [f"A{t} {tl.GetTrackName('audio', t)}" for t in dtracks],
        "existing_room_tone_tracks": [f"A{t}" for t in existing],
        "existing_room_tone_clips": len(covered),
        "plans": [{k: v for k, v in p.items() if k != "fills"} | {"pieces": len(p.get("fills", [])),
                   "first_fills_s": [[round((s - t0) / fps, 2), round((e - t0) / fps, 2)] for s, e in p.get("fills", [])[:8]]}
                  for p in plans],
    }
    if S["mode"] != "apply":
        summary["mode"] = "plan"
        return summary
    if existing:
        return {"error": f"A '{S['track_name']}' track already exists ({', '.join('A%d' % t for t in existing)}). "
                         "Retire it first (mode 'retire') or use another track_name.", **summary}

    # Import tones into their own bin
    mp = project.GetMediaPool()
    root = mp.GetRootFolder()
    folder = next((f for f in root.GetSubFolderList() or [] if f.GetName() == S["bin_name"]), None) or mp.AddSubFolder(root, S["bin_name"])
    mp.SetCurrentFolder(folder)

    if not tl.AddTrack("audio", "mono"):
        return {"error": "Could not add an audio track.", **summary}
    ti = tl.GetTrackCount("audio")
    tl.SetTrackName("audio", ti, S["track_name"])

    placed = []
    for p in plans:
        if "error" in p or not p["fills"]:
            continue
        imported = mp.ImportMedia([p["file"]]) or []
        if not imported:
            p["error"] = "import failed (check the path)"
            continue
        mpi = imported[0]
        cfps = float(mpi.GetClipProperty("FPS") or fps)
        cframes = int(float(mpi.GetClipProperty("Frames") or 0))
        if cframes <= 0:
            p["error"] = "could not read the tone's length"
            continue
        cursor = 0
        for s, e in p["fills"]:
            rec = s
            while rec < e:
                need_tl = e - rec
                need_src = int(round(need_tl / fps * cfps))
                if cursor >= cframes - 2:
                    cursor = 0
                take = min(need_src, cframes - cursor)
                got = mp.AppendToTimeline([{"mediaPoolItem": mpi, "startFrame": cursor, "endFrame": cursor + take,
                                            "mediaType": 2, "trackIndex": ti, "recordFrame": rec}]) or []
                for it in got:
                    it.SetProperty("AudioVolume", max(-100.0, min(30.0, p["volume_db"])))
                    placed.append(it.GetUniqueId())
                if not got:
                    p["error"] = f"append failed at {round((rec - t0) / fps, 2)} s"
                    break
                rec += int(round(take / cfps * fps))
                cursor += take
    summary.update(mode="apply", track=f"A{ti} {S['track_name']}", items_placed=len(placed), item_ids=placed,
                   errors=[p["error"] for p in plans if "error" in p])
    return summary


result = main()
