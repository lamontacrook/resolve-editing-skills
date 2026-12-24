---
name: "resolve-find-jump-cuts"
description: "Use when asked to find, list, check for or fix jump cuts on a DaVinci Resolve timeline, or when the user says a cut jumps, pops or looks rough and wants to know where else that happens."
---

# Find jump cuts in DaVinci Resolve

Scan the current timeline for jump cuts, show each one as stills, mark them, and suggest a
cutaway or other fix. Finding and marking is the default. Fixing happens only when the user
asks, after they have seen the fix as stills and chosen it.

## What counts as a jump cut

A visible cut **inside one shot**: the framing stays the same and a piece of time is removed,
so the subject snaps from one pose to another. A locked-off interview with a few seconds
taken out is the usual case.

Not a jump cut, even when both sides come from the same source clip:

- the camera has moved to a clearly different framing (common in handheld takes),
- a whip pan or other move that hides the cut,
- a cut that sits under a cutaway, or has a dissolve or fade.

## What you need

- DaVinci Resolve **Studio**, reachable through its scripting tools (`run_script`,
  `get_thumbnails`, `get_image`).
- `scripts/find_jump_cuts.py`: paste it into `run_script` with `SETTINGS` filled in.
- A way to send images in chat, for the stills. Without one, describe the frames in words.

## Ground rules

- Report and mark only. Never change the edit unless the user asks for a fix.
- **Stills before the timeline.** Show a fix as stills and wait for the user to choose it.
  "Use option C1" after seeing stills is a yes. Liking a picture's layout is not.
- The only thing "mark" changes is timeline markers, and only the ones this skill added
  (they carry `jumpcut|` in their custom data). Leave every other marker alone.
- Build fixes on a duplicate of the timeline unless the user is already working on a copy.
  To retire a duplicate, rename it with a `-DELETE` suffix.
- Save the project after marking or fixing.
- You judge from still frames. A cut can look fine in stills and jump in playback, or the
  reverse. Say so, and tell the user where to play each one.

## Steps

### 1. Scan

Confirm the open project and timeline. Run the script with `"mode": "report"`. It returns:

- `jump_cuts`: visible cuts where the clip before and the clip after come from the **same
  source clip** and the source time skips. Each has `last_frame` and `first_frame`, as frame
  offsets from the timeline start, and the size of the skip.
- `handled`: same-source skips the viewer does not see, because a clip on a higher track sits
  over the cut, or the cut has a fade. Report the count; these are done.
- `candidates`: visible cuts between two **different** clips that share a folder and a
  camera prefix. This list is long and mostly ordinary b-roll cuts. Use it only for step 3.
- `counts`: how many visible cuts were looked at.

The script works out what the viewer sees: at each cut it compares the clip on the highest
enabled track before and after. So it finds jumps that cross tracks, and it does not report a
cut that is hidden under a cutaway. It treats any clip on a higher track as covering the whole
frame, and it cannot read opacity or picture-in-picture. Say so if the timeline uses them.

### 2. Look at every hit

The script only knows the source time skipped. Whether it is a jump cut is a judgement about
the picture, so look before you report. On the first real run, 14 hits came back and 3 were
jump cuts; most of the rest were handheld takes where the camera had moved.

For each entry in `jump_cuts`, call `get_thumbnails` with `source: "timeline"`,
`start: last_frame`, `end: first_frame`, `count: 2`. Give each cut a verdict:

| Verdict | When | Marked |
|---|---|---|
| `clear` | Same framing, same subject, the subject changes pose. This is a jump cut. | Red |
| `check` | The framing is close but you can't tell from stills whether it reads as a jump. | Yellow |
| `ok` | The framing clearly changes, or a camera move hides the cut. | No |

Be strict. When the subject is the same but the framing has shifted or the two moments are
minutes apart, that is `ok`, or `check` at most. Padding the list with cuts that look fine
makes the report less useful.

On a long timeline this step can go to a cheaper worker agent: give it the frame pairs and
the verdict table, and have it return one verdict and a few words per cut. Workers only read
frames. They do not run scripts or change the project.

### 3. Different clips, same setup (optional)

Ask before doing this on a long timeline, because `candidates` can run to dozens of cuts and
most are fine. If the user wants it, check each candidate the same way as step 2. Two takes
of one interview cut together is the case this catches.

