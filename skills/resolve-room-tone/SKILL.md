---
name: "resolve-room-tone"
description: "Use when asked to create, add or fill room tone (ambience, presence, background fill) in DaVinci Resolve. Also offer it, once per timeline, when a dialogue timeline has cuts or gaps that will sound choppy: after building a rough cut, stringout or selects, after leveling dialogue, after removing silences or jump cuts, before export, or when the user says the audio drops out or sounds choppy."
---

# Room tone in DaVinci Resolve

Build a clean, seamless room tone from the quiet moments in the production audio, and lay it
on its own track so cuts and gaps between dialogue clips don't drop to dead silence.

Runs on request. Otherwise **offer** it when it would help (below), and run it only if the
user says yes.

## When to offer

Offer once per timeline, in one sentence, when any of these apply:

- You just built or changed a timeline of dialogue cut from several takes or clips (rough cut,
  selects, stringout, paper edit).
- You just leveled dialogue with `resolve-level-audio`. Leveling raises quiet clips' background
  noise, so the cuts between clips become more noticeable.
- The timeline has gaps between dialogue clips, or silences were removed (jump cuts).
- The user is about to export or send to a mix, and there's no room tone yet.
- The user says the audio sounds choppy, drops out, or has "dead air".

Example: "There are 7 gaps between dialogue clips where the background will drop out. Want me
to build room tone from the location audio to fill them?"

Don't offer when the timeline has no dialogue, already has a room tone track or room tone
clips, or the user said no for this timeline. On a no, store it so you don't ask again:
`tl.GetMediaPoolItem().SetThirdPartyMetadata({"roomTone.offer": "declined"})`. Check that key
before offering.

## What you need

- The footage folder on the user's computer, and a shell there with `ffmpeg`, `ffprobe`,
  `python3` and `numpy` (same as `resolve-pull-selects`).
- DaVinci Resolve Studio reachable through `run_script`.
- `scripts/roomtone.py` (finds and builds the tone; runs on the user's computer) and
  `scripts/place_room_tone.py` (places it; paste into `run_script`).

## Ground rules

- Never modify, move or delete camera or audio files. Write room tone files to
  `_logs/room_tone/` beside the footage.
- Add a new track. Don't change existing clips or tracks. To undo, retire the track (disable it
  and rename it `Room Tone-DELETE`); don't delete.
- Room tone has to come from the **same location** as the dialogue it sits under. Different
  rooms or exteriors need separate tones.
- Show the plan and get a yes before adding anything to the timeline.

## Steps

### 1. Ask

Ask together, as choices where possible:
- Which timeline (confirm the open one).
- **Did you record room tone on location?** A dedicated recording is always better. If yes,
  where is it, or which clip.
- Is the timeline **one location or several**? If several, which time ranges belong to which
  location. Scene markers or the scene names from `resolve-pull-selects` can tell you.
- **Placement:**
  - **Fill gaps and cuts** (recommended): tone only where dialogue is missing, overlapping each
    side slightly, at the dialogue's background level.
  - **Continuous bed**: one layer under the whole stretch, about 6 dB lower. Smooths every cut,
    but adds a little noise under all dialogue.

### 2. Find the source files

With `run_script`, list the dialogue clips in each location's range and their media files
(`item.GetMediaPoolItem().GetClipProperty("File Path")`). Ask for access to the folder that
holds them if it isn't connected yet.

### 3. Find quiet stretches

Copy `roomtone.py` to a scratch folder on the user's computer and run:

```
python3 roomtone.py analyze --out _logs/room_tone/<location>_candidates.json [--avoid speech.json] FILE...
```

- Pass a dedicated room tone recording on its own if there is one; it will score best.
- If `resolve-pull-selects` transcripts exist (`_logs/transcripts/*.json`), build an avoid
  file from their `start_s`/`end_s` segments, so it never picks stretches with speech.
- It picks the channel with the most signal; use `--channel` to force one (the same channel
  the dialogue uses).

Tell the user the best stretches (file and time) so they can listen if they want.

### 4. Build the tone

```
python3 roomtone.py build --candidates _logs/room_tone/<location>_candidates.json --length <seconds> --out _logs/room_tone/<location>_roomtone.wav
```

- Length: at least 60 s, or as long as the longest gap plus a few seconds. Longer tones repeat less.
- It stitches the top stretches with crossfades in shuffled order, sometimes reversed, so there's
  no audible loop. It keeps the original level; matching happens in Resolve.
- The file name must contain `roomtone`, so `resolve-level-audio` leaves it alone.
- Use `--pick FILE@START-END` to choose stretches by hand (for example after the user listened).

### 5. Plan the placement

Fill `SETTINGS` in `place_room_tone.py`: one `tones` entry per location with its time range and
`source_files` (from the tone's `.json`), plus the placement. Run with `"mode": "plan"`.

It finds gaps between dialogue clips on enabled dialogue tracks, skips anything existing room
tone clips already cover, and sets the level. By default the level is the median clip gain the
dialogue got from leveling, so the tone matches the dialogue's background as heard. A bed sits
6 dB lower.

Show the user: how many fills, total seconds, the level, and the first few times. Ask "Add room
tone here?"

### 6. Place

On yes, run with `"mode": "apply"`. It imports the tone into a "Room Tone" bin, adds a mono
audio track named "Room Tone", lays the tone into each fill (moving through the file so
neighbouring fills don't start on the same sound), and sets the clip volume. Save the project.

If a "Room Tone" track already exists, it stops. Ask whether to retire the old one
(`"mode": "retire"`) or use another track name.

### 7. Check and report

- Count the items on the new track and compare with the plan.
- Play-check suggestion: ask the user to listen across two or three cuts. If the tone is too loud
  or too quiet, change `volume_db` on the track's clips in one script call
  (`item.SetProperty("AudioVolume", v)`) rather than rebuilding.
- Report: the tone file(s), where they came from, the track, how many fills, the level, and how to
  undo (retire the track).

## Notes

- Leveling after room tone: if dialogue is leveled again later, the tone's level may need
  updating. Run the plan again and compare the suggested level.
- Very noisy or changing backgrounds (traffic, HVAC switching on and off) make poor room tone.
  Say so, and suggest a dedicated recording or a gentler bed.
- Resolve can't add audio fades through scripting. Fills start and stop under the neighbouring
  clips' overlap, which hides the edges when levels match.
