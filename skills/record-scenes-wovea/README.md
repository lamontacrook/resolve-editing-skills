# record-scenes-wovea

Records the scenes from a selects pass in DaVinci Resolve onto a Wovea board as Scene cards.
Replaces the planned `resolve-selects-to-scenes` skill.

## Status (2026-12-08)

Written from a working session on the Carlito documentary, where the same job was done by
hand: a "questions to Chaplin" scene was found from the transcripts, built as a timeline and
recorded on a board.

**Done live in that session**
- Finding an editor-described scene from the `resolve-pull-selects` transcripts and logs.
- Building a separate timeline for that scene and levelling it.
- Reading frames with `get_thumbnails`.
- Wovea: `list_boards`, `get_board`, `list_card_kits`, `list_card_schemas`,
  `create_custom_card`, `place_card`, lanes.

**Run end to end on 2026-12-08** (one scene, "Passers-by ask Chaplin questions")
- `add_card_kit` with `scenes`; the Scene schema matched the expected fields.
- Stills: `ExportCurrentFrameAsStill` from the Edit page, temporary LUT for ungraded log
  clips, downscale, `request_upload` + PUT + `finalize_upload` (11 stills).
- `create_custom_card` with `images` (media) and `clips` (cliplist, 29 rows, source
  timecode) and `place_card`.

**Learned the hard way**
- `update_custom_card` replaces all values; a rename wiped a card until the full values were sent again.
- The editor wanted one Scene card per question, not one card for the whole set.

**Not run yet**
- Appending clip rows to an existing card on a re-run without duplicates.
- The interactive stills step with an editor choosing; in the first run the stills were
  picked by the agent and offered for swapping afterwards.
- Boards with Rails chosen by the editor, and more than one scene in a run.
