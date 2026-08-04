---
id: PB-0036
status: open
decision: undecided
origin: plan · 2026-08-04 · plan "conversational-decision-prompts"
summary: "Persist a per-item decision history so a resurfaced item can tell the user how they handled it before"
---

# PB-0036 — Persist a per-item decision history so a resurfaced item can tell the user how they handled it before

## Value

The contract's element 2 ("what changed since filing") promises the user context for a resurfaced item, but the spec then narrows it to age alone: "No resurface count — a re-observation inherits the matched entry's state without modifying its body, so no count is persisted to report." The consequence for the user is that the fifth time PB-0011 comes up at a gate, the message reads exactly like the first time — "filed 2026-07-15, here is the value case" — with no trace of the four prior encounters or what the user said at each. That is precisely the "decide from cold" problem the whole feature exists to solve, surviving in the one place the contract explicitly waves off. A user who deferred an item twice because it wasn't relevant yet, and once because they wanted to think, has no way to see that pattern; they either re-litigate from scratch or, more likely, defer reflexively because the item feels unresolved and they can't remember why. The backlog entry already carries status, decision, and origin:, so the entry is the natural home for a fact the user currently has to hold in their own head across weeks of runs. The absence is a data decision, not a user-preference one — nothing suggests the user doesn't want it.

## Suggestion

Consider adding a short append-only trail to each backlog entry — a handful of lines like "2026-07-28 spec-gate deferred" / "2026-08-04 plan-gate kept-open" — written by the same in-walk apply step that already updates decision:, and read back by element 2 so the message can say "you've seen this twice; you deferred at the spec gate on 07-28 and kept it open on 08-04, and nothing in the artifact has changed since." That gives the user the one thing the current explainer can't: their own prior judgment, which is usually the strongest evidence for what to do now. It sequences naturally after this cycle rather than inside it — the contract's presentation shape stays exactly as written and only element 2's content gets richer. It also unlocks two adjacent things cheaply: a user could ask "what have I been deferring?" and get a real answer, and PB-0005's rediscovery path for dismissed items would have a dismissal date and rationale to work from instead of a bare wontfix. Worth deciding first whether the trail is capped (last three encounters) so entries don't grow without bound in a file the user reads by hand.
