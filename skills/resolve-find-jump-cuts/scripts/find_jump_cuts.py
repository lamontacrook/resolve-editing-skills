# Find jump cuts on the current DaVinci Resolve timeline.
# For the `run_script` tool (sandboxed Python, `resolve` and `project` pre-injected).
# Edit SETTINGS, run, read `result`. Needs DaVinci Resolve Studio.
#
# This lists hard cuts the viewer sees (the top clip changes) where the clip before and the
# clip after come from the same source clip and the source time skips. Whether such a cut is
# a jump cut (same framing, time removed) is decided by eye; see SKILL.md. A skip that
# sits under a clip on a higher track is listed as `handled`. Cuts between two different
# clips that may be the same setup are returned as `candidates` for a check by eye; this
# script cannot see the picture, and it treats every clip on a higher track as covering the
# whole frame.
#
# Modes
#   "report"  list the cuts; changes nothing
#   "mark"    report, and add one timeline marker per visible jump cut (replaces the
#             markers this script added before; never touches other markers). Pass the
#             verdicts from the check by eye in "verdicts" so cuts that read as a new shot
#             are not marked.
#   "clear"   remove the markers this script added
#
# Long timelines: run_script has a time limit. If it stops early, pass "range" to scan the
# timeline in parts.

SETTINGS = {
    "mode": "report",
    "tracks": None,              # video track numbers to scan; None = every enabled video track
    "range": None,               # [first, last] frame offsets from the timeline start; None = all
    "min_skip_frames": 1,        # source skips smaller than this are treated as continuous
    "glitch_below_s": 1.0,       # a forward skip shorter than this reads as a glitch, not a jump
    "cover_frames": 2,           # a cutaway must reach this many frames either side of the cut
    "ignore_text": "intentional",  # a marker at the cut whose name or note contains this hides the cut
    "marker_color": "Red",       # clear jump cuts, and every cut when no verdicts are given
    "unsure_color": "Yellow",    # cuts judged "check"
    "verdicts": {},              # {frame offset: "clear" | "check" | "ok"} from the check by eye;
                                 # "ok" (reads as a new shot) is not marked
    "candidates": True,          # also list different-clip cuts that may be the same setup
}

S = SETTINGS
TAG = "jumpcut|"                 # customData prefix of the markers this script owns

tl = project.GetCurrentTimeline()
T0 = tl.GetStartFrame()
FPS = float(tl.GetSetting("timelineFrameRate"))
RFPS = int(round(FPS))


