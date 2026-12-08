# Level dialogue clips on the current DaVinci Resolve timeline to a loudness target.
# For the `run_script` tool (sandboxed Python, `resolve` and `project` pre-injected).
# Edit SETTINGS, run, read `result`. Needs DaVinci Resolve Studio 21 or later.
#
# Modes
#   "dry_run"  measure and report the gain each clip would get; changes nothing
#   "apply"    set clip volume (Inspector > Audio > Volume); returns an undo map and
#              stores the target on the timeline so later runs reuse it
#   "undo"     put back the volumes in SETTINGS["undo"] (the map "apply" returned)
#
# Long timelines: run_script stops after 60 s. Start with "offset": 0 and rerun with the
# returned "next_offset" until it is None, passing the returned "undo" map along.

SETTINGS = {
    "mode": "dry_run",
    "target_lufs": None,              # None = the target stored on this timeline, else -23.0
    "standard": "ITU-R BS.1770-4",    # from timeline.GetNormalizeAudioModes(), not the peak-only modes
    "peak_ceiling": -1.0,             # boosts never push a clip's true peak above this (dBTP)
    "max_boost_db": 12.0,             # bigger boosts are capped and flagged
    "max_cut_db": 24.0,
    "silent_below_lufs": -60.0,       # quieter than this: no usable audio, left alone and flagged
    "suspect_below_lufs": -45.0,      # quieter than this: probably mostly silence or the wrong channel; left alone, flagged
    "min_change_db": 0.5,             # smaller changes are skipped
    "tracks": None,                   # audio track numbers to use; None = every enabled, unlocked track not skipped by name
    "skip_names": ["music", "score", "sfx", "fx", "room tone", "roomtone", "room-tone", "ambience", "ambient", "atmos", "wild"],
                                      # tracks AND clips whose name contains one of these are left alone
    "item_ids": None,                 # only these TimelineItem unique ids (clips just added); None = all
    "group_linked": True,             # one gain per linked group, so a clip's channels keep their balance
    "offset": 0,
    "batch_size": 40,                 # groups per run
    "undo": {},                       # {item unique id: previous AudioVolume}
    "fader_mode": None,               # from the previous batch's result; None = learn it
}

S = SETTINGS
META_KEY = "levelAudio.targetLUFS"
DEFAULT_TARGET = -23.0


def vol(item):
    try:
        return float(item.GetProperty("AudioVolume"))
    except (TypeError, ValueError):
        return 0.0


def skipped_name(name):
    n = (name or "").lower()
    return any(k in n for k in S["skip_names"])


def stored_target(tl):
    mpi = tl.GetMediaPoolItem()
    if mpi is None:
        return None
    try:
        v = mpi.GetThirdPartyMetadata(META_KEY)
        return float(v) if v not in (None, "") else None
    except (TypeError, ValueError):
        return None


