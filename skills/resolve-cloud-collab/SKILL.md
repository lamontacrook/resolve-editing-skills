---
name: resolve-cloud-collab
description: Use when editors collaborate remotely in DaVinci Resolve with the project on Blackmagic Cloud and media on their own local drives — setting up the cloud library, creating a project folder, handing off and checking footage, setting up Path Mapping, fixing offline media, or day-to-day collaboration (locks, timelines, free vs Studio).
---

# Remote Resolve collaboration: project in Blackmagic Cloud, media on local drives

The **project** (bins, timelines, edits) lives in a Blackmagic Cloud project library, so
everyone sees each other's changes. The **media** lives on each person's own drives, which
may be named differently and may be one drive or several. Resolve's **Path Mapping** lets
each person point the shared project at their own copy of the media.

This skill walks the user through it. Their setup is theirs to describe: don't assume team
size, drive names, operating system, Resolve edition or who is in charge.

## How to guide

- **Show the route first.** Once you know their situation (Step 0), show the short numbered
  route for it from "The route" below, in their words, and say which step you're starting
  with. This is the only time you show more than one step.
- **Then one step at a time.** For each step say what it's for in one line, give the one
  action, and say what they should see when it's done. Wait for them to confirm or describe
  what happened before giving the next one. Don't paste a whole part at once.
- **Close every step.** When a step is done, say so and name the next one: "Step 2 of 7 done:
  your drive has everything the cut needs. Next: joining the cloud project." Never stop at a
  script's output or a report: say what it means and what happens next.
- **Finish with a recap.** At the end, or when they stop for the day, list what's done, what's
  left, and anything they're waiting on from someone else.
- **Menus change between Resolve versions.** The paths in `reference/resolve-cloud.md` are a
  guide. If the user's screen differs, ask what they see and adapt.
- **Run scripts for them when you can.** Use a shell on their computer if one is available.
  Otherwise give the exact command to paste: Terminal on macOS/Linux, PowerShell on Windows.
  Explain in one line what each script does before running it.
- **Ask before anything that moves files**, and before anything that costs money. Those are
  the user's decisions.
- Keep the route as a checklist of where they are, and recap it when they come back
  mid-process. If they return without saying where they got to, ask what they see, don't guess.
- **You need to reach their drive to run the scripts.** If you have no shell or file access on
  their computer, say so at the start and say what would give it (for example the desktop app
  with the media drive added as a folder). Then carry on by giving commands to paste.
- **The scripts ship inside this skill** (`scripts/`). If they aren't on the user's computer,
  copy the ones you need into `<project folder>/_collab/tools/` first, or give the command
  with the script's contents. Don't ask the user to go and find them.

## Step 0: find out where they are

Ask these together, as multiple-choice where available. Skip anything they've already told
you: someone who opens with "Sam sent me a manifest, I'm on free Resolve on a Mac" has
answered most of it.

1. **What do you want to do?** Set up collaboration for the first time / start a new project /
   send or receive footage / media is offline / day-to-day help.
2. **Role on this project:** the person **hosting** the cloud library, or a **collaborator**
   invited to it.
3. **Resolve edition and version** for them and, if known, each collaborator: **free or
   Studio**, and the version number (DaVinci Resolve → About DaVinci Resolve).
4. **Computer:** macOS, Windows or Linux (decides which scripts to use).
5. **Where their media lives:** which drives or folders. It can be several.
6. **Initials**, for manifests and file names.

Then show the route that matches, and start its first step.

## The route

Pick the one that fits, drop steps that are already done, and renumber. The parts below hold
the detail for each step.

**Sharing a project you've been cutting (you host the library):**
1. Tidy what others will see: name the timeline you're sharing with a version and your
   initials, and retire leftovers (Conventions).
2. Back up: export a `.drp` (Part 5).
3. Put the project in the cloud library and turn on multi-user collaboration (Part 1).
4. Invite the collaborators (Part 1).
5. List what the shared timeline uses and make the manifest (Part 3, sender).
6. Package the handoff: the media they don't have, the manifest, this skill and a short note
   (Part 3, sender).
7. When they report back: send anything missing, set your own Path Mapping if their media
   paths now appear in the project, and confirm both sides are online (Part 4).

**Joining a project someone handed off to you (collaborator):**
1. Put the media you were sent into your project folder (Part 3, receiver).
2. Check your drive against their manifest (Part 3, receiver).
3. Go through the report: what's missing, what's misplaced, and whether you want any video
   that isn't on the timeline (Part 3, receiver).
4. Sign in to Blackmagic Cloud, accept the invite and open the project (Part 1).
5. Set Path Mapping from their drive paths to yours (Part 4).
6. Confirm everything is online, and ask them to confirm their side still is.
7. Agree how you'll work: your own copy of the timeline, locks, backups (Part 5).

Steps 1 to 3 don't need the invite, so do them first if it hasn't arrived.