def tc(frame):
    # non-drop timecode of an absolute timeline frame
    f = int(frame)
    return "%02d:%02d:%02d:%02d" % (f // (RFPS * 3600), f // (RFPS * 60) % 60, f // RFPS % 60, f % RFPS)


def clock(rel):
    s = rel / FPS
    return "%d:%04.1f" % (int(s // 60), s % 60)


def own_markers():
    out = []
    for frame, m in (tl.GetMarkers() or {}).items():
        if str(m.get("customData", "")).startswith(TAG):
            out.append(int(frame))
    return out


def clear_markers():
    n = 0
    for frame in own_markers():
        if tl.DeleteMarkerAtFrame(frame):
            n += 1
    return n


def setup_key(mpi, name):
    # clips shot as one setup usually share a folder and a camera/reel prefix
    path = mpi.GetClipProperty("File Path") or ""
    folder = path.rsplit("/", 1)[0].rsplit("\\", 1)[0]
    return folder + "|" + name[:4]


if S["mode"] == "clear":
    result = {"timeline": tl.GetName(), "cleared": clear_markers()}
else:
    nv = tl.GetTrackCount("video")
    enabled = [t for t in range(1, nv + 1) if tl.GetIsTrackEnabled("video", t)]
    scan = [t for t in (S["tracks"] or enabled) if t in enabled]
    lo, hi = (S["range"] or [0, tl.GetEndFrame() - T0])

    clips, transitions = {}, {}
    for t in enabled:
        clips[t], transitions[t] = [], []
        for it in tl.GetItemListInTrack("video", t) or []:
            kind = it.GetType() if hasattr(it, "GetType") else "video"
            if kind == "transition":
                transitions[t].append((it.GetStart(), it.GetEnd()))
                continue
            mpi = it.GetMediaPoolItem()
            clips[t].append({"item": it, "start": it.GetStart(), "end": it.GetEnd(), "mpi": mpi,
                             "on": it.GetClipEnabled(), "name": it.GetName()})
        clips[t].sort(key=lambda c: c["start"])

    ignore = []
    for frame, m in (tl.GetMarkers() or {}).items():
        text = (str(m.get("name", "")) + " " + str(m.get("note", ""))).lower()
        if S["ignore_text"] and S["ignore_text"].lower() in text and not str(m.get("customData", "")).startswith(TAG):
            ignore.append(int(frame))

    picture = [dict(c, track=t) for t in enabled for c in clips[t] if c["mpi"] and c["on"]]

    def top(frame):
        # the picture clip the viewer sees at this frame: the one on the highest enabled track
        best = None
        for c in picture:
            if c["start"] <= frame < c["end"] and (best is None or c["track"] > best["track"]):
                best = c
        return best

    def in_transition(c, cut):
        return any(s <= cut <= e for s, e in transitions[c["track"]])

    def skip_of(a, b):
        skip = b["item"].GetSourceStartFrame() - a["item"].GetSourceEndFrame()
        cfps = float(a["mpi"].GetClipProperty("FPS") or FPS)
        return skip, round(skip / cfps, 2)

    def describe(a, b, rel):
        return {"track": "V%d" % b["track"], "frame": rel, "timecode": tc(rel + T0), "time": clock(rel),
                "out_clip": a["name"], "in_clip": b["name"], "last_frame": rel - 1, "first_frame": rel}

    jumps, handled, candidates = [], [], []
    counts = {"visible_cuts": 0, "through_edits": 0, "with_transition": 0, "covered": 0, "ignored": 0}

    # 1. What the viewer sees: at every frame where a clip starts, compare the top clip before and after.
    for cut in sorted(set(c["start"] for c in picture if c["track"] in scan)):
        rel = cut - T0
        if rel < lo or rel > hi:
            continue
        a, b = top(cut - 1), top(cut)
        if a is None or b is None or a["item"].GetUniqueId() == b["item"].GetUniqueId():
            continue                          # from or to black, or no visible change
        counts["visible_cuts"] += 1
        if in_transition(a, cut) or in_transition(b, cut):
            counts["with_transition"] += 1
            continue
        if any(abs(m - rel) <= 2 for m in ignore):
            counts["ignored"] += 1
            continue
        faded = bool((a["item"].GetFades() or {}).get("FadeOut", 0) or (b["item"].GetFades() or {}).get("FadeIn", 0))
        info = describe(a, b, rel)
        if a["mpi"].GetUniqueId() == b["mpi"].GetUniqueId():
            skip, skip_s = skip_of(a, b)
            if abs(skip) < S["min_skip_frames"]:
                counts["through_edits"] += 1
                continue
            kind = "backward" if skip < 0 else ("glitch" if skip_s < S["glitch_below_s"] else "jump")
            info.update({"kind": kind, "skip_frames": skip, "skip_s": skip_s})
            if faded:
                info["handled_by"] = "fade"
                handled.append(info)
            else:
                jumps.append(info)
        elif S["candidates"] and not faded and setup_key(a["mpi"], a["name"]) == setup_key(b["mpi"], b["name"]):
            info["kind"] = "candidate"
            candidates.append(info)

    # 2. Same-source skips the viewer does not see, because a clip on a higher track is on top.
    for t in scan:
        row = [c for c in picture if c["track"] == t]
        for a, b in zip(row, row[1:]):
            cut = b["start"]
            rel = cut - T0
            if a["end"] != cut or rel < lo or rel > hi or a["mpi"].GetUniqueId() != b["mpi"].GetUniqueId():
                continue
            over_a, over_b = top(cut - S["cover_frames"]), top(cut + S["cover_frames"] - 1)
            if over_a is None or over_b is None or (over_a["track"] <= t and over_b["track"] <= t):
                continue
            skip, skip_s = skip_of(a, b)
            if abs(skip) < S["min_skip_frames"]:
                continue
            if over_a["track"] > t and over_b["track"] > t:
                info = describe(a, b, rel)
                info.update({"kind": "covered", "skip_frames": skip, "skip_s": skip_s,
                             "handled_by": "V%d %s" % (over_b["track"], over_b["name"])})
                handled.append(info)
                counts["covered"] += 1

    open_jumps = jumps
    handled.sort(key=lambda j: j["frame"])

    marked = None
    if S["mode"] == "mark":
        cleared = clear_markers()
        taken = set(int(f) for f in (tl.GetMarkers() or {}).keys())
        marked = 0
        verdicts = dict((int(k), v) for k, v in (S["verdicts"] or {}).items())
        for j in open_jumps:
            f = j["frame"]
            verdict = verdicts.get(f)
            if verdict == "ok":
                continue
            color = S["marker_color"] if verdict in (None, "clear") else S["unsure_color"]
            while f in taken:
                f += 1                       # two markers cannot share a frame
            note = "%s > %s, source skips %+.2f s (%+d frames). Add the word '%s' to a marker here to hide this cut." % (
                j["out_clip"], j["in_clip"], j["skip_s"], j["skip_frames"], S["ignore_text"])
            if tl.AddMarker(f, color, "Jump cut (%s)" % (verdict or j["kind"]), note, 1, TAG + str(j["frame"])):
                taken.add(f)
                marked += 1
        marked = {"added": marked, "replaced": cleared}

    result = {"timeline": tl.GetName(), "fps": FPS, "tracks_scanned": scan, "counts": counts,
              "jump_cuts": open_jumps,
              "handled": handled,
              "candidates": candidates, "markers": marked}
