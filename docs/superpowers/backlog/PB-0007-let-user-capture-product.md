---
id: PB-0007
status: open
decision: promoted · 2026-08-04
observed: 2 · last 2026-08-04
origin: impl · 2026-07-24 · plan "self-actuating-backlog"
summary: "Let the user capture their own product idea into the backlog mid-run"
---

# PB-0007 — Let the user capture their own product idea into the backlog mid-run

## Value

The self-actuating backlog completes a full product-management loop — capture, resurface, decide, promote-to-brainstorm, sweep, retire — but the one actor who cannot put anything into it is the human. Every PB-NNNN entry originates from the advisor agent; a developer who has their own product idea while working ("we should let users export to CSV") has no first-class way to drop it in. Their options are to hand-edit product-backlog.md (fragile: invent the next ID, the decision/origin/summary fields, hope de-dup respects it) or wait and hope the advisor independently surfaces the same thought. The whole machine — lifecycle, decision prompts, promotion, sweep — would serve a human-authored idea exactly as well as an advisor-authored one, yet the human, closest to the product, is the only party locked out of the inbox. This is the natural mirror of PB-0001 (which built the act-on-it half): the loop can now be emptied intelligently but can only be filled by one source.

## Suggestion

A lightweight capture entry — e.g. `/product-advisor capture "<one-line idea>"` (and a plain "add this to the product backlog" request) — that mints the next PB-NNNN, stamps `origin: manual · <date> · user`, writes `decision: undecided`, and runs the same de-dup so a colliding user idea becomes a re-observation not a dupe. Everything downstream already exists, so a user-captured entry is immediately eligible for the sweep's triage, promotion-to-brainstorm, and gate resurfacing — no new lifecycle. Sequencing: bare append first; capturing straight into a decision ("add it and promote it now") is a natural follow-on since the promote path exists.

## Notes

2026-08-04 gate decision — promoted with deliberately reduced scope: the capture path should be a lightweight assimilation step (one LLM call that de-dups/merges the captured idea against existing PBs and files it with the right fields), not a full brainstorm→spec→plan cycle.
