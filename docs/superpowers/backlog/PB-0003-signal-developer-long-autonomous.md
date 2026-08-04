---
id: PB-0003
status: open
decision: kept-open · 2026-08-04
origin: standalone · 2026-07-24 · manual
summary: "Signal the developer when a long autonomous run finishes or needs a human decision"
---

# PB-0003 — Signal the developer when a long autonomous run finishes or needs a human decision

## Value

The workflow is explicitly designed so the developer can walk away during a long SDD run — no human-in-the-loop between tasks. But there are specific moments when the run genuinely needs them back: it completed and is waiting at the finishing-a-development-branch options prompt; or it hit a hard escalation (implementer BLOCKED with a wrong plan, a burndown hard-escalate the orchestrator can't resolve, a discard confirmation). Today the only way to know any of that happened is to keep watching the terminal — which defeats the "walk away for two hours" value. A developer who started an autonomous run and stepped away has no way to be pulled back at exactly the moment their attention is required, so they either babysit (losing the benefit) or over-delay (leaving finished work and blocked runs sitting idle). This is a recurring UX friction for the product's flagship long-running mode.

## Suggestion

Consider an attention-signal at the human-decision boundaries of the autonomous flow — fire a notification when a run reaches the finishing options gate, when it hard-escalates to the human, or when a subagent returns BLOCKED with a plan-is-wrong verdict. The trigger points already exist as named states in SDD, burndown-reviews, and finishing; this is about surfacing "your run needs you now" out-of-band rather than only inline in a terminal nobody is watching. Make it opt-in and quiet by default so it never intrudes on short interactive sessions. This pairs directly with PB-0002 (the same run-state boundaries that a checkpoint records are the moments worth signaling) and would meaningfully strengthen the "kick it off and go do something else" story the README leads with.
