# List the media files that one or more timelines use, so the manifest can mark them.
# Paste into the Resolve scripting tool that has file access (run_script_unsafe), with SETTINGS
# filled in. `resolve` and `project` are provided by the tool. Needs DaVinci Resolve Studio
# (the free version has no scripting): without it, skip this step and make the manifest
# without --used.
# Writes one path per line to SETTINGS["out"], with a "#timeline<TAB>name" line per timeline,
# ready for: make_manifest.sh --used <out> ...   /   New-Manifest.ps1 -Used <out> ...
import os
import unicodedata

SETTINGS = {
    "timelines": [],   # timeline names; empty = the timeline that is open now
    "out": "",         # where to write the list, e.g. "<project folder>/_collab/timeline-media.txt"
}


def true_name(path):
    """The path as the disk spells it (case and accents), or the path unchanged."""
    path = os.path.normpath(path)
    d, name = os.path.split(path)
    try:
        key = unicodedata.normalize("NFC", name).casefold()
        for entry in os.listdir(d):
            if unicodedata.normalize("NFC", entry).casefold() == key:
                return os.path.join(d, entry)
    except OSError:
        pass
    return path


names = SETTINGS["timelines"] or [project.GetCurrentTimeline().GetName()]
by_name = {}
for i in range(1, project.GetTimelineCount() + 1):
    t = project.GetTimelineByIndex(i)
    by_name[t.GetName()] = t
unknown = [n for n in names if n not in by_name]
paths, nested, offline = set(), [], []
for n in names:
    t = by_name.get(n)
    if not t:
        continue
    for kind in ("video", "audio"):
        for ti in range(1, t.GetTrackCount(kind) + 1):
            for item in t.GetItemListInTrack(kind, ti) or []:
                m = item.GetMediaPoolItem()
                if not m:
                    continue          # titles, generators, transitions
                p = m.GetClipProperty("File Path")
                if not p:
                    nested.append(item.GetName())   # compound clip or nested timeline
                    continue
                p = true_name(p)
                if not os.path.exists(p):
                    offline.append(p)
                paths.add(p)
lines = ["#timeline\t" + n for n in names if n in by_name] + sorted(paths)
if SETTINGS["out"]:
    os.makedirs(os.path.dirname(SETTINGS["out"]), exist_ok=True)
    with open(SETTINGS["out"], "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
result = {
    "timelines": [n for n in names if n in by_name],
    "unknown_timelines": unknown,
    "files": len(paths),
    "offline_on_this_computer": sorted(set(offline)),
    # Media inside compound clips or nested timelines is not listed: run this for those
    # timelines too, or decompose them first.
    "nested_items_not_expanded": sorted(set(nested)),
    "written_to": SETTINGS["out"] or None,
}
