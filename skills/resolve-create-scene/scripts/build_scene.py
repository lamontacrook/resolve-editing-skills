# Build a scene timeline from chosen ranges of a selects timeline.
# Paste into the Resolve scripting tool (run_script) with SETTINGS filled in. `project` and
# `resolve` are provided by the tool. The selects timeline is only read. A new timeline is
# created; nothing existing is changed.
#
# mode "stacked": every camera angle and every audio item in each range, on the same tracks
#   and in sync, as on the selects timeline (disabled items stay disabled).
# mode "single": one picture per moment (the moment's "video_track", else the lowest enabled
#   angle) on V1, with the audio that is enabled on the selects timeline.
# Run with "dry_run": True first: it returns what would be placed without creating anything.
import math

SETTINGS = {
    "source": "",          # selects timeline name
    "name": "",            # new timeline name; must not exist yet
    "mode": "stacked",     # "stacked" or "single"
    "gap": 0,              # frames of black between moments
    "dry_run": True,
    "moments": [
        # {"in": 0, "out": 240, "title": "Marker name", "note": "Marker note",
        #  "color": "Blue", "video_track": 1}   # in/out: frames from the selects timeline start
    ],
}


def find(name):
    for i in range(1, project.GetTimelineCount() + 1):
        t = project.GetTimelineByIndex(i)
        if t.GetName() == name:
            return t
    return None


def fail(msg):
    return {"error": msg}


