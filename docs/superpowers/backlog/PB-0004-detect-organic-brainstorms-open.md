---
id: PB-0004
status: done
origin: spec · 2026-07-24 · spec "self-actuating-backlog"
summary: "Detect organic brainstorms of open backlog items and offer to link them"
resolution: "folded into spec docs/superpowers/specs/2026-07-27-backlog-browsing-and-doc-index-design.md (2026-07-27) — run-start surfacing matches the brainstorm topic against open entries and offers the link, writing the same `Promoted-from:` line the promotion path uses."
---

# PB-0004 — Detect organic brainstorms of open backlog items and offer to link them

## Value

The self-actuating-backlog design concedes that a plain user-initiated brainstorm that doesn't go through the run-start launch offer won't auto-close its backlog entry — the sweep catches it later. But the natural behavior for an engaged user is exactly that: they remember the idea and type "let's brainstorm offline-first sync" without any offer. The result is a converged spec for an idea whose entry stays `open` (possibly `promoted-now`, still triggering launch offers for work already done) until a sweep the user may not run for weeks. The user who most actively uses their backlog gets the most stale state.

## Suggestion

At `brainstorming` run start — the same moment it already reads the backlog for the `promoted-now` launch check, so no new read — compare the brainstorm topic against open entries' summaries and, on a plausible match, ask once: "This looks like PB-NNNN — link this brainstorm to it so the entry closes when the spec converges?" On yes, record the same `Promoted-from: PB-NNNN` line the offer path already uses; the close-out flip and resolution line are already specified. One question, only when a match exists, reusing machinery the self-actuating-backlog spec already defines.
