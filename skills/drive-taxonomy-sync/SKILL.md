---
name: drive-taxonomy-sync
description: Use when editors who each work from their own media drive (SSD) need the same folder structure — create or update a map of a primary drive, reorder a secondary drive to match it, relink a project after media moved, set up a new project folder, or copy footage with checksum verification.
---

# Drive taxonomy sync

For a team of editors who each keep media on their **own local drive** rather than a shared
cloud or server. One drive is the **primary**: its folder structure is the reference, recorded
in a small **map** file. Every other drive is a **secondary** and is reordered to match the
map (default), or left as it is and relinked using the map.

The map holds folder names, file names and sizes only, never media, so it is small enough to
send by message, email or a tiny shared cloud folder.

Don't assume anything about the user's setup: drive names, folder layout, editing app,
edition, operating system and team size all vary. Ask.

## Scripts

Pick the set for the computer the drive is connected to. Scripts run on that computer
(through a shell tool on the user's machine if one is available, otherwise give the user the
exact command to paste into Terminal / PowerShell).

| Step | macOS / Linux (`scripts/sh/`) | Windows (`scripts/ps/`) |
|---|---|---|
| Set up a drive | `init_drive.sh [--default-layout]` | `Init-Drive.ps1 [-DefaultLayout]` |
| Build the map (primary) | `make_map.sh [media\|all] [initials]` | `New-Map.ps1 -Scope media -By XX` |
| Plan a reorder (secondary) | `plan_reorder.sh [map.tsv]` | `New-ReorderPlan.ps1 [-Map map.tsv]` |
| Carry out a plan / undo | `apply_plan.sh <plan> [--yes]` | `Invoke-Plan.ps1 -Plan <plan> [-Confirmed]` |
| New project folder | `new_project.sh "<parent>" "<name>"` | `New-Project.ps1 -Parent .. -Name ..` |
| Copy footage + verify | `copy_verified.sh <src> <dst>` | `Copy-Verified.ps1 -Source .. -Dest ..` |
| Relink in Resolve Studio | `scripts/resolve/relink_from_map.py <drive root> <relink.tsv>` | same |

macOS/Linux scripts take the drive as `MEDIA_ROOT="/Volumes/<name>"` in front of the command
(quote it; drive names often have spaces). Windows scripts take `-Root "E:\"` and are run as
`powershell -ExecutionPolicy Bypass -File scripts\ps\<Script>.ps1 ...`.
Everything the scripts write lives in a `_taxonomy/` folder at the top of the drive.

## Start of every session: ask first

Ask these before running anything, as multiple-choice where that's available. Ask once per
conversation and reuse the answers.

1. **Which drive?** List the connected drives (`ls /Volumes` on macOS; drive letters on
   Windows) and let the user pick. Leave out the system disk. Never guess, even if only one
   external drive is connected. If a task involves two drives, ask for each and say which is which.
2. **Is this the primary drive or a secondary drive?**
3. **Is there a map yet?**
   - Primary, no map (`<drive>/_taxonomy/map.tsv` missing): offer to create one.
   - Primary, map exists: offer to update it (the old one is kept with a timestamp).
   - Secondary: ask where the map from the primary is (a path, or ask them to save the file
     they received somewhere you can reach). No map → the primary's owner needs to make one first.
4. **Which editing app and edition?** DaVinci Resolve **free or Studio**, Premiere Pro,
   Final Cut Pro, Avid, or other. If collaborators use a different app or edition, ask that too.
   This decides how relinking happens and which handoff notes apply (see
   `reference/editing-apps.md`).
5. **Initials** for file names and the map's "by" field.
6. **Secondary only — reorder or relink-only?** Default is reorder. Offer relink-only if the
   user is mid-edit, the drive holds unrelated work, or it is an archive they don't want touched.

## Primary drive

- First time: `init_drive` (creates `_taxonomy/` and an editable project template,
  `_taxonomy/project_template.txt`). Only add `--default-layout` if the user has no structure
  and wants the suggested one (`00_Admin, 01_Clients, 02_Projects, 03_Assets, 04_Archive,
  99_Inbox`). Never impose it on a drive that already has a layout.
