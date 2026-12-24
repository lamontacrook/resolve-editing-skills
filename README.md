# resolve-editing-skills

Skills that let Claude help edit in DaVinci Resolve by prompt: review footage, pull selects,
build scenes, fix the sound, and share a project with a collaborator. They grew out of
cutting a documentary short, and are written to work on any project.

Each skill is a folder under `skills/` with a `SKILL.md` (the instructions Claude follows)
and, for some, scripts it runs. You don't call a skill by name. You describe what you want
("pull selects from yesterday's shoot", "the levels jump between clips") and Claude picks the
skill that fits.

## The skills

| Skill | What it does | Say something like |
|---|---|---|
| [`resolve-pull-selects`](skills/resolve-pull-selects) | Turns a folder of raw footage into synced, marked-up timelines: a full stringout per scene with select markers, and a selects timeline. Transcribes, translates, logs the picture and syncs cameras by sound. | "Review the footage in this folder and pull selects." |
| [`resolve-create-scene`](skills/resolve-create-scene) | Builds a new scene timeline from chosen moments on a selects timeline: by theme, by people, to a target length, or from a beat list. Shows its plan first and asks whether you want multicam stacked or single cam. | "Make a 90-second scene of everyone asking about the mask." |
| [`record-scenes-wovea`](skills/record-scenes-wovea) | After selects, records each scene on a Wovea board as a Scene card: stills, the clips with timecodes, who is in it, a short summary. Suggests scenes and takes yours. | "Record the scenes from these selects in Wovea." |
| [`resolve-find-jump-cuts`](skills/resolve-find-jump-cuts) | Finds the jump cuts on a timeline (one shot with a bit of time cut out), shows each as the frame before the cut beside the frame after, and marks them. On request it suggests cutaways as stills, and builds the one you pick on a copy. | "Find the jump cuts on this timeline." |
| [`resolve-level-audio`](skills/resolve-level-audio) | Brings dialogue clips to the same loudness so cuts don't jump in level. Runs on request, and by itself whenever Claude adds clips to a timeline. | "Level the audio on this timeline." |
| [`resolve-room-tone`](skills/resolve-room-tone) | Builds a seamless room tone from the quiet moments in the production audio and lays it on its own track, so gaps and cuts don't drop to silence. Offered when a timeline would benefit. | "The audio drops out between clips. Add room tone." |
| [`resolve-cloud-collab`](skills/resolve-cloud-collab) | Walks editors through sharing a project on Blackmagic Cloud with the media on each person's own drives: the cloud library, the handoff, checking a drive against a manifest, Path Mapping, and day-to-day habits. | "Tom sent me a manifest. Check my drive against it." |

## How they fit together

```
raw footage
   │  resolve-pull-selects        stringouts and a selects timeline, with markers and logs
   ▼
selects timeline
   │  resolve-create-scene        a scene timeline built from chosen moments
   │  record-scenes-wovea         the scenes recorded on a board
   ▼
scene timelines and rough cut
   │  resolve-find-jump-cuts      jump cuts found, shown as stills and marked
   │  resolve-level-audio         even levels (also runs whenever clips are added)
   │  resolve-room-tone           fill under the dialogue
   ▼
resolve-cloud-collab              share the project; each editor keeps their own media
```

You can use any one by itself. The later skills work better after `resolve-pull-selects`,
because they read the markers it adds and the `_logs/` folder it writes beside the footage.

## What you need

- **DaVinci Resolve Studio** for everything that builds or changes timelines. Those skills
  drive Resolve through its scripting tools, which the free version doesn't have.
  `resolve-cloud-collab` is the exception: a collaborator on the free version can use it to
  check their drive and set up Path Mapping.
- **Claude connected to Resolve and to the computer with the footage.** In practice that
  means the Claude desktop app, with the Resolve connector and the footage drive added as a
  folder.
- **`ffmpeg`, `ffprobe` and `python3` (with `numpy`)** on that computer, for the skills that
  read audio or footage files (`resolve-pull-selects`, `resolve-room-tone`).
- **The Wovea connector**, for `record-scenes-wovea` only.

## Installing

Add the skill folders you want to Claude as skills. A skill is the whole folder, scripts
included, not only its `SKILL.md`. Where your Claude app lets you add skills, zip a skill's
folder (it must contain `SKILL.md`) and upload it; in Claude Code, copy the folder into your
skills directory. Update a skill the same way when this repo changes.

## Conventions the skills share

- **Nothing destructive.** Camera files are never modified, moved or deleted. Existing bins
  and timelines are left alone; new work goes on new timelines.
- **`-DELETE` instead of deleting.** To retire something, the skills rename it with a
  `-DELETE` suffix and leave the removal to you.
- **Plan first.** The skills that choose material or move files show what they intend and
  wait for a yes.
- **Logs beside the footage.** Transcripts, visual logs, sync data and plans go in a `_logs/`
  folder next to the footage; collaboration files go in `_collab/`.
- **First passes, labelled as such.** Selections come from transcripts and still frames.
  Claude hasn't watched or listened, and the reports say what to check by eye and ear.

## Status

These are working tools, not a finished product. Each has been run on a real project at
least in part; `resolve-find-jump-cuts` has been run for finding, marking and cutaways; its other fixes
(punch-in, dissolve) have not; `record-scenes-wovea` keeps its own status notes in its folder. The newest,
`resolve-create-scene`, is written from a scene that was built by hand and has not yet been
run end to end. The Windows scripts in `resolve-cloud-collab` have had less testing than the
macOS ones.
