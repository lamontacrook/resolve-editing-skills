# Editing apps: relinking and handoffs

Menu names shift between versions. If the user's screen doesn't match, ask what they see
rather than insisting on these exact labels.

## Relinking by app

**DaVinci Resolve Studio**: automatic, using `scripts/resolve/relink_from_map.py`.
- Requires Preferences → System → General → *External scripting using* set to **Local**.
- Open the project first; the script works on the current project only.
- Run with `--dry-run` first and show the result; run for real after the user agrees; then
  have them save the project.
- Clips it can't match are listed; relink those by hand (below).

**DaVinci Resolve (free)**: manual. External scripting is a Studio feature.
- In the Media Pool, select the offline clips (or everything), right-click →
  **Relink Selected Clips…** (also the chain-link "Relink" button at the top of the Media Pool),
  then choose the project's folder on this drive. Resolve searches inside it by file name.
- For clips that were in a different folder, use right-click → **Change Source Folder…**.

**Premiere Pro**: manual. On opening, the *Link Media* dialog lists offline files → **Locate**
→ go to the project folder on this drive; leave "Relink others automatically" on so the rest
follow. Later: right-click offline clips → **Link Media…**.

**Final Cut Pro**: manual. Select the clips or the library → **File → Relink Files…** →
*Original Media* → **Locate All…** → pick the project's folder on this drive.

**Avid Media Composer and others**: use the app's own relink command and point it at the project
folder on this drive. Ask the user what their app offers if unsure.

In relink-only mode (drive not reordered), files may sit in different folders than on the
primary. The newest `_taxonomy/plans/relink-<ts>.tsv` lists, per file, where it is on this
drive; use it to tell the user which folders to point the app at.

## Handoffs between different editions or apps

Ask each collaborator's app and edition. Then:

**Resolve Studio ↔ Resolve free**
- Exchange projects as `.drp` (File → Export Project) saved into the project's project-files
  folder, with version and initials in the name. Don't share a Resolve database across machines.
- Free opens Studio projects, but Studio-only effects and tools (for example noise reduction and
  other features marked Studio in Resolve) render with a watermark or not at all on the free
  side. Agree who does that work, usually the Studio user at the end, and switch those
  nodes off or keep them on a separate version when handing a project to a free user.
- Some camera codecs and high-resolution or high-frame-rate formats only decode in Studio. If
  the free user can't play clips, the Studio user makes proxies (e.g. ProRes) into the
  project's proxy folder and copies them over with `copy_verified`.
- Keep everyone on the same major Resolve version: a project saved in a newer version won't open
  in an older one.
- Automatic relinking (`relink_from_map.py`) only works on Studio machines.

**Different apps (e.g. Resolve ↔ Premiere)**
- Projects don't open across apps; exchange timelines as XML / FCPXML / AAF / EDL and expect
  to rebuild effects and grades. The shared folder structure still means media relinks by
  pointing at the same project folder.
