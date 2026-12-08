---
name: "record-scenes-wovea"
description: "Use after pulling selects in DaVinci Resolve to record the scenes on a Wovea board as Scene cards: stills, clip list, who is in it, a short summary. Triggers: 'record the scenes in Wovea', 'log my selects to Wovea', 'make scene cards from my selects', 'add this scene to the board'."
---

# Record scenes in Wovea

After selects are pulled, record each scene on a Wovea board as a **Scene card**: a few stills,
the clips with in and out timecodes, who is in it, and a short summary. The skill suggests
scenes from the selects; the editor can also name a scene of their own ("the moments when
passers-by ask Carlito a question") and the skill finds the material for it.

A "scene" here is loose, as in documentary: a bucket of material about one moment, place,
person or idea. It is not a scripted slug line.

Works only through two MCP servers: the **DaVinci Resolve MCP** and the **Wovea MCP**. Never
call Resolve or Wovea over HTTP directly.

## Ground rules

- **Propose first.** Nothing is written to Wovea, and nothing is created in Resolve, until
  the editor approves the plan.
- **Story content goes on cards, never on notes.** Notes on a Wovea board are for feedback on
  your work.
- Never modify, move or delete camera files. Never edit or delete an existing timeline.
- A bad or missing still is skipped and reported, never silently dropped.
- Delete full-resolution still exports from the scratch folder on every exit path.
- Do not launch Resolve. If it is not running with a project open, stop and say so.
- Say what is a guess: speaker names, where a silent answer ends, machine-transcribed wording.

## What you need

- Resolve Studio running with the project open, reachable through its scripting tools
  (`run_script`, `get_thumbnails`, `get_image`, `search_scripting_api`; `run_script` takes
  script text, not a file path). If the server offers `describe_timeline`, prefer it to
  scripting a walk of the timeline.
- The Wovea tools: `list_boards`, `get_board`, `list_card_kits`, `add_card_kit`,
  `list_card_schemas`, `list_custom_cards`, `create_custom_card`, `update_custom_card`,
  `place_card`, `upload_asset`, `request_upload`, `finalize_upload`.
- Helpful when present: the `_logs/` folder that `resolve-pull-selects` writes beside the
  footage (`transcripts/`, the visual logs, `camera_sync.json`, the selects plan).

## Step 1. Preflight

Stop with a specific message on any failure.

1. Resolve is running and a project is open.
2. The Wovea tools above are present and `list_boards` works. If it fails: "The Wovea MCP
   token needs refreshing."
3. `list_card_kits` returns a kit with id `scenes` that contains kind `scene`. If not, stop
   with: **"This Wovea server doesn't have Scene cards yet."** Do not substitute notes or a
   home-made card type.
## Step 2. Find out where things are

Ask in one message, offering the defaults. Skip any question the conversation already answers.

1. **Which board?** Show `list_boards`, or take a new board name. Do not create it yet.
2. **Where are the selects?** Default: the selects timeline that `resolve-pull-selects`
   built, with its markers (blue = quote, green = visual) and its `_logs/` folder. Other
   layouts: one selects timeline per scene; clips in bins marked by colour, flag or keyword.
   If the project does not match the answer, ask again.
3. **Timecodes:** source timecode (from the camera file, so the clip can be found again) or
   record timecode (where it sits in the timeline). Default: source.
4. **Stills per scene:** default 4 (a card holds up to 12).

Once the board is known, read the Scene card's real fields: `list_card_schemas` if the board
already has the kit, otherwise from the result of `add_card_kit` in step 6. Use what the
server reports. The expected shape is in "Scene card fields" below; the server wins if they
differ.

## Step 3. Gather the scenes

Scenes come from two places. Do both.

**Your suggestions.** Group the selects into scenes using, in this order: scene labels in the
`_logs` visual logs and transcripts; marker names and notes on the selects timeline; bins or
timelines named for a scene. Keep the number of scenes workable (roughly 5 to 15 for a shoot
day); merge thin ones.

**A scene made of several moments.** When the editor's scene is a set of distinct moments
(twelve passers-by each asking a question), make one Scene card per moment, each with its own
still, clips and wording, plus one overview card for the set. Say this in the proposal so the
editor can ask for a single card instead.

**The editor's own scenes.** Ask: "Is there a scene you'd like that I haven't suggested?"
The editor may describe one in plain words. For each:

1. Search for it: transcripts first (who says what, questions, names), then marker notes, then
   the visual logs. Use frames (`get_thumbnails`) to confirm when the description is visual.
2. Decide the in and out of each snippet. When the action continues after the words (a mimed
   answer, a reaction), extend the out and say it is a guess.
3. List what you included, what you left out and why, and anything where you could not tell
   whether it fits. The editor decides those.
4. Ask: **"Should I also build a timeline for this scene?"** Build one only on a yes, as a new
   timeline (never by changing an existing one), then level the clips you added if the
   `resolve-level-audio` skill is available.

For every scene collect: clip rows (clip name, in, out, a short note), people, a one-line
where/when, a 1 to 3 sentence summary, and candidate still frames.

## Step 4. Stills

For each scene, prompt the editor to choose stills so the card is visual:

1. Look at candidate frames from that scene's selects (`get_thumbnails` over each clip range,
   `get_image` for a closer look). Prefer frames that show who and where at a glance: a clear
   face, the defining action, the location. Avoid motion blur, closed eyes, frames flagged
   unusable in the visual log.
