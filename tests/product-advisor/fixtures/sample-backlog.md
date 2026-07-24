# Product Backlog

Product-side ideas surfaced by the product-advisor across runs.
Status: open | done | wontfix. Do not delete entries — set status instead.

## PB-0001 — Recover deleted notes from a trash view
- status: open
- summary: Recover deleted notes from a trash view
- origin: spec · 2026-07-20 · spec "note-taking-app"
- value: A user who deletes a note by mistake currently has no way to get it back; loss of a note is permanent and silent, which erodes trust in the app as a place to keep anything important.
- suggestion: Add a soft-delete "trash" that holds deleted notes for 30 days with a one-tap restore, before permanent deletion.

## PB-0002 — Organize notes with tags or folders
- status: wontfix
- summary: Organize notes with tags or folders
- origin: spec · 2026-07-20 · spec "note-taking-app"
- value: With only a flat newest-first list, a user with many notes has no way to group related notes; finding a related set means scrolling the whole list.
- suggestion: Let notes carry tags (or live in folders) and filter the list by tag.
- resolution: Declined 2026-07-21 — v1 stays a flat list; revisit once note volume justifies it.

## PB-0003 — Pin important notes to the top
- status: done
- summary: Pin important notes to the top
- origin: plan · 2026-07-19 · plan "note-taking-app"
- value: Users lose track of a few notes they refer to constantly.
- suggestion: Let a note be pinned so it sorts above the newest-first list.
- resolution: Folded into the plan 2026-07-19.
