#!/usr/bin/env python3
"""Relink offline clips in the CURRENT DaVinci Resolve project using a relink table.

Needs DaVinci Resolve Studio (external scripting is a Studio feature) with
Preferences > System > General > External scripting using = Local.

Usage:
  python3 relink_from_map.py <drive root> <relink-<ts>.tsv> [--dry-run]
or set MEDIA_ROOT and RELINK_TABLE (and DRY_RUN=1) and run it with no arguments,
e.g. from a tool that runs scripts inside Resolve.

The relink table comes from plan_reorder.sh / New-ReorderPlan.ps1. Each line is
  <path on the primary drive> <tab> <where that file was on this drive before reordering>
both relative to their drive. A clip is matched by the end of its file path against
either column, so it works for projects received from the primary AND for this drive's
own older projects, whether or not the drive was reordered.
"""
import os
import sys


def get_resolve():
    try:
        return resolve  # noqa: F821  (predefined when run inside Resolve)
    except NameError:
        pass
    try:
        import DaVinciResolveScript as dvr
    except ImportError:
        candidates = {
            "darwin": "/Library/Application Support/Blackmagic Design/DaVinci Resolve/Developer/Scripting/Modules",
            "win32": os.path.join(os.environ.get("PROGRAMDATA", r"C:\ProgramData"),
                                  "Blackmagic Design", "DaVinci Resolve", "Support", "Developer", "Scripting", "Modules"),
            "linux": "/opt/resolve/Developer/Scripting/Modules",
        }
        sys.path.append(candidates.get(sys.platform, candidates["linux"]))
        import DaVinciResolveScript as dvr
    return dvr.scriptapp("Resolve")


def load_table(path):
    table = {}
    with open(path, encoding="utf-8-sig") as fh:
        for line in fh:
            parts = line.rstrip("\r\n").split("\t")
            if len(parts) != 2:
                continue
            primary_rel, before_rel = parts
            cands = [primary_rel, before_rel] if primary_rel != before_rel else [primary_rel]
            for key in (primary_rel, before_rel):
                table.setdefault(key.lower(), cands)
    return table


def walk(folder):
    for clip in folder.GetClipList() or []:
        yield clip
    for sub in folder.GetSubFolderList() or []:
        yield from walk(sub)


def main():
    args = [a for a in sys.argv[1:] if a != "--dry-run"]
    dry = "--dry-run" in sys.argv or os.environ.get("DRY_RUN") == "1"
    root = args[0] if len(args) > 0 else os.environ.get("MEDIA_ROOT")
    table_path = args[1] if len(args) > 1 else os.environ.get("RELINK_TABLE")
    if not root or not table_path:
        sys.exit("Usage: relink_from_map.py <drive root> <relink.tsv> [--dry-run]")
    table = load_table(table_path)

    app = get_resolve()
    if app is None:
        sys.exit("Could not connect to Resolve. Is Resolve Studio running with external scripting set to Local?")
    project = app.GetProjectManager().GetCurrentProject()
    if project is None:
        sys.exit("No project is open in Resolve.")
    pool = project.GetMediaPool()

    relinked, already, unmatched, failed = 0, 0, [], []
    for clip in walk(pool.GetRootFolder()):
        path = clip.GetClipProperty("File Path") or ""
        if not path:
            continue  # generated media, titles, compound clips
        if os.path.exists(path):
            already += 1
            continue
        parts = path.replace("\\", "/").split("/")
        target = None
        for i in range(1, len(parts)):
            cands = table.get("/".join(parts[i:]).lower())
            if cands:
                for rel in cands:
                    full = os.path.join(root, *rel.split("/"))
                    if os.path.exists(full):
                        target = full
                        break
                if target:
                    break
        if not target:
            unmatched.append(path)
            continue
        if dry:
            print(f"would relink: {path}\n          -> {target}")
            relinked += 1
            continue
        ok = clip.ReplaceClip(target)
        if not ok:
            ok = pool.RelinkClips([clip], os.path.dirname(target))
        if ok:
            relinked += 1
        else:
            failed.append(path)

    verb = "Would relink" if dry else "Relinked"
    print(f"{verb}: {relinked} | already online: {already} | not found in table: {len(unmatched)} | failed: {len(failed)}")
    for p in unmatched:
        print(f"  not found: {p}")
    for p in failed:
        print(f"  failed: {p}")
    if not dry and relinked:
        print("Save the project in Resolve to keep the new links.")


if __name__ == "__main__":
    main()