def run():
    src = find(SETTINGS["source"])
    if src is None:
        return fail("source timeline not found: %r" % SETTINGS["source"])
    if not SETTINGS["name"] or find(SETTINGS["name"]) is not None:
        return fail("give a new, unused timeline name")
    if SETTINGS["mode"] not in ("stacked", "single"):
        return fail('mode must be "stacked" or "single"')
    if not SETTINGS["moments"]:
        return fail("no moments given")
    single = SETTINGS["mode"] == "single"
    S = src.GetStartFrame()
    tl_fps = float(src.GetSettings().get("timelineFrameRate") or 24)
    nv, na = src.GetTrackCount("video"), src.GetTrackCount("audio")

    def ratio(mpi):
        try:
            f = float(mpi.GetClipProperty("FPS") or 0)
        except (TypeError, ValueError):
            f = 0
        return f / tl_fps if f > 0 else 1.0

    # 1. work out the pieces
    pieces, skipped, rec, plan = [], [], 0, []
    for n, m in enumerate(SETTINGS["moments"]):
        a, b = int(m["in"]) + S, int(m["out"]) + S
        if b - a < 2:
            skipped.append("moment %d: shorter than 2 frames" % (n + 1))
            continue
        vtracks = list(range(1, nv + 1))
        if single:
            want = m.get("video_track")
            if not want:
                for ti in vtracks:
                    if any(it.GetStart() < b and it.GetEnd() > a and it.GetClipEnabled() and it.GetMediaPoolItem()
                           for it in src.GetItemListInTrack("video", ti) or []):
                        want = ti
                        break
            vtracks = [want] if want else []
        got = 0
        for kind, tracks in (("video", vtracks), ("audio", list(range(1, na + 1)))):
            for ti in tracks:
                for it in src.GetItemListInTrack(kind, ti) or []:
                    if not (it.GetStart() < b and it.GetEnd() > a):
                        continue
                    mpi = it.GetMediaPoolItem()
                    if not mpi:
                        skipped.append("moment %d: %s on %s%d is not a media clip (title, generator or transition)" % (n + 1, it.GetName(), kind[0].upper(), ti))
                        continue
                    if single and kind == "audio" and not it.GetClipEnabled():
                        continue
                    x0, x1 = max(a, int(it.GetStart())), min(b, int(it.GetEnd()))
                    d = x1 - x0
                    if d < 2:
                        continue
                    r = ratio(mpi)
                    s_in = it.GetSourceStartFrame() + int(round((x0 - int(it.GetStart())) * r))
                    pieces.append({"moment": n, "kind": kind, "src_track": ti,
                                   "track": 1 if (single and kind == "video") else ti,
                                   "item": it, "mpi": mpi, "start": s_in, "end": s_in + int(math.ceil(d * r)),
                                   "rec": rec + (x0 - a), "dur": d, "enabled": bool(it.GetClipEnabled())})
                    got += 1
        if not got:
            skipped.append("moment %d: nothing on the selects timeline in that range" % (n + 1))
            continue
        plan.append({"moment": n + 1, "rec": rec, "frames": b - a, "title": m.get("title", "")})
        rec += (b - a) + int(SETTINGS["gap"])
    total = rec - int(SETTINGS["gap"]) if plan else 0
    summary = {"name": SETTINGS["name"], "mode": SETTINGS["mode"], "moments": plan, "pieces": len(pieces),
               "frames": total, "seconds": round(total / tl_fps, 1), "skipped": skipped}
    if SETTINGS["dry_run"] or not pieces:
        summary["built"] = False
        summary["placed"] = [[p["moment"] + 1, p["kind"][0].upper() + str(p["track"]), p["item"].GetName(), p["rec"], p["dur"], p["enabled"]] for p in pieces]
        return summary

    # 2. create the timeline with the same tracks
    mp = project.GetMediaPool()
    new = mp.CreateEmptyTimeline(SETTINGS["name"])
    if not new:
        return fail("could not create the timeline")
    project.SetCurrentTimeline(new)
    new.SetStartTimecode(src.GetStartTimecode())
    N0 = new.GetStartFrame()
    for ti in range(new.GetTrackCount("video") + 1, (1 if single else nv) + 1):
        new.AddTrack("video")
    for ti in range(new.GetTrackCount("audio") + 1, na + 1):
        new.AddTrack("audio", src.GetTrackSubType("audio", ti) or "mono")
    if not single:
        for ti in range(1, nv + 1):
            new.SetTrackName("video", ti, src.GetTrackName("video", ti))
    for ti in range(1, na + 1):
        new.SetTrackName("audio", ti, src.GetTrackName("audio", ti))

    def audio_ids():
        return {x.GetUniqueId() for ti in range(1, new.GetTrackCount("audio") + 1) for x in new.GetItemListInTrack("audio", ti) or []}

    # 3. place the pieces: all video, then audio from the lowest track up
    failed, placed = [], {}
    for p in sorted(pieces, key=lambda q: (q["kind"] != "video", q["track"], q["rec"])):
        info = {"mediaPoolItem": p["mpi"], "startFrame": p["start"], "endFrame": p["end"], "trackIndex": p["track"],
                "recordFrame": N0 + p["rec"], "mediaType": 1 if p["kind"] == "video" else 2}
        before = audio_ids() if p["kind"] == "audio" else None
        got = [x for x in (mp.AppendToTimeline([info]) or []) if x]
        keep = got[0] if got else None
        if p["kind"] == "audio":
            # A clip with several audio channels can land as one item per channel on the tracks
            # above. Keep one, give it the channel the selects timeline uses, remove the rest.
            fresh = [x for ti in range(1, new.GetTrackCount("audio") + 1) for x in new.GetItemListInTrack("audio", ti) or [] if x.GetUniqueId() not in before]
            on_track = [x for x in fresh if x.GetTrackTypeAndIndex()[1] == p["track"]]
            keep = (on_track or fresh or [None])[0]
            extra = [x for x in fresh if keep is not None and x.GetUniqueId() != keep.GetUniqueId()]
            if extra:
                new.DeleteClips(extra, False)
            if keep is not None:
                keep.SetSourceAudioChannelMapping(p["item"].GetSourceAudioChannelMapping())
                if keep.GetTrackTypeAndIndex()[1] != p["track"]:
                    keep.SetPosition({"trackIndex": p["track"]}, False)
                vol = (p["item"].GetProperties() or {}).get("AudioVolume")
                if vol:
                    keep.SetProperties({"AudioVolume": vol})
        if keep is None:
            failed.append("%s%d %s at %d" % (p["kind"][0].upper(), p["track"], p["item"].GetName(), p["rec"]))
            continue
        if not p["enabled"]:
            keep.SetClipEnabled(False)
        placed.setdefault((p["moment"], p["mpi"].GetName()), []).append(keep)
    # 4. link picture and sound that come from the same clip in the same moment
    for group in placed.values():
        if len(group) > 1:
            new.SetClipsLinked(group, True)
    # 5. tidy and mark
    for ti in range(new.GetTrackCount("audio"), na, -1):
        if not (new.GetItemListInTrack("audio", ti) or []):
            new.DeleteTrack("audio", ti)
    for q, m in zip(plan, [SETTINGS["moments"][x["moment"] - 1] for x in plan]):
        new.AddMarker(q["rec"] + (1 if q["rec"] == 0 else 0), m.get("color") or "Blue", (m.get("title") or "Moment %d" % q["moment"])[:80],
                      m.get("note") or "", max(1, q["frames"] - 2))
    summary.update({"built": True, "failed": failed, "end_frames": new.GetEndFrame() - N0,
                    "tracks": [new.GetTrackCount("video"), new.GetTrackCount("audio")],
                    "saved": bool(resolve.GetProjectManager().SaveProject())})
    return summary


result = run()