**Starting a new project together:** Part 1 (cloud), Part 2 (project folder), then Part 3 and
Part 4 each time media changes hands.

**Media is offline:** Troubleshooting, then Part 4.

## Part 1: Blackmagic Cloud setup (first time)

Walk through `reference/resolve-cloud.md` → "Cloud setup", one step at a time.

- **Everyone:** create a free Blackmagic Cloud ID and sign in to it inside Resolve.
- **Host:** creates the project library on the Blackmagic Cloud website, picking a region near
  the team and the team's Resolve version. The host pays for the library. Say there's a monthly
  fee, that the current price is shown in the cart on their Blackmagic Cloud account, and
  confirm before they buy.
- **Host:** creates a new project in the library, or copies an existing local project into it,
  then shares the library with each collaborator's Blackmagic Cloud email.
- **Collaborator:** accepts the invite and opens the cloud project from the Project Manager.
- **Everyone:** turn on multi-user collaboration for the project and confirm everyone is on
  the same Resolve version.

Free Resolve can join and work in cloud projects. Studio isn't required to collaborate.

## Part 2: the project folder

One project folder per film, with the same subfolders for everyone. Path mapping then needs
only one entry per drive.

- Whoever starts the project runs `new_project` (asks: where, and the project name).
  Default subfolders: `01_Docs, 02_Footage, 02_Footage/_Proxies, 03_Audio, 04_Graphics,
  05_Project-Files, 06_Exports, 07_Deliverables`. Offer to use the team's own list instead.
- Everyone else creates a folder of the same name, with the same subfolders, wherever they like.
- A project **can be split across drives**, for example footage on a big SSD and everything else
  on a laptop drive. Keep each subfolder whole on one drive, at the same name.
- Import media into Resolve **only from inside the project folder**. Media outside it won't map
  for anyone else.

## Part 3: handing off media

**The person sending media:**
1. **Say which timeline(s) you're sharing**, then list what they use. With Resolve Studio, run
   `scripts/resolve/timeline_media.py` through the Resolve scripting tool (set `timelines` and
   `out`, e.g. `<project folder>/_collab/timeline-media.txt`). Read its result back: nested
   timelines aren't expanded, and anything offline for the sender can't be handed off. On the
   free version there is no scripting: skip this, and tell the receiver the manifest doesn't
   say what's on the timeline.
2. Run `make_manifest`, passing every folder that holds the project, plus `--used <that list>`
   (Windows: `-Used`) when you have it. It lists file names, sizes and places, never the media
   itself, marks the files that are on the timeline, and saves `_collab/manifest.tsv`. If it
   warns that some timeline files aren't in those folders, sort that out before sending: the
   receiver can't get them from this project folder.
3. Get the media to the other person: ship a drive, or copy it with `copy_verified`, which checks
   every file by checksum. Proxies can also go through Blackmagic Cloud storage (paid per TB;
   ask before suggesting they buy it).
4. Send the manifest file (by message or email; it's small).
5. **Package the handoff** when you're sending files rather than a drive. Offer to build it:
   one zip whose folders mirror the project folder, so the receiver merges it into theirs,
   holding the media they don't have, `_collab/manifest.tsv`, this skill (so their agent can
   walk them through their side) and a short note: what's inside, where it goes, and the
   first thing to say to their agent. Split off anything very large into a second zip and say
   so in the note. Don't guess what they have: ask, and if unsure include the small files.

**The person receiving:**
1. Get the media into their project folder, keeping the subfolders. From a zip: unzip it and
   merge its folders into the top of the project folder (same folder names, so nothing ends
   up nested one level down). From a drive or another folder: `copy_verified` copies and
   checks; never call a copy done until it prints VERIFIED. Ask where the manifest file is.
2. Run `check_project` with the manifest and every folder of theirs that holds this project.
   It changes nothing. It reports what's in place, misplaced, missing, ambiguous or extra,
   writes a move plan, and writes the Path Mapping entries for Part 4.
