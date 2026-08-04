---
id: PB-0009
status: done
origin: spec · 2026-07-27 · spec "configurable-models-and-limits"
summary: "Report what a run actually spent so the user can tell whether a config change worked"
resolution: "folded into spec docs/superpowers/specs/2026-07-26-configurable-models-and-limits-design.md (2026-07-27)"
---

# PB-0009 — Report what a run actually spent so the user can tell whether a config change worked

## Value

The stated problem is cost — 23 dispatches per burndown, ~69 per feature cycle — and the design's answer is a set of knobs. But the user gets no measurement back, so there is no feedback loop: someone who drops `burndown.rounds` from 7 to 4 and moves `reviewer-b` down a tier has no way to see what that bought them, and someone who leaves the defaults alone never learns which pass is eating their cycle. The insight buried in the spec's own Problem section — that volume dwarfs model choice — is exactly what a user has to be *told* the first time, because their instinct is to reach for the model table. Today they would reconstruct it by counting Task calls across three sessions. The burndown already produces a trajectory report, so the reporting habit and the surface both exist; what is missing is the dispatch accounting the config now makes meaningful.

## Suggestion

Close each run with a short spend line — dispatches by role and resolved model, rounds actually run versus the configured cap, and which passes were skipped and why (intent versus config) — and at impl a rolled-up cycle figure. The value is comparative: two runs of the same shape under different settings make the knobs legible in a way the config file's prose cannot. Pairs naturally with PB-0008 (predicted cost before, actual after). If both land they open a further surface: expressing the limit the user actually has in mind — a per-run or per-cycle dispatch budget the burndown degrades gracefully against — rather than making them translate a cost intuition into a round count, a stage list, and seven model rows.
