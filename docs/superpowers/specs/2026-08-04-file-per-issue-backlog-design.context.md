# Context — file-per-issue backlog design

## Original request

James asked for the merits of changing the product backlog system to one file
per issue. Motivation, stated during the brainstorm: (1) he watched the
monolithic `product-backlog.md` grow enormous in another project running this
plugin; (2) discoverability — an entry's title never appears in a filename, so
nothing (file search, fuzzy-open, directory listing) can find an idea without
opening and scanning the monolith.

## Locked-in design decisions

1. **No migration machinery** — superseded at the spec gate: James declared
   the format greenfield ("just manually migrate all my projects yourself and
   we'll be done with old format"), and all five known monoliths were
   hand-migrated on 2026-08-04. The earlier offer-once decision (detect, ask,
   stamp declines, dual-format shim) is void; no reader looks for
   `product-backlog.md`.
2. **No index file** — frontmatter + grep; the directory is the index. (Thin
   index rejected: reintroduces the contended shared file and can drift.)
3. Filenames are `PB-NNNN-<slug>.md`; slug kebab-case, 2–6 words from the
   summary (widened from the brainstorm's 3–6 during review so a naturally
   two-word distillation like `delivery-recording` conforms), minted once and
   **frozen**. James explicitly asked that the filename carry an indication of
   what the entry is.

## Explicit non-goals

- No change to entry lifecycle, decision-outcome table, advisor eligibility, or
  sweep semantics — storage layout only.
- No renaming after mint.
- No index file of any kind.
- Historical specs/plans mentioning the old path are not edited.
