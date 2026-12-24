---
name: "resolve-find-jump-cuts"
description: "Use when asked to find, list, check for or fix jump cuts on a DaVinci Resolve timeline, or when the user says a cut jumps, pops or looks rough and wants to know where else that happens."
---

# Find jump cuts in DaVinci Resolve

Scan the current timeline for jump cuts, show each one as a pair of stills (the last frame
before the cut, the first frame after), mark them, and suggest a fix. Finding and marking is
the default. Fixing happens only when the user asks, one cut at a time, on a copy.

A jump cut here is a hard cut the viewer sees where the two shots show the same subject from
nearly the same angle, so the picture appears to jump.

## What you need

- DaVinci Resolve **Studio**, reachable through its scripting tools (`run_script`,
  `get_thumbnails`, `get_image`).
- `scripts/find_jump_cuts.py`: paste it into `run_script` with `SETTINGS` filled in.
- A way to send images in chat, for the stills. Without one, describe the two frames in words.

## Ground rules

- Report and mark only. Never change the edit unless the user asks for a fix.
- The only thing "mark" changes is timeline markers, and only the ones this skill added
  (they carry `jumpcut|` in their custom data). Leave every other marker alone.
- Build fixes on a duplicate of the timeline. To retire a duplicate, rename it with a
  `-DELETE` suffix.
- Save the project after marking or fixing.
- You judge from two still frames. A cut can look fine in stills and jump in playback, or the
  reverse. Say so, and tell the user to play each one.

## Steps

### 1. Scan

Confirm the open project and timeline. Run the script with `"mode": "report"`. It returns:

- `jump_cuts`: visible cuts where the clip before and the clip after come from the **same
  source clip** and the source time skips. `kind` is `jump`, `glitch` (a forward skip shorter
  than a second) or `backward`. Each has `last_frame` and `first_frame`, as frame offsets from
  the timeline start.
- `handled`: same-source skips the viewer does not see, because a clip on a higher track sits
  over the cut, or the cut has a fade. Report the count; these are done.
- `candidates`: visible cuts between two **different** clips that share a folder and a
  camera prefix, so they may be the same setup. This list is long and mostly ordinary b-roll
  cuts. Use it only for the optional pass in step 3.
- `counts`: how many visible cuts were looked at.

The script works out what the viewer sees: at each cut it compares the clip on the highest
enabled track before and after. So it finds jumps that cross tracks, and it does not report a
cut that is hidden under a cutaway. It treats any clip on a higher track as covering the whole
frame, and it cannot read opacity or picture-in-picture. Say so if the timeline uses them.

### 2. Look at every hit

A same-source skip is not always a jump cut. In a handheld take the camera may have moved to a
new framing, and the cut then reads as a new shot. So look before you report.

For each entry in `jump_cuts`, call `get_thumbnails` with `source: "timeline"`,
`start: last_frame`, `end: first_frame`, `count: 2`. Give each cut a verdict:

| Verdict | When |
|---|---|
| `clear` | Same framing, same subject. A locked-off interview is the usual case. |
| `likely` | Same subject and angle, with a small change of size or position. |
| `check` | You can't tell from stills, for example the subject changes side in a moving shot. |
| `ok` | The framing clearly changes, or the cut is a whip pan. It reads as a new shot. |

On a long timeline this step can go to a cheaper worker agent: give it the list of frame
pairs and the verdict table, and have it return one verdict and a few words per cut. Workers
only read frames. They do not run scripts or change the project.

### 3. Different clips, same setup (optional)

Ask before doing this on a long timeline, because `candidates` can run to dozens of cuts and
most are fine. If the user wants it, check each candidate the same way as step 2 and keep only
`clear` and `likely`. Two takes of one interview cut together is the case this catches.

### 4. Show the stills

Build one image with a row per cut: time, verdict, a few words, then the two frames side by
side. Put `clear`, `likely` and `check` on the sheet. Send it in chat. Offer a second sheet of
the `ok` cuts so the user can overrule you. Offer a full-size pair (`get_image`) for any cut
the user asks about.

### 5. Mark

Run the script with `"mode": "mark"` and your verdicts in `"verdicts"`
(`{frame: "clear" | "likely" | "check" | "ok"}`). It adds a red marker on `clear` cuts and a
yellow one on `likely` and `check`, and none on `ok`. The note holds the clips and the size of
the skip. Running it again replaces its own markers. `"mode": "clear"` removes them.

If the user says a cut is meant to jump, add a marker at that frame with the word
`intentional` in its name or note. The script skips those cuts from then on.

### 6. Report

A short table: time, what is in the shot, verdict, how much source time is skipped, and a
suggested fix. Then the counts: how many visible cuts were checked, how many skips are already
covered, how many candidates were not checked. End with what you could not judge.

## Suggesting and making a fix

Do this only when the user asks about a cut. Show the options as stills first, and build
nothing until they choose.

| Fix | When it fits | What to show |
|---|---|---|
| Cutaway | There is other footage from the same scene. Look for it on the timeline around the cut and in the `_logs/` visual log beside the footage. | A three-frame strip: before, the candidate cutaway, after. Offer two or three candidates when there are any. |
| Punch-in | The source has resolution to spare over the timeline. Scale one side 115 to 130 percent so it reads as a new shot. | The other side's frame beside this side's frame cropped to the proposed scale (`get_image` with `roi_*`). |
| Smooth Cut or short dissolve | A locked-off talking head and a small skip. | The pair only. A still cannot preview it. |
| Dip to black | A deliberate break in time. | The pair only. |
| Leave it | The jump is a choice. | Nothing. Add the `intentional` marker. |

To build the chosen fix:

1. Duplicate the timeline and work on the copy.
2. Cutaway: append the video only (`mediaType: 1`) on the track above, a few frames either
   side of the cut, so the sound underneath is untouched. Copy the grade from a neighbouring
   shot of the same setup. Match the scale of other clips from that camera.
3. Punch-in: set `ZoomX` and `ZoomY` on one side. Check the result with `get_image`.
4. Pull a thumbnail strip across the fixed cut and show it.
5. Run the script again in report mode. The cut should have moved from `jump_cuts` to
   `handled`. Run mark mode so the marker goes.
6. Save. Tell the user to play it.

## What to tell the user

- What was scanned: the timeline, which tracks, how many visible cuts.
- The jump cuts, with stills, and the cuts you judged fine.
- What was already covered.
- The limits: verdicts come from stills, layers are assumed to cover the whole frame, and the
  different-clip pass was or was not run.
