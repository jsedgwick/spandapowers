---
id: PB-0001
status: done
origin: standalone · 2026-07-24 · manual
summary: "Close the product-backlog loop — promote and triage captured ideas, not just accumulate them"
resolution: "promoted → spec at docs/superpowers/specs/2026-07-24-self-actuating-backlog-design.md (2026-07-24)"
---

# PB-0001 — Close the product-backlog loop — promote and triage captured ideas, not just accumulate them

## Value

The product-advisor now *captures* ideas into `docs/superpowers/product-backlog.md`, resurfaces open ones, and suppresses dismissed ones — but the loop is write-only. A developer who has accumulated a dozen `open` PB-NNNN entries has no first-class way to *act* on one. To build PB-0007 they must open the markdown by hand, copy the prose, and manually start a brainstorm; to prune stale ideas they must hand-edit status lines and hope the advisor's de-dup respects them; to see "what's open right now" they must read the raw file. The advisor built the capture half of a product-management loop and the codebase already has the backlog parser, the PB-NNNN lifecycle (`open`/`done`/`wontfix`), and an `origin:` provenance stamp — everything needed for the act-on-it half. Users who adopt the advisor will steadily feel this: the backlog grows, resurfacing nags, and nothing ever gets promoted or retired except as a side effect of a spec-gate fold-in. That is the classic "inbox that only fills up" failure, and it undercuts the advisor's own value proposition.

## Suggestion

Consider a lightweight backlog-driven entry point: a way to say "let's build PB-0007" (or `/product-backlog promote PB-0007`) that reads the stored `value`/`suggestion` prose, seeds a brainstorm with it, and on convergence flips that entry `open → done` with a resolution pointing at the new spec — the mirror image of the existing fold-in transition. Pair it with a read/triage surface: list `open` ideas with their origin and age, and dismiss one to `wontfix` with a reason without running a full advisor pass. Sequencing: the triage/list view is the smaller, safer first step (pure read plus a status flip) and immediately relieves the "backlog only grows" pressure; the promote-into-brainstorm path is the higher-value follow-on that turns the backlog into a genuine planning queue. This also unlocks an adjacent surface — a backlog "age" or "resurface count" signal so an idea the advisor keeps re-observing can be flagged as "worth deciding on now."
