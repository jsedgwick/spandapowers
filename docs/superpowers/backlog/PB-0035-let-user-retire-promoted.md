---
id: PB-0035
status: open
decision: promoted · 2026-08-04
origin: spec · 2026-08-04 · spec "conversational-decision-prompts"
summary: "Let the user retire a promoted item from the launch offer instead of being re-asked every run"
---

# PB-0035 — Let the user retire a promoted item from the launch offer instead of being re-asked every run

## Value

The spec converts the promoted-now launch check to prose and deliberately keeps the "up to 3, oldest by origin date" bound, reasoning correctly that nothing is dropped because the offer repeats next run. But that reasoning is what creates the problem: the offer has no per-item off switch. Its option set is the items plus "continue with the original request," and the stated default on an unreadable reply is also continue — so the only way to get past the offer is to decline it, and declining it changes nothing, so the same three items are presented again at the start of the next run, and the run after that, indefinitely. A user who marked something promoted-now in a burst of enthusiasm three weeks ago now gets nagged about it at the top of every brainstorm, plan, and execution run, and their only escape is to either launch a brainstorm they no longer want or go hand-edit the backlog file. Worse, because the three are chosen oldest-first, those same stale items permanently occupy all three slots: a genuinely wanted item promoted last week is never offered at all while they sit there. This spec touches this surface directly and is the moment the gap becomes visible, because prose makes the repetition read as nagging in a way a widget did not.

## Suggestion

Give the launch offer an outcome that means "not this one" — a numbered per-item option that returns that item to kept-open (the existing mute state) without launching it, so the user's decision to stop being asked is recorded once and honored. That is a lifecycle transition, which this spec explicitly puts out of scope, so it belongs in its own small cycle rather than here. Consider pairing it with a starvation fix in the same pass: either rotate which promoted items fill the three slots across runs, or say plainly in the offer how many more are queued behind the three shown, so the user knows the list is longer than what they can see. Both are cheap once the offer is prose, and they are what make the "up to 3" message-length bound honest rather than a cap that hides work.
