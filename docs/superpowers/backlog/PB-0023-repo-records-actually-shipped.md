---
id: PB-0023
status: open
decision: promoted · 2026-08-03
observed: 2 · last 2026-08-04
origin: standalone · 2026-08-03 · manual
summary: "Nothing in the repo records what actually shipped, so a designed idea and a delivered one are indistinguishable"
---

# PB-0023 — Nothing in the repo records what actually shipped, so a designed idea and a delivered one are indistinguishable

## Value

This system produces a rich paper trail of *intent* and almost none of *delivery*, and the gap is measurable in this repo right now. Of the 13 plans under `docs/superpowers/plans/` that carry checkboxes, **12 show zero ticked** — including `2026-05-04-burndown-reviews.md` (0 of 54), `2026-07-24-product-advisor.md` (0 of 50), `2026-07-24-self-actuating-backlog.md` (0 of 48) and `2026-07-27-configurable-models-and-limits.md` (0 of 139) — every one of which is demonstrably live in the codebase today. The single exception is this branch's own plan, and its ticks were added by hand after an interruption. The cause is structural, not sloppiness: SDD tracks task completion in ephemeral TodoWrite only, `finishing-a-development-branch` writes no record of its outcome anywhere, and both skills state outright that there is no cross-run persistence. The same blindness runs through the backlog on a second axis: `status: done` is set when a *spec converges*, not when code ships. PB-0004, PB-0020 and PB-0021 are all marked `done` right now, and all three describe `surface`-mode behaviour that lives in Tasks 7 and 11 of the current plan — unbuilt, uncommitted, unreachable. So a user asking the two most ordinary questions a developer asks — "what's left in this plan?" and "did that idea ever actually get built?" — gets a confidently wrong answer from both artifacts, and the error always points the same way: toward believing more is finished than is. This compounds with everything else being built here. The doc index will list all 13 plans as `live` with zero inbound references, nagging in the orphan block forever, because nothing can tell it they are finished; `checked` would let a user silence them by asserting "still live," which is precisely the wrong claim about a shipped plan.

## Suggestion

Consider making delivery a first-class, recorded event rather than something inferred from the git log. The cheapest and highest-leverage piece is at the bottom: have SDD and `executing-plans` tick the plan's checkbox as each task's review loop closes, committed alongside that task's work. That single change makes the plan file an honest progress artifact for free — no new file, no new schema — and it is what gives PB-0002's resume story a ground truth to reconcile against instead of re-deriving state from commit messages. Second, give `finishing-a-development-branch` one durable output: when a cycle merges or opens a PR, mark the plan `done` in the doc index and stamp the spec, so the index distinguishes "designed" from "delivered" without a human remembering to do it — this is the one moment in the whole pipeline where the system unambiguously knows a piece of work is over, and today it is the only moment that writes nothing at all. Third, and worth deciding deliberately, consider whether the backlog needs a state between `done` and nothing — the transition table currently collapses "we wrote a spec for it" and "users can use it" into one word, and the three entries currently mis-signalling in this repo are the argument that they are different facts. Sequencing is natural: checkbox ticking first (smallest, immediately useful, unblocks resume), then the finishing-time index write, then the backlog lifecycle question once there is real data on how often a promoted idea stalls between spec and ship.

## Notes

Promoted for parts 1 and 2 of the suggestion ONLY — (1) SDD and executing-plans tick the plan's checkbox as each task's review loop closes, committed with that task; (2) finishing-a-development-branch marks the plan done in the doc index on merge or PR. Part 3 — a backlog lifecycle state between `done` and nothing — was deliberately excluded at the 2026-08-03 sweep and is NOT in scope for the launched brainstorm; it stays available as a later question. Promoted as `promoted` (later), not `promoted-now`: the in-flight backlog-browsing plan changes the very executor part 1 modifies, and part 1 must not land while Tasks 4-12 are being executed by it.
