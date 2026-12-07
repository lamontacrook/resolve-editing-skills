---
name: "resolve-level-audio"
description: "Use when asked to level, balance, even out or normalize dialogue or clip audio in DaVinci Resolve. Also use automatically, without being asked, every time you add clips to a Resolve timeline (any skill, any step): level the clips you just added."
---

# Level audio in DaVinci Resolve

Bring every dialogue clip to the same loudness by setting each clip's volume
(Inspector → Audio → Volume), so cuts between clips don't jump in level. This is clip
leveling for the edit, not the final mix or delivery loudness.

## When this runs

1. **On request**: "level the audio", "even out the interviews", "the levels jump".
2. **Automatically, after you add clips to a timeline.** Any time you append or insert clips
   (building a stringout, a selects reel, a rough cut, or adding one clip), level the clips
   you just added before moving on. Don't ask first. It is quick and undoable. Report it in one
   line, plus any flags.

## What you need

- DaVinci Resolve **Studio 21 or later**, reachable through its scripting tools (`run_script`).
  Older versions or the free version have no audio-level scripting: say so, and offer the
  manual way (select clips → right-click → Normalize Audio Levels).
- `scripts/level_audio.py`: paste it into `run_script` with `SETTINGS` filled in.

## The target

The target is stored on the timeline (Resolve metadata `levelAudio.targetLUFS`) the first
time you apply, and reused after that.

- **No stored target and the user is present:** ask once, as a choice:
  - **-23 LUFS** (default): broadcast / EBU R128 level. Leaves the most headroom for music and the mix.
  - **-20 LUFS**: a common working level for web documentary dialogue.
  - **-16 LUFS**: loud, for podcasts and social. Little headroom.
- **No stored target and no one to ask** (automatic run mid-task): use -23 and say so.
- Explain if asked: this is per-clip loudness. Delivery loudness (for example -14 LUFS for
  YouTube) is set on the final mix or at render, not by pushing every clip up.

## On request

1. Confirm the open project and timeline. Ask which part, if unclear: the whole timeline, some
   tracks, or some clips.
2. **Dry run** (`"mode": "dry_run"`). Nothing changes.
3. Show a short summary: how many clips, the typical gain, and every flagged clip with its time
   and reason. Say which tracks and clips are skipped and why (see below).
4. Ask "Apply these levels?" On yes, run `"mode": "apply"`.
5. Keep the returned `undo` map in the conversation. To undo, run `"mode": "undo"` with it.
6. Run the dry run again to confirm the clips now report "at target", then save the project
   (`resolve.GetProjectManager().SaveProject()`).

## Automatically, after adding clips

1. Collect the unique ids of the **audio** items you just added. `AppendToTimeline` returns the
   new TimelineItems. Include the audio items linked to each new video item
   (`item.GetLinkedItems()`), and audio-only items appended separately.
2. Run `"mode": "apply"` with `"item_ids"` set to those ids. Don't do a separate dry run.
3. Report in one line, e.g. "Leveled 14 new clips to -23 LUFS (2 flagged)", then list the flags.
   Keep the undo map.
4. Carry on with the task.

## What it leaves alone

- Muted/disabled and locked tracks.
- Tracks or clips whose name contains music, score, sfx, fx, room tone, ambience, atmos or wild.
  These aren't dialogue. Room tone is set by `resolve-room-tone` to match the dialogue.
- Clips with no usable audio (below -60 LUFS), or very quiet ones (below -45 LUFS). These are
  probably silence or the wrong channel, so they're flagged instead of boosted.
- Track faders, buses and effects. Only clip volume changes.

Linked channels of one clip (for example four mono camera channels) get **one** gain, set by the
loudest channel, so their balance stays as it was.

## Flags and what to offer

- **Loud peaks limit the boost.** A clap, bang or laugh stops the clip from coming up without
  peaking. Offer Dialogue Leveler on that clip:
  `item.SetProperty("AudioDialogueLevelerEnabled", True)` (works on the active timeline only),
  then measure again.
- **Very quiet / no usable audio.** Check whether another channel of the same clip has the
  dialogue (multi-channel cameras), or whether it's an accidental roll.
- **Boost or cut capped** (more than +12 / -24 dB). The source is far off. Point it out
  rather than forcing it.
- **Could not set volume.** Fall back to `timeline.NormalizeAudioLevel([items],
  {"normalizationMode": standard, "targetLoudness": target, "setLevelMode":
  resolve.NORMALIZE_AUDIO_SET_LEVEL_INDEPENDENT})`, then measure again.

## Long timelines

`run_script` stops after 60 seconds. If the result has a `next_offset`, run again with
`"offset"` set to it, and pass along the returned `undo` map and `fader_mode`, until
`next_offset` is None.

## After leveling

If the timeline is dialogue cut from several takes, and there's no room tone track yet, offer
room tone once: "Leveling raises the background noise of quiet clips too. Want me to build a
room tone track so the cuts sound smooth?" If yes, use `resolve-room-tone`. Don't ask again
for the same timeline.