2. Suggest the default number of stills per scene, each as clip name plus timecode plus a few
   words on why.
3. Ask the editor to keep, swap or add. They can give a timecode, name a moment ("the close-up
   with the ice lolly"), or mark frames in Resolve for you to pick up.
4. A scene with no usable frame gets a card without images, and you report it.

## Step 5. Propose, then wait

Show the whole plan in chat: for each scene its name, where/when, summary, people, clip rows
and stills; plus any timelines you would build. The editor can rename, merge, drop or reorder
scenes and change stills. Write nothing until they approve.

## Step 6. Write to Wovea

1. `add_card_kit` with `scenes` on the board (safe to repeat).
2. Export the approved stills from Resolve as JPEGs to a scratch folder (see "Exporting
   stills"). Upload each to the board: `upload_asset` when the file is 4 MB or smaller,
   otherwise `request_upload`, PUT the file, then `finalize_upload`. Keep the returned
   `fileId`s. Read each upload tool's description before the first call.
3. `list_custom_cards` first. If a Scene card with the same name is already on the board,
   `update_custom_card` it: append new clip rows, skipping rows that match an existing one on
   clip + in + out. Ask before overwriting a summary, since the editor may have edited it.
   **`update_custom_card` replaces the whole `values` object.** Send every field, not only
   the one you are changing, or the rest is wiped.
4. Otherwise `create_custom_card` with all values, then `place_card`. Lay the cards out in
   story order. If the board has Rails, ask which Rail they go in.
5. Set `status` to `Selected`.

## Step 7. Report

Cards created and updated, stills uploaded, timelines built, and everything skipped with the
reason. Repeat the guesses the editor should check by ear or eye.

## Scene card fields

Kind `scene`, values keyed by field key. Confirm against the server before relying on this.

| Key | Type | Notes |
|---|---|---|
| `name` | text, title, required | Free text: "Sc 12 · INT. KITCHEN" or "Passers-by ask Carlito" |
| `where_when` | text | One line |
| `images` | media, up to 12 | Array of `{ "fileId": "<id>" }`; ids come from Wovea uploads, never URLs; order is display order |
| `summary` | richtext | 1 to 3 sentences on what happens |
| `people` | text | Comma-separated |
| `clips` | cliplist, up to 100 rows | Array of `{ "clip": "<name, 120 max>", "in": "HH:MM:SS:FF", "out": "HH:MM:SS:FF", "note": "<280 max>" }` in story order |
| `status` | select | `Planned`, `Shot`, `Selected`, `In the cut` |

## Timecodes

- Source timecode = the clip's start timecode plus the offset into the clip, at the clip's
  own frame rate (including drop-frame). Read `Start TC` and `FPS` from the media pool item.
- Mixed frame rates: Resolve plays every clip at real-time speed, so convert seconds to
  frames with the clip's rate for source timecode and the timeline's rate for record timecode.

## Exporting stills

Run once end to end on 2026-12-08 (Resolve Studio 21.2, macOS). What worked:

1. With the scene's timeline current, for each approved frame call
   `timeline.SetCurrentTimecode(tc)` then `project.ExportCurrentFrameAsStill(path)` with a
   `.jpg` path in a scratch folder. This works from the Edit page; no page switch is needed.
2. **Log footage exports flat.** If the visible clip has no grade, set a conversion LUT on its
   node 1 (`item.GetNodeGraph().SetLUT(1, lut)`), export, then clear it again
   (`SetLUT(1, "")`). Leave clips that already have a grade alone. Tell the editor which LUT
   you used.
3. Check which clip is visible at that frame: an enabled clip on a higher video track covers
   the one below it.
4. Downscale to 1920 px on the long edge (`ffmpeg -vf scale=1920:-2 -q:v 3`), and look at a
   contact sheet of the results before uploading. Drop weak frames and say so.
5. Upload: `request_upload` (name, `image/jpeg`, exact byte size), PUT the bytes to the
   returned URL with the `Content-Type` header from a process that has network access (a
   `run_script_unsafe` script using `urllib` works; the device shell may not reach the storage
   host), then `finalize_upload`. The `fileId` equals the `uploadId`. `upload_asset` needs the
   file base64 in the tool call, which is impractical for more than a tiny image.

Fallbacks if step 1 fails, at most two attempts each: grab a still on the Color page into a
gallery album and export the album's stills; export PNG and convert. If nothing works, record
the cards without images and list the approved stills so the editor can add them by hand.

Clean up: remove the scratch folder. Where deleting is not permitted, rename it with a
`-DELETE` suffix and tell the editor.
