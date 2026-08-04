---
id: PB-0006
status: done
origin: plan · 2026-07-24 · plan "self-actuating-backlog"
summary: "Triage-only standalone mode (sweep without the deep pass)"
resolution: "folded into plan docs/superpowers/plans/2026-07-24-self-actuating-backlog.md (2026-07-24) — Task 3 Step 1c."
---

# PB-0006 — Triage-only standalone mode (sweep without the deep pass)

## Value

The standalone sweep — the "nothing rots" catch-all — is only reachable after the full Opus deep pass over the whole codebase and docs tree, the most expensive thing the advisor does. A user whose need is "I have a pile of undecided ideas, let me spend five minutes deciding them" can't do that without paying for a whole deep-dive they didn't ask for, so the frequent low-friction triage the feature wants to encourage is the costliest to invoke.

## Suggestion

Offer a lightweight triage-only entry (`/product-advisor triage`) that skips the deep pass and goes straight to the two-pass sweep + self-commit. The sweep logic, eligibility, batching, and self-commit are all defined independently of the digest, so it reuses them unchanged.
