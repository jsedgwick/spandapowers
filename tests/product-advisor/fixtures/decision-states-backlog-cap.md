# Product Backlog

Product-side ideas surfaced by the product-advisor across runs.
Status: open | done | wontfix. Do not delete entries — set status instead.

## PB-0001 — Recover deleted notes from a trash view
- status: open
- decision: undecided
- summary: Recover deleted notes from a trash view
- origin: spec · 2026-07-20 · spec "note-taking-app"
- value: A user who deletes a note by mistake currently has no way to get it back; loss of a note is permanent and silent.
- suggestion: Add a soft-delete "trash" that holds deleted notes for 30 days with a one-tap restore.

## PB-0002 — Pin important notes to the top
- status: open
- decision: undecided
- summary: Pin important notes to the top
- origin: plan · 2026-07-19 · plan "note-taking-app"
- value: A user with a few constantly-referenced notes loses them in the newest-first list and re-scrolls for them every session.
- suggestion: Let a note be pinned so it sorts above the newest-first list.

## PB-0003 — Export notes to plain files
- status: open
- decision: undecided
- summary: Export notes to plain files
- origin: spec · 2026-07-20 · spec "note-taking-app"
- value: A user's notes live only in one local JSON file; there is no way to get them out for backup or use in another tool.
- suggestion: Add an export that writes each note as a plain text/markdown file.

## PB-0004 — Undo an accidental edit with note history
- status: open
- decision: undecided
- summary: Undo an accidental edit with note history
- origin: impl · 2026-07-20 · plan "note-taking-app"
- value: A user who overwrites a note's body by mistake has no way back; the previous content is gone the moment the edit saves.
- suggestion: Keep the last few versions of a note and let the user restore one.

## PB-0005 — Archive old notes out of the main list
- status: open
- decision: undecided
- summary: Archive old notes out of the main list
- origin: standalone · 2026-07-19 · manual
- value: A user with months of accumulated notes wades through stale ones to reach current work, with no way to set them aside short of deleting them.
- suggestion: Let a note be archived — hidden from the main list but kept and viewable.
