---
id: PB-0011
status: open
decision: kept-open · 2026-08-03
origin: plan · 2026-07-27 · plan "configurable-models-and-limits"
summary: "Persist a cross-run spend history so a user can tell whether turning a knob actually saved anything"
---

# PB-0011 — Persist a cross-run spend history so a user can tell whether turning a knob actually saved anything

## Value

The stated promise of the feature is "so you can see which knob is worth turning", but the plan deliberately closes that loop off — "No cross-run persistence. Each run reports its own spend and nothing more." That leaves the user with the one thing they cannot act on. A developer who drops `burndown.rounds` from 7 to 3 wants to answer "did that help, and by how much?" — and today they would have to scroll back through three transcripts from before the change and three from after, hand-add the per-role figures, and hope the cycles were comparable. Nobody does that. The measurement half of the feature is real-time only, while the decision it informs is inherently longitudinal. Meanwhile the *prediction* half (`/spandapowers-config`'s dispatches-per-cycle figure) is cycle-level by construction — so the product predicts at cycle scale and measures at run scale, and the two numbers can never be compared, which is exactly the comparison a cost-motivated user wants.

## Suggestion

An append-only spend log — one line per run, written at the run-close moment the spend report already defines, carrying date, stage, the resolved config fingerprint (rounds, stages, model roles), dispatch count, wall-clock, tokens, and rounds-run-vs-cap. Natural home is a user-layer file (`~/.claude/spandapowers-spend.jsonl`) rather than the repo, matching where the spend ceiling already lives; opt-in or trivially deletable, since it records the user's own activity. That unlocks the real surface: `/spandapowers-config` gains a history view — "your last 10 runs averaged 41 dispatches; before you changed `burndown.rounds` on 2026-07-20 it was 68" — turning the config file from a set of guesses into a tuning loop with feedback. It also makes the early-convergence saving legible as a trend rather than a one-off line, and is the only way a user discovers that a stage they pay for never finds anything. Sequencing: ship the per-run report as planned, then add the log — its schema is just the report's fields serialized.
