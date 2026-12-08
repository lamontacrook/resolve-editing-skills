---
name: "resolve-create-scene"
description: "Use when asked to create, build, assemble or rough out a scene in DaVinci Resolve from a selects timeline: 'make a scene of everyone asking about the mask', 'build a 90-second scene with Ana and the fishermen', 'put these beats together from the selects', 'pull the questions into their own timeline'. Use it whenever an editor wants a new timeline made of chosen moments from selects, by theme, by people, to a target length or from a beat list, even if they don't say 'scene'. Not for pulling selects from raw footage (resolve-pull-selects) or for trimming an existing cut."
---

# Create a scene from a selects timeline

Choose moments from a selects timeline and build them into a new scene timeline in DaVinci
Resolve. The editor says what the scene is; you propose which moments tell it, they approve
or change the plan, and only then do you build.

This is a first assembly for the editor to cut, not a finished scene. You are choosing from
transcripts, translations and still frames, without having watched or listened. Say so.

## What you need

- DaVinci Resolve **Studio**, reachable through its scripting tools (`run_script`). The free
  version has no scripting: say so, and offer the plan as a list of timecodes the editor can
  cut by hand.
- A **selects timeline** in the open project. The best source is one made by
  `resolve-pull-selects`: it has a marker with a duration on every quote and visual moment,
  and a `_logs/` folder beside the footage with transcripts and a visual log.
- `scripts/list_moments.py` and `scripts/build_scene.py`: paste each into `run_script` with
  `SETTINGS` filled in.

## Ground rules

- The selects timeline is read, never changed. The scene is always a new timeline.
- Never overwrite a timeline. If the name is taken, use the next version (`... v02`).
- To retire a scene you built, rename it with a `-DELETE` suffix instead of deleting it.
- Don't invent what isn't in the selects. If a beat has no moment that fits, say so and leave
  it out; a gap the editor knows about is better than a wrong clip that looks deliberate.
- Keep an exchange whole. A question without its answer, or a sentence cut mid-thought, is
  not a shorter version of the moment, it's a broken one.

## Step 1: get the brief

Read what the editor already said, then ask for what's missing, together, as choices where
you can. Don't ask for anything they've already given.

1. **Which selects timeline?** If there's one obvious candidate, name it and confirm.
2. **What is the scene?** Any mix of these. None is required, but you need at least one:
   - **A theme or idea**: "passers-by putting questions to him", "everything about the mask".
   - **People or speakers**: only moments with, or spoken by, the people named.
   - **A target length**: "about 90 seconds". Ask how firm it is.
   - **A beat list**: the beats in order; you find a moment for each.
3. **How should it be laid out?** Always ask this one; don't pick for them:
   - **Multicam, stacked and synced**: every camera angle and audio source for each moment,
     on the same tracks as the selects, so they can choose angles while cutting.
   - **Single cam**: one picture per moment on one track, ready to play as a rough scene.
4. **What is one moment here?** Only if it isn't obvious: for a questions scene it's the
   question plus the answer; for an interview it's a complete thought.
5. **A name for the scene**, or offer one: `<what it is> - scene v01`.

## Step 2: read the selects

1. Run `scripts/list_moments.py` on the selects timeline. Each moment comes back with its
   in and out (frames from the timeline start), length, marker name and note, and which
   clips cover it on which tracks. A disabled clip is one the selects pass switched off,
   usually a camera pointed at the ground or a second audio source.
2. Read the logs when they exist, because the markers hold only a line or two:
   - `_logs/transcripts/<clip>.json`: the full speech, original and English, with speakers.
   - `_logs/<camera>_visual_log.json`: what the picture shows, strong moments, unusable ranges.
   - `_logs/selects_plan.json`: how each range on the selects timeline maps to source clips.
3. If the timeline has no markers with durations, the script falls back to runs of clips.
   Tell the editor the choice will be rougher, and ask whether to transcribe first.

Build one table of candidate moments: where it is, how long, who speaks, what is said
(original and English), what the picture shows, which angles are usable.

