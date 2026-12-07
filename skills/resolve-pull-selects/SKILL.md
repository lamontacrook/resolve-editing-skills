---
name: "resolve-pull-selects"
description: "Use when asked to review raw footage, pull selects, transcribe or translate clips, or build selects or stringout timelines in DaVinci Resolve from a folder of camera files."
---

# Pull selects in DaVinci Resolve

Turn a folder of raw footage into synced, marked-up timelines in DaVinci Resolve: a full stringout per scene with select markers, and a selects timeline with subtitles. First run: Carlito documentary, 2026-12-05 (two cameras, Spanish and English speech).

## What you need

- The footage folder connected to the chat, and a shell on that computer with `ffmpeg`, `ffprobe`, `python3` and `numpy`.
- DaVinci Resolve Studio running, reachable through its scripting tools (`run_script`, `run_script_unsafe`, `get_thumbnails`, `search_scripting_api`). Use `run_script_unsafe` only when the script must read or write files on disk.
- Ask the user, if the request does not say: which Resolve project, which scene(s) to separate out, and the spoken languages.

## Ground rules

- Never modify, move or delete camera files. Write everything to a `_logs/` folder beside the footage.
- Add to the Resolve project; do not change or delete existing bins or timelines. To retire something you made, rename it with a `-DELETE` suffix.
- Restore any project setting you change (for example the transcription language).
- Save the project when a timeline is finished.
- Selects made this way are a first pass from transcripts and still frames. Say so in the summary.

## Steps

### 1. Survey

List the folder. Run `ffprobe` on every clip for duration, frame rate, audio streams and start timecode. Note which formats `ffmpeg` cannot decode (camera RAW such as Canon `.CRM`): their video must be viewed through Resolve, though `ffmpeg` can usually still read their audio.

### 2. Import

Confirm the right project is open. Create a bin for the shoot day with one sub-bin per camera and import with `mediaPool.ImportMedia`. Record each clip's `Frames`, `FPS` and `Start TC`.

### 3. Transcribe, two passes

Resolve detects one language per clip, so mixed-language clips come back garbled.

1. Pass 1: `transcriptionLanguage` = `auto`. Run `folder.TranscribeAudio(False)`, poll `project.GetTranscribeAudioStatus()` until `Complete`, then dump `clip.GetTranscription()` for every clip to `_logs/transcripts_pass1_auto/`.
2. Pass 2: `project.SetSetting("transcriptionLanguage", "<code>")` with the main spoken language (`"es"` works; `"Spanish"` is rejected). `folder.ClearTranscription()`, transcribe again, dump to `_logs/transcripts_pass2_<code>/`.
3. Set the language back to `auto`.

Segment times are source timecode. Convert to seconds from clip start using the clip's `Start TC` and frame rate. Drop segments whose text is `(...)`.

Sanity check: compare word counts to clip length, and look at detected languages. A long talking clip with few words, or an unexpected language, means the pass is bad.

### 4. Visual log (delegate, one worker per camera)

Do this only after transcription has finished: Resolve refuses thumbnail exports while a transcription job is running.

- Formats `ffmpeg` can decode: build contact sheets with fast seeking (`ffmpeg -ss T -i file -frames:v 1 -vf scale=320:-1`), about one frame every 8 to 10 seconds, timestamps burned in.
- RAW formats: `get_thumbnails` with `source="media_pool_clip"`, up to 24 frames per call, several spans for long clips.

Each worker writes `_logs/<camera>_visual_log.json`: per clip a scene label, confidence, shot type, a short description, `strong_moments` and `unusable` ranges in seconds from clip start. Workers must not run Resolve scripts or change the project.

### 5. Merge, translate and tag (delegate, one worker per camera)

Per clip, the worker builds one transcript from the two passes (the forced-language pass for that language, the auto pass for the rest), fixes machine errors only when sure, marks unintelligible stretches `[inaudible]`, translates to English, guesses the speaker, tags each segment with a scene, and sets `select: true` with a short reason on complete, quotable thoughts. Output per clip in `_logs/transcripts/`: a `.json` (`start_s`, `end_s`, `speaker`, `lang`, `original`, `en`, `scene`, `select`, `select_note`) and a readable bilingual `.md`.

