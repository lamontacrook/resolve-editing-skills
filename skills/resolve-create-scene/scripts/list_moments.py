# List the moments on a selects timeline, so a scene can be planned from them.
# Paste into the Resolve scripting tool (run_script) with SETTINGS filled in. `project` is
# provided by the tool. Changes nothing.
# A "moment" is one marker with a duration: the selects skill adds one per quote and per
# visual moment. With no such markers, each run of clips on the lowest video track is a moment.

SETTINGS = {
    "timeline": "",        # selects timeline name; empty = the timeline that is open now
}

tl = None
if SETTINGS["timeline"]:
    for i in range(1, project.GetTimelineCount() + 1):
        t = project.GetTimelineByIndex(i)
        if t.GetName() == SETTINGS["timeline"]:
            tl = t
else:
    tl = project.GetCurrentTimeline()
if tl is None:
    result = {"error": "timeline not found", "timelines": [project.GetTimelineByIndex(i).GetName() for i in range(1, project.GetTimelineCount() + 1)]}
else:
    S = tl.GetStartFrame()
    fps = float(tl.GetSettings().get("timelineFrameRate") or 24)
    tracks = {"video": [], "audio": []}
    items = []
    for kind in ("video", "audio"):
        for ti in range(1, tl.GetTrackCount(kind) + 1):
            tracks[kind].append({"index": ti, "name": tl.GetTrackName(kind, ti), "enabled": tl.GetIsTrackEnabled(kind, ti)})
            for it in tl.GetItemListInTrack(kind, ti) or []:
                if it.GetMediaPoolItem():
                    items.append((kind, ti, int(it.GetStart()) - S, int(it.GetEnd()) - S, it.GetName(), bool(it.GetClipEnabled())))

    def covering(a, b):
        out = []
        for kind, ti, s, e, name, en in items:
            if s < b and e > a:
                out.append({"track": kind[0].upper() + str(ti), "clip": name, "enabled": en, "covers": [max(a, s), min(b, e)]})
        return out

    moments = []
    for frame, m in sorted((tl.GetMarkers() or {}).items()):
        a = int(frame)
        b = a + max(1, int(m.get("duration", 1)))
        if b - a < 2:
            continue                      # point markers are notes, not moments
        moments.append({"in": a, "out": b, "seconds": round((b - a) / fps, 1), "color": m.get("color"),
                        "name": m.get("name"), "note": m.get("note"), "clips": covering(a, b)})
    source = "markers"
    if not moments:
        source = "clip runs (no duration markers on this timeline)"
        v1 = sorted((s, e) for kind, ti, s, e, name, en in items if kind == "video" and ti == 1)
        for s, e in v1:
            if moments and s <= moments[-1]["out"]:
                moments[-1]["out"] = max(moments[-1]["out"], e)
            else:
                moments.append({"in": s, "out": e})
        for m in moments:
            m.update({"seconds": round((m["out"] - m["in"]) / fps, 1), "color": None, "name": None, "note": None,
                      "clips": covering(m["in"], m["out"])})
    result = {"timeline": tl.GetName(), "fps": fps, "frames": tl.GetEndFrame() - S, "tracks": tracks,
              "moments_from": source, "moments": moments}
