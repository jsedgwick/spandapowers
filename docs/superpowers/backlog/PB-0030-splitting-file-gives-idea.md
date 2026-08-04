---
id: PB-0030
status: open
decision: undecided
observed: 1 · last 2026-08-04
origin: spec · 2026-08-04 · spec "file-per-issue-backlog"
summary: "Splitting the file gives each idea its own git history — and nothing reads it"
---

# PB-0030 — Splitting the file gives each idea its own git history — and nothing reads it

## Value

Once PB-0023 is its own file, `git log docs/superpowers/backlog/PB-0023-delivery-recording.md` is the complete life story of that one idea: when it was filed, which gate re-observed it, when the decision flipped to promoted, what note each sweep left. Under the monolith that story is unrecoverable — every commit touches the same file and the history is a wall of unrelated churn. The spec treats the frozen slug as a way to keep history "contiguous without needing `--follow`," which means it has already noticed the property, but only as a correctness constraint, never as something a user gets to see. Meanwhile a real user question comes up constantly at gates: "we keep bumping into this idea — how long has it been sitting there, and what did we decide last time?" Today the answer requires reading accreted decision notes that the spec is explicitly trying to keep out of hot read paths.

## Suggestion

Consider whether `/backlog PB-NNNN` should render a timeline alongside the entry — first filed, decision flips with dates, gates that touched it — derived from that file's git log rather than from prose the sweep has to remember to write. It is a read-only feature with no new storage, and it makes the `## Notes` section less load-bearing: notes can stay short because the audit trail lives in history. It also composes with the sweep, which could show "kept open at 4 gates since 2026-07-24" as decision context instead of the user reconstructing it. Probably its own brainstorm rather than something to bolt onto a storage-layout spec.