def main():
    tl = project.GetCurrentTimeline()
    if tl is None:
        return {"error": "No timeline is open."}
    if not hasattr(tl, "NormalizeAudioLevel"):
        return {"error": "This Resolve has no audio-level scripting. DaVinci Resolve Studio 21 or later is needed."}

    if S["mode"] == "undo":
        ids = list(S["undo"].keys())
        items = tl.GetItemsByUniqueIds(ids) if ids else []
        restored, failed = 0, []
        for uid, item in zip(ids, items):
            if item is not None and item.SetProperty("AudioVolume", float(S["undo"][uid])):
                restored += 1
            else:
                failed.append(uid)
        return {"mode": "undo", "timeline": tl.GetName(), "restored": restored, "not_restored": failed}

    saved = stored_target(tl)
    target = S["target_lufs"] if S["target_lufs"] is not None else (saved if saved is not None else DEFAULT_TARGET)

    # Tracks to work on
    tracks, skipped = [], []
    for t in range(1, tl.GetTrackCount("audio") + 1):
        name = tl.GetTrackName("audio", t) or ""
        if S["tracks"] is not None:
            if t in S["tracks"]:
                tracks.append(t)
            else:
                skipped.append(f"A{t} {name} (not selected)")
        elif not tl.GetIsTrackEnabled("audio", t):
            skipped.append(f"A{t} {name} (muted/disabled)")
        elif tl.GetIsTrackLocked("audio", t):
            skipped.append(f"A{t} {name} (locked)")
        elif skipped_name(name):
            skipped.append(f"A{t} {name}")
        else:
            tracks.append(t)

    wanted = set(S["item_ids"]) if S["item_ids"] else None
    items, track_of, skipped_clips = {}, {}, []
    for t in tracks:
        for it in tl.GetItemListInTrack("audio", t) or []:
            uid = it.GetUniqueId()
            if wanted is not None and uid not in wanted:
                continue
            if skipped_name(it.GetName()):
                skipped_clips.append(f"{it.GetName()} (A{t})")
                continue
            items[uid] = it
            track_of[uid] = t

    # Linked audio items share one gain
    groups, seen = [], set()
    for uid in sorted(items, key=lambda u: (items[u].GetStart(), track_of[u])):
        if uid in seen:
            continue
        group = [uid]
        if S["group_linked"]:
            for li in items[uid].GetLinkedItems() or []:
                lid = li.GetUniqueId()
                if lid in items and lid not in seen and lid != uid:
                    group.append(lid)
        seen.update(group)
        groups.append(group)

    start = int(S["offset"])
    batch = groups[start:start + int(S["batch_size"])]
    fps = float(tl.GetSetting("timelineFrameRate") or 24)
    tc_start = tl.GetStartFrame()
    undo = dict(S["undo"])
    rows, flagged = [], 0
    fader = {"mode": S.get("fader_mode")}             # "pre", "post" or None (learned on first change)

    for group in batch:
        meas = {}
        for uid in group:
            lv = items[uid].AnalyzeAudioLevels(S["standard"]) or {}
            meas[uid] = (float(lv.get("Integrated", -100.0)), float(lv.get("TruePeak", -100.0)), vol(items[uid]))
        first = items[group[0]]
        row = {"clip": first.GetName(), "tracks": ",".join(f"A{track_of[u]}" for u in group),
               "at_s": round((first.GetStart() - tc_start) / fps, 1), "ids": group}
        live = {u: m for u, m in meas.items() if m[0] > S["silent_below_lufs"]}
        if not live:
            row.update(status="FLAG: no usable audio, left alone", loudness=round(max(m[0] for m in meas.values()), 1))
            rows.append(row)
            flagged += 1
            continue

        ref = max(live, key=lambda u: live[u][0])         # loudest channel sets the gain
        integ = live[ref][0]
        peak = max(m[1] for m in live.values())
        delta, notes = target - integ, []
        if integ < S["suspect_below_lufs"]:
            row.update(loudness=round(integ, 1), true_peak=round(peak, 1), gain_db=0.0,
                       status="FLAG: very quiet, probably mostly silence or the wrong channel; left alone")
            rows.append(row)
            flagged += 1
            continue
        if delta > S["max_boost_db"]:
            delta = S["max_boost_db"]
            notes.append(f"FLAG: boost capped at +{S['max_boost_db']:g} dB")
        if delta < -S["max_cut_db"]:
            delta = -S["max_cut_db"]
            notes.append(f"FLAG: cut capped at -{S['max_cut_db']:g} dB")
        if delta > 0 and peak + delta > S["peak_ceiling"]:
            delta = max(0.0, S["peak_ceiling"] - peak)    # limit the boost, never turn it into a cut
            notes.append("FLAG: loud peaks limit the boost; try Dialogue Leveler on this clip")
        if abs(delta) < S["min_change_db"]:
            delta = 0.0
        row.update(loudness=round(integ, 1), true_peak=round(peak, 1), volume_now=round(live[ref][2], 1),
                   gain_db=round(delta, 1), would_reach=round(integ + delta, 1))
        row["status"] = "; ".join(notes) if notes else ("at target" if delta == 0 else "ok")
        flagged += 1 if notes else 0

        if S["mode"] == "apply" and delta != 0:
            ok = True
            for uid in group:
                old = meas[uid][2]
                undo.setdefault(uid, old)
                if not items[uid].SetProperty("AudioVolume", max(-100.0, min(30.0, old + delta))):
                    ok = False
            # Learn whether AnalyzeAudioLevels includes clip volume (post-fader) or not.
            after = float((items[ref].AnalyzeAudioLevels(S["standard"]) or {}).get("Integrated", -100.0))
            if fader["mode"] is None and abs(delta) >= 1.0:
                fader["mode"] = "post" if abs(after - integ) > 0.5 * abs(delta) else "pre"
            if fader["mode"] == "pre" and live[ref][2] != 0:
                # The measurement ignored the existing volume, so the gain is from source level.
                for uid in group:
                    items[uid].SetProperty("AudioVolume", max(-100.0, min(30.0, meas[uid][2] - live[ref][2] + delta)))
                row["note"] = "existing clip volume replaced (analysis is pre-fader)"
            row["applied"] = ok
            if not ok:
                row["status"] = "FLAG: could not set volume"
                flagged += 1
        rows.append(row)

    if S["mode"] == "apply":
        mpi = tl.GetMediaPoolItem()
        if mpi is not None:
            mpi.SetThirdPartyMetadata({META_KEY: str(target)})

    nxt = start + len(batch)
    return {
        "mode": S["mode"],
        "timeline": tl.GetName(),
        "target_lufs": target,
        "target_source": "settings" if S["target_lufs"] is not None else ("stored on timeline" if saved is not None else "default"),
        "standard": S["standard"],
        "tracks_used": [f"A{t} {tl.GetTrackName('audio', t)}" for t in tracks],
        "tracks_skipped": skipped,
        "clips_skipped_by_name": skipped_clips,
        "groups_total": len(groups),
        "flagged_in_batch": flagged,
        "rows": rows,
        "next_offset": nxt if nxt < len(groups) else None,
        "fader_mode": fader["mode"],                  # pass back as SETTINGS["fader_mode"] in the next batch
        "undo": undo,
    }


result = main()
