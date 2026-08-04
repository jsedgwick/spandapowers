---
id: PB-0031
status: wontfix
decision: undecided
observed: 1 · last 2026-08-04
origin: spec · 2026-08-04 · spec "file-per-issue-backlog"
summary: "Deleting the monolith breaks every citation pointing at it"
resolution: "mooted at the 2026-08-04 spec gate — the greenfield pivot deleted all five monoliths by hand-migration with no signpost machinery; stale citations to the old path are accepted, the migration commits carry the pointer"
---

# PB-0031 — Deleting the monolith breaks every citation pointing at it

## Value

The migration deletes `docs/superpowers/product-backlog.md` in the same commit, and the spec states outright that "historical specs and plans that mention the old path are records, not code, and are not edited." So a user reading a 2026-07-24 plan that says "see `docs/superpowers/product-backlog.md`" — or following a link from a PR comment, a commit message, or another repo — lands on nothing. The path resolves to a deleted file with no signpost. This lands hardest on exactly the person the design is meant to serve: someone doing archaeology on why a decision was made, following the paper trail the workflow deliberately produces.

## Suggestion

Consider whether the migration should leave a signpost behind rather than a hole — the tricky part being that anything named `product-backlog.md` re-arms the migration trigger's first condition, so a naive tombstone is not free. Options worth weighing at spec time: make the trigger require old-format *entries* rather than mere file presence so a stub is inert; or put the signpost somewhere else entirely and mention the move in the migration commit body. Either way the user-visible goal is that a stale citation leads somewhere, not nowhere.