3. Go through the report with them in plain words.
   - **Missing, on the timeline:** the cut won't open fully without these. Ask the sender for them.
   - **Missing video that is not on the timeline:** always **ask the receiver before doing
     anything**: "These N videos (X GB) aren't used in <timeline>. Do you want them too, or only
     what the cut needs?" Show the list (all of it if about 30 or fewer, otherwise a sample and
     the report's path) with the total size. Request them from the sender only on a clear yes.
     Don't skip the question because the cut opens without them, and don't request them unasked:
     they may want the footage to cut with, or may not have the drive space.
   - **Missing, other files not on the timeline** (audio, stills, project files): mention the
     count and offer the list; no need to ask one by one.
   - **Manifest without timeline info** (older manifest, or the sender is on free Resolve): the
     report has one MISSING list. Ask the receiver about every missing video the same way, and
     ask the sender which timeline they're sharing.
   - **Misplaced:** show the moves (all of them if about 30 or fewer, otherwise a sample and the
     plan file's path). Moves happen within the same drive only, so they're instant; nothing is
     deleted or overwritten; an undo plan is saved. Before suggesting the moves, check whose
     layout is right: if the receiver's layout is the correct one, the sender should fix theirs
     instead. Ask "Move these N files into place?" and wait for a clear yes.
   - Only after that yes: `apply_plan <plan> --yes` (Windows: `-Confirmed`). The script refuses to
     move without the flag when no one is at a terminal. Don't add it before the user agrees.
   - **Split across drives warning:** one subfolder is spread over two drives. Help them
     consolidate it onto one drive, or map the deeper folders by hand.
4. Run `check_project` again to confirm everything shows as in place.

## Part 4: Path Mapping (each person, each project)

Walk through `reference/resolve-cloud.md` → "Path Mapping" one step at a time, using the
newest `_collab/checks/mappings-<ts>.txt`. Each line pairs the sender's path with this person's
path.

- Add one mapping per line. Collaborator's path on the left, their own on the right.
- Mappings are per person: each collaborator does this for everyone else's paths.
- Then check: are all clips online? Ask the other person to confirm their side is still online too.
- **Before anyone relinks in a cloud project:** relinking without path mapping can overwrite
  the other person's paths and take their media offline. Make sure automatic path mapping on
  relink is turned on, or add the mappings by hand first.

## Part 5: working together day to day

Explain what fits their situation; don't lecture through all of it.

- **Locks:** opening a bin or timeline locks it for you; others see it read-only. Work in your
  own bins; unlock what you're done with; a lock only clears from the person holding it.
- **Timelines:** don't both cut the same timeline. Duplicate it (`Edit_v04_AB`), then compare and
  merge changes back into the main one.
- **Accepting changes:** others' changes show up as updates you review and accept.
- **Free and Studio together:** Studio-only effects and tools show a watermark or don't render on
  the free side. Do that work at the finishing stage, or keep it on a separate timeline version.
  Some camera formats only decode in Studio; the Studio user makes proxies into
  `02_Footage/_Proxies` and hands them off as in Part 3.
- **Versions:** update Resolve together. A major update may also need the library updated.
- **Backups:** export a `.drp` into `05_Project-Files` at milestones (File → Export Project), named
  with version and initials. Don't rely only on the cloud library.
- **New footage:** repeat Part 3 for the new files, then Part 4 if they landed in a new folder or drive.

## Troubleshooting

- **Media offline for one person only:** check their path mappings against the newest mappings
  file and check the files exist (`check_project`). Don't relink until mapping is confirmed.
- **Someone relinked and now the other person is offline:** the relink overwrote paths. Fix the
  path mappings on the affected side, then have everyone confirm they're online.
- **A bin or timeline is stuck locked:** only the person holding it can release it. If they're
  away, duplicate the bin or timeline and keep working on the copy.
- **Clips won't play on free Resolve:** likely a Studio-only format. Make proxies (Part 5).
- **Can't open the cloud project:** Resolve versions differ, or the invite wasn't accepted.

## Conventions (suggested; the team decides)

- Dates first: `YYYY-MM-DD` for files, `YYYY-MM` for project folders.
- No spaces: `_` between parts, `-` inside a part (`2026-12_Acme_Launch-Film`).
- Versions `_v01`, `_v02`; never "final". Initials on timelines and exports: `Edit_v04_AB`.
- Keep camera cards' original folder structure inside `02_Footage`.
- To retire a file, add `-DELETE` to its name instead of deleting it.

## Scripts

| Task | macOS / Linux (`scripts/sh/`) | Windows (`scripts/ps/`) |
|---|---|---|
| New project folder | `new_project.sh "<parent>" "<name>" [template.txt]` | `New-Project.ps1 -Parent .. -Name .. [-Template ..]` |
| What a timeline uses (sender, Studio) | `scripts/resolve/timeline_media.py` in the Resolve scripting tool | same |
| Manifest (sender) | `make_manifest.sh [--scope media\|all] [--by XX] [--used list.txt] <folder> [more...]` | `New-Manifest.ps1 -Folders a,b [-Scope ..] [-By ..] [-Used list.txt]` |
| Check media (receiver) | `check_project.sh <manifest.tsv> <folder> [more...]` | `Test-Project.ps1 -Manifest .. -Folders a,b` |
| Move misplaced files / undo | `apply_plan.sh <plan or undo.tsv> [--yes]` | `Invoke-Plan.ps1 -Plan .. [-Confirmed]` |
| Copy + checksum verify | `copy_verified.sh <src> <dst>` | `Copy-Verified.ps1 -Source .. -Dest ..` |

Windows scripts run as `powershell -ExecutionPolicy Bypass -File scripts\ps\<Script>.ps1 ...`.
Quote paths, because drive and folder names often contain spaces. Files are matched by name +
size: two different files with the same name and size can't be told apart and are reported as
ambiguous. The scripts never delete, never overwrite, and never move files between drives.