Give workers the story context, the names of people involved, and what counts as each scene.

### 6. Sync cameras by audio

Skip if there is one camera.

1. Extract mono audio at 2000 Hz from every clip (`-ac 1 -ar 2000 -f s16le`). For multi-channel cameras pick a channel that has signal (`volumedetect`).
2. Find the clock offset between cameras: FFT cross-correlate each B-camera clip against each A-camera clip, score = peak / std of the correlation. When unwrapping the circular lag, the valid range is `-len(B)` to `+len(A)`.
3. The offsets from strong matches should agree to within about a second. Take that as the constant clock offset.
4. Place each A-camera clip against the overlapping B-camera clip with a windowed search (plus or minus 4 s around the clock prediction). Use the audio result when the score is above about 12, otherwise fall back to the clock.

Write `_logs/camera_sync.json`.

### 7. Decide the split

Assign each clip to a scene using the transcript and the visual log together. Either alone gets some clips wrong (a locked-off shot can carry important talk). Leave accidental rolls out and list them in the summary.

### 8. Build the ALL timeline for a scene

- Lay clips out on a shared time axis from the sync, then close gaps between non-overlapping groups to 2 seconds.
- A-camera: `AppendToTimeline([{mediaPoolItem, startFrame: 0, endFrame: Frames, trackIndex: 1, recordFrame}])`, one clip per call. Multi-channel audio spreads across that many mono tracks (four channels fill A1 to A4).
- B-camera: add V2 and an audio track after the A-camera's tracks. Append video (`mediaType: 1`, `trackIndex: 2`) and audio (`mediaType: 2`, the new audio track) separately, then `timeline.SetClipsLinked([v, a], True)`. A plain audio-and-video append collides with the A-camera audio.
- Name the tracks.
- Level the audio of the clips you just appended with `resolve-level-audio` (pass their audio item ids).
- Save the layout to `_logs/layout_<scene>.json`.

Mixed frame rates: Resolve plays every clip at real-time speed, so a 24.00 fps clip in a 23.976 timeline stays in sync and occupies `seconds x timeline fps` frames. Convert clip seconds to timeline frames with the timeline rate, and to source frames with the clip's own rate. Do not conform clips in Clip Attributes.

### 9. Markers

On the ALL timeline add a Blue marker per quote select (name: first words in English; note: camera, clip, time, original and English) and a Green marker per visual strong moment, with durations. When two cameras cover the same speech, keep the A-camera's select and drop B-camera selects that overlap it by more than half. Two markers cannot share a frame; nudge by one.

### 10. Selects timeline

Take all quote selects plus visual moments from non-talking clips. Pad each by 0.5 s, merge ranges closer than 1 s, and for each range append the matching portion of every overlapping clip, stacked by camera as in step 8, back to back. Add one marker per range. Then level the new clips with `resolve-level-audio`.

### 11. Subtitles (when asked)

Write an `.srt` in real seconds from the timeline start. Split long passages into chunks of about 84 characters (two lines of 42) and spread them across the passage in proportion to length. Import the file to the media pool and append with only `{mediaPoolItem, recordFrame: timeline start}`; adding `trackIndex`, `startFrame` or `mediaType` makes it fail or land at the end. Check the first and last caption positions. Tell the user that timing inside long passages is approximate.

### 12. Check and report

- Every intended clip is on the timeline (count items per track).
- Timeline length matches the expected length.
- Spot-check one translation against the raw pass.
- Pull a thumbnail sheet of a finished timeline.
- Sample audio levels on clips with suspiciously few words.

Offer room tone once (see `resolve-room-tone`) when a timeline cuts between dialogue clips.

Report: timelines with lengths and contents, the audio leveling (target and flagged clips), what is in the footage, anything left out, known weak spots (inferred speakers, garbled clips, silent audio), and where the files are.

## Delegation

Use cheaper worker agents for steps 4 and 5; they are high-volume reading and writing. Keep steps 3, 6 and 8 to 11 in the main session, because Resolve is a single shared application and its jobs block each other. If a worker reports that Resolve refused a call, check for a running job, wait, and send the worker back in.