## Step 3: choose

Work from the brief, in this order.

- **Theme.** Judge by meaning, not keywords: "you're scared, aren't you?" belongs in a scene
  about the mask even though the word isn't there. Read the surrounding lines before deciding.
- **People.** Match on the speaker and on who is in the picture. Speaker names from machine
  transcripts are guesses; carry the uncertainty into the plan ("Robert, name unsure").
- **Beat list.** Find the best moment for each beat, in the editor's order. One moment per
  beat unless they ask for more. Say which beats you couldn't fill.
- **Target length.** Add up the moments. If over, drop the weakest whole moments first, and
  say which. Then trim tails: dead air after an answer, a repeated question. If under, say by
  how much; don't pad with filler to hit a number.
- **Order.** The beat list's order if there is one. Otherwise the order that tells it best,
  and say which you used: as shot, or grouped (for example the two mask questions together).
- **Single cam only: pick the angle per moment.** Prefer the main camera unless its picture
  is marked unusable for that range or another angle clearly shows the moment better.
- **Trim to the moment.** A marker range can be tightened, or widened to finish a sentence,
  but stay inside what's on the selects timeline.

Where an answer or reaction ends is often a guess. Mark those.

## Step 4: show the plan and wait

Show the plan before building anything. The editor knows the footage and the story better
than the transcripts do, and changing a list is free while rebuilding a timeline is not.

Use this shape:

```
Scene: <name>   Layout: <multicam stacked | single cam>   From: <selects timeline>
Length: 1:32 (target 1:30)

 #  Beat / what it is          Who             Line (English)                  Length  Selects TC   Angle
 1  The question               César           "What does the mask give you…"   0:18   01:05:12     C80
 2  …

Left out: <moment> (why), …
Couldn't fill: <beat> (nothing in the selects fits)
To check: <uncertain speakers, guessed endings, unclear audio>
```

Then ask whether to build it, and say they can add, drop, reorder or trim moments, swap an
angle, or point at a moment of their own by timecode or description. When they suggest a
moment, find it on the selects timeline and add it; if it isn't in the selects, say so and
offer to look in the full stringout. Show the updated plan when the change is more than a
small one. Build only on a clear yes.

## Step 5: build

1. Fill `SETTINGS` in `scripts/build_scene.py`: `source`, `name`, `mode` (`stacked` or
   `single`), and one entry per moment with `in`, `out`, `title` (the marker name), `note`
   (who, original line, English line, source clips) and, for single cam, `video_track`.
2. Run it with `dry_run: True`. Check the pieces and `skipped` against the plan.
3. Run it with `dry_run: False`. It creates the timeline with the selects timeline's tracks,
   places each moment back to back, carries over clip volumes, channel choices and which
   clips were disabled, links picture to its sound, and adds one marker per moment.
4. Read the result: `failed` should be empty and `frames` should match the plan's length.

Clip levels come across from the selects. If the selects were never levelled, run
`resolve-level-audio` on the new timeline.

## Step 6: check and report

- Count: every planned moment has a marker and clips under it.
- Length: matches the plan.
- Look: pull a thumbnail sheet across the timeline (`get_thumbnails`) and check each moment
  shows what the plan says.
- Save the plan beside the footage as `_logs/scenes/<scene name>.json` (the brief, the
  moments, what was left out), so the scene can be rebuilt or revised.

Report: the timeline name and length, the moments in order, what was left out and why, what
you couldn't fill, and what to check by ear. Say plainly that you haven't watched or listened.

Then offer, once each, what usually comes next:
- room tone, if the scene cuts between dialogue clips (`resolve-room-tone`)
- subtitles for the scene
- recording the scene on the Wovea board (`record-scenes-wovea`)
- another version: shorter, a different order, the other layout

## Revising a scene

When the editor asks for changes after the build, change the plan and build a new version
(`v02`) rather than editing the timeline in place: they may already have cut into `v01`.
Offer to mark the old one `-DELETE` once they're happy with the new one.