- Ask the map scope: **media** (video, audio, stills, project and interchange files; the
  default) or **all** files. Then `make_map`.
- Tell the user to send `_taxonomy/map.tsv` to every collaborator, and to re-run `make_map` and
  resend after adding projects or reorganizing.
- New projects: list the top-level folders, ask which one it belongs in, then `new_project`.
  It uses the drive's template, which travels inside the map to secondaries.

## Secondary drive: reorder (default)

1. Run `plan_reorder` with the map. It changes nothing; it writes a plan, a report and a
   relink table into `_taxonomy/plans/`.
2. **Show the plan and get confirmation.** Summarize the counts, then show the moves (all of them
   if there are about 30 or fewer; otherwise a sample plus the full plan's path), the folders it
   will create, and everything it will leave alone: conflicts, ambiguous matches, extra copies,
   files not in the map. Say clearly that files are moved within the same drive (instant, no
   copying), nothing is deleted or overwritten, and an undo plan is saved. Also say that
   projects already using these files will show media offline until relinked.
   Ask: "Move N files and create M folders on <drive>?" and wait for a clear yes. Anything
   else, including silence, means don't move. Never infer approval from earlier messages.
3. Only after that yes: `apply_plan <plan> --yes` (Windows: `-Confirmed`). The scripts refuse to
   run without that flag when no one is at a terminal; don't add it before the user has agreed.
4. Report moved / skipped counts, the undo plan's path, and any folders left empty (the
   script lists them and never deletes them; the user can remove them).
5. **Prompt the user to relink** (next section). Don't end the session without doing this
   whenever any file was moved.
6. Optional: run `plan_reorder` again to confirm "to move: 0".

Undo: `apply_plan <drive>/_taxonomy/undo/undo-<ts>.tsv` with the same confirmation step.

## Relinking (after a reorder, or relink-only mode)

Moving files breaks links in projects that used them; projects received from a collaborator
point at a drive name that doesn't exist here. Either way, prompt the user:

"Files have moved, so projects that use them will show media offline. Want to relink now?"

Then, by app (details and menu paths in `reference/editing-apps.md`):

- **Resolve Studio:** offer to relink automatically. Ask the user to open the project in
  Resolve, then run `relink_from_map.py` with the drive root and the newest
  `_taxonomy/plans/relink-<ts>.tsv`, first with `--dry-run` to show what it would do, then for
  real once they agree. If a tool that runs scripts inside Resolve is available, use it;
  otherwise give the command. Remind them to save the project. Repeat per project.
- **Resolve free, Premiere, Final Cut, Avid, others:** automatic relinking isn't possible from
  outside the app (Resolve free doesn't allow external scripting). Walk the user through the
  app's own relink, pointing it at the project's folder on this drive; the app finds clips by
  file name in that folder. In relink-only mode, give them the relink table's matching folders
  for anything not found.
- Ask which projects need it; offer to go one by one.

## Copying footage between drives

When a collaborator needs media, copy to the **same relative path** on their drive with
`copy_verified` (rsync or robocopy, then a checksum of every file). Never call a copy done until
it prints VERIFIED. Then the receiving drive's owner re-runs `plan_reorder` to confirm.

## Conventions (suggested defaults; the primary's owner can change them)

- Dates first: `YYYY-MM-DD` for files, `YYYY-MM` for project folders.
- No spaces: `_` between parts, `-` inside a part (`2026-12_Acme_Launch-Film`).
- Versions as `_v01`, `_v02`; never "final".
- Author initials on project files and exports: `LaunchFilm_Edit_v04_AB.drp`.
- Keep camera cards' original structure inside the footage folder.
- To retire something, add `-DELETE` to its name rather than deleting it; the drive owner
  clears those periodically.

## Limits worth saying out loud

- Matching is by file name + size. Two different files with the same name and size can't be
  told apart; the plan lists them as ambiguous and leaves them alone.
- A file renamed on one drive won't match; it shows up as "not in map".
- The scripts never delete, never overwrite and never copy between drives during a reorder.