### 4. Show the jump cuts

One picture of the `clear` cuts, one row per cut: the time, a few words on the shot, how much
time was removed, then the last frame before the cut beside the first frame after, large
enough to compare. Label the two frames in words ("last frame before", "first frame after").
Mention the `check` and `ok` cuts in a line of text, and offer their stills if the user wants
to overrule you.

Send the picture with the message that talks about it. If a later message refers to a
picture, send it again. A file name pointing back up the conversation is not enough.

### 5. Mark

Run the script with `"mode": "mark"` and your verdicts in `"verdicts"`
(`{frame: "clear" | "check" | "ok"}`). It adds a red marker on `clear`, a yellow one on
`check`, and none on `ok`. The note holds the clips and the size of the skip. Running it again
replaces its own markers. `"mode": "clear"` removes them.

If the user says a cut is meant to jump, add a marker at that frame with the word
`intentional` in its name or note. The script skips those cuts from then on.

### 6. Report

A short table of the jump cuts: time, what is in the shot, how much time was removed. Then
the counts: visible cuts checked, skips already covered, same-clip cuts judged fine, and
candidates not checked. End with what you could not judge.

## Suggesting a fix

Do this when the user asks how to fix or cover a cut. Suggest first, with stills. Build
nothing yet.

### Find options

For a cutaway, look for footage from the same scene or about what is being said at the cut:

- Read the transcript around the cut, so an interview cutaway shows what the speaker names.
- Read the `_logs/` visual log beside the footage for clips from the same shoot, and their
  strong moments.
- Look at what is already on the timeline near the cut. If a cutaway starts a few seconds
  later, starting it at the cut may be the simplest fix.
- Prefer clips the timeline does not already use.

Pull one frame of each option with `get_thumbnails` (`source: "media_pool_clip"`). These are
ungraded and uncropped, so crop them to the timeline's shape and say they are previews.

Other fixes, when no cutaway fits:

| Fix | When it fits |
|---|---|
| Punch-in | The source has resolution to spare. Scale one side 115 to 130 percent so it reads as a new shot. Preview with `get_image` and `roi_*`. |
| Smooth Cut or short dissolve | A locked-off talking head and a small skip. A still cannot preview it. |
| Dip to black | A deliberate break in time. |
| Leave it | The jump is a choice. Add the `intentional` marker. |

### Show them: one picture per cut

Lay the picture out as rows that each read left to right, the way the film plays:

1. **How it plays now**: the frame before the cut, an arrow, the frame after. One line under
   the title says what is wrong ("the same shot with 6 seconds missing").
2. **One row per option**: the frame before, an arrow, the cutaway frame labelled "NEW" with
   a few words, an arrow, the frame after. One line says why this option fits. Say which
   option you would pick.

Do not put several options side by side in one row between the before and after frames. It
reads as a sequence and it is not one.

Name each option (A1, A2, B1) so the user can answer in a word. Then stop and wait.

## Building the chosen fix

1. Work on a copy of the timeline.
2. Cutaway: append the video only (`mediaType: 1`), on the lowest track that is free above
   **everything** playing at that point. The shot with the jump may itself be on V2 or V3.
   Leave the sound underneath untouched.
3. Length: about a second before the cut to a second or two after. For an interview, start
   it on the phrase it illustrates. If another cutaway begins within a few seconds, run this
   one up to it instead of flashing back to the first shot, and tell the user you did.
4. Match a neighbouring clip from the same camera and day: copy its `ZoomX` and `ZoomY`, copy
   its grade (`CopyGrades`), and set the same look on any second node layer.
5. Check a frame before, inside and after the cutaway with `get_thumbnails`.
6. Remove this skill's marker for that cut (or run the script again in mark mode; the cut
   moves from `jump_cuts` to `handled`).
7. Save. Tell the user where to start playing, in words. They can play it; a grid of sample
   frames explains it worse than "bench, then hands centering clay for six seconds, then your
   next shot".

## What to tell the user

- What was scanned: the timeline, which tracks, how many visible cuts.
- The jump cuts, with stills.
- What was already covered, and what you judged fine.
- For each fix: what was added, where, what sits under it, and what to check by playing.
- The limits: verdicts come from stills, layers are assumed to cover the whole frame, and the
  different-clip pass was or was not run.
