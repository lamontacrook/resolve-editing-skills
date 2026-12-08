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

**Not run yet**
- Writing Scene cards. The `scenes` kit appeared on the server later on 2026-12-08
  (confirmed with `list_card_kits`), but no Scene card has been created by this skill yet.
- The `images` (media) and `clips` (cliplist) field types.
- Exporting stills from Resolve to disk and uploading them (`upload_asset`,
  `request_upload`, `finalize_upload`).
- `update_custom_card` on a re-run.

Run it once after the Scene card ships and correct the "Exporting stills" section with what
worked.
