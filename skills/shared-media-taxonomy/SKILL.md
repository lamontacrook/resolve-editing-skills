---
name: shared-media-taxonomy
description: Use when creating a new film project folder, ingesting or copying footage, checking that two editors' SSDs share the same folder structure, naming files, or handing a DaVinci Resolve project between Resolve Studio and free Resolve.
---

# Shared media taxonomy (Lamont + Tom)

Two editors each work from their own local SSD. Media is NOT synced through the cloud.
The SSDs have **different names**. What stays identical is **everything below the drive
root**: folder structure and file naming. So the path to any clip differs only in the volume
name (`/Volumes/LamontSSD/01_Clients/...` vs `/Volumes/TomSSD/01_Clients/...`).

## Ground rules

1. **Always ask which drive.** Before running any script, list the mounted drives
   (`ls /Volumes` on macOS) and ask the user which one is their media drive, as
   multiple-choice options when that's available. Leave out the system disk. Never
   guess, even if only one external drive is mounted. Ask once per conversation, then
   reuse the answer. If a task needs two drives (copying to the other editor's SSD), ask
   for each one separately and say which is which.
   Pass the answer to every script as `MEDIA_ROOT="/Volumes/<name>"` in front of the
   command. Quote it, because drive names often contain spaces. Run without
   `MEDIA_ROOT` in Terminal, the scripts show a numbered list of drives and ask.
   Don't tell the user to rename a drive: renaming breaks links in Resolve projects
   that already point at it.
2. **Never hand-create project folders.** Always run `scripts/new_project.sh`.
3. **Top level is fixed.** Only these folders live at the root. Don't add new ones
   without both people agreeing; if the user asks to add one, remind them to tell the
   other editor and update this skill for both.

```
HDF_MEDIA/
  00_Admin/        contracts, invoices, releases
  01_Clients/      client work, one folder per project
  02_Projects/     internal / personal films
  03_Assets/       Music, SFX, LUTs, Fonts, Templates, Logos
  04_Archive/      finished projects (moved here whole)
  99_Inbox/        unsorted drop zone, emptied weekly
```

Every project folder (under 01_Clients or 02_Projects):

```
YYYY-MM_Client_Project/
  01_Docs/            scripts, treatments, shot lists, notes
  02_Footage/A-Cam  02_Footage/B-Cam  02_Footage/Drone  02_Footage/_Proxies
  03_Audio/Production  03_Audio/Music  03_Audio/VO
  04_Graphics/
  05_Project-Files/   .drp exports, .drt timelines
  06_Exports/         review cuts
  07_Deliverables/    final masters sent to client
```

## Naming rules

- Dates first, `YYYY-MM-DD` (folders: `YYYY-MM`).
- No spaces. `_` separates parts, `-` joins words inside a part: `2026-12_Utah-Film-Center_Carlito`.
- Versions are `_v01`, `_v02`… Never "final", "final2", "new".
- Add the author's initials to project/export files: `Carlito_Edit_v04_LC.drp`, `_TM` for Tom.
- Camera card folders keep their original card structure inside `A-Cam/` etc. Prefix the
  card with date + roll: `2026-12-06_A001/`.
- **To delete something, rename it with `-DELETE` at the end** (`Interview_v02-DELETE.mov`)
  instead of removing it. The drive owner empties `-DELETE` items monthly.

## Workflows

Scripts run on the machine where the SSD is mounted (via device shell, or have the user
paste into Terminal). They work on macOS and Linux.

### First-time setup (each editor, once per SSD)
`MEDIA_ROOT="/Volumes/<SSD name>" bash scripts/init_drive.sh`. It creates any missing
top-level folders and lists anything already sitting at the
drive's top level; offer to help sort those into the six top-level folders, moving
nothing without the user's okay.

### New project
`MEDIA_ROOT="/Volumes/<drive>" bash scripts/new_project.sh 2026-12 "Client Name" "Project Name"` — add `--internal` to put it
under 02_Projects. Spaces are converted to `-` automatically. Then tell the user to send the
exact folder name to the other editor, who runs the same command.

### Copy footage to the other editor's drive
`bash scripts/copy_verified.sh <source_folder> <dest_folder>` — rsync copy followed by a
checksum comparison of every file. Copy to the **same relative path** on the other drive.
Report any mismatches; never declare a copy done before verification passes.

### Check that both drives match
1. Each editor runs `MEDIA_ROOT="/Volumes/<drive>" bash scripts/structure_manifest.sh > manifest_<initials>.txt` (folders only,
   no file data — tiny, safe to send by message or email).
2. Run `bash scripts/compare_manifests.sh manifest_LC.txt manifest_TM.txt`.
   It lists folders only on one side and naming-rule violations.
3. Footage folders legitimately differ when someone doesn't have a project's media yet;
   point those out separately from real taxonomy drift (wrong names, extra top-level folders).

## Resolve: Studio (Lamont) ↔ free (Tom)

- **Exchange projects as `.drp` files** (File → Export Project) saved into `05_Project-Files/`
  with version + initials. Don't share a Resolve database between machines.
- **Relinking after import.** Because the drive names differ, clips show offline the first
  time a project is opened on the other machine. Fix once per project: in the Media Pool,
  select all clips → right-click → **Relink Selected Clips** → choose the project folder on
  your own drive. Resolve finds the rest, because everything below the drive root matches.
  Then save; the next `.drp` export from that machine carries its own paths.
  For a permanent setup, Resolve also has path mapping in its Preferences that maps
  one volume path to another; suggest it if relinking every handoff gets tedious.
- Free Resolve opens Studio projects, but **Studio-only effects and tools render with a
  watermark or not at all** on Tom's side. Working split: Tom can cut freely; Studio-only work
  (noise reduction, Studio-only Resolve FX/AI tools, final delivery) happens on Lamont's
  machine at the end. When Lamont sends a project mid-edit, put Studio-only nodes on a separate
  layer/version or disable them so Tom's playback isn't confusing.
- Some camera codecs (e.g. certain 10-bit 4:2:2 H.265) don't decode in free Resolve. If Tom
  can't play clips, Lamont generates ProRes proxies into `02_Footage/_Proxies/` and copies that
  folder over with `copy_verified.sh`.
- Keep both on the same major Resolve version; a project saved in a newer version won't open
  in an older one.
- Resolve automation through its external scripting API needs Studio, so any Claude workflow
  that drives Resolve directly works on Lamont's machine only. This skill works on files
  and folders, so it runs the same for both editors.
