---
id: PB-0033
status: open
decision: kept-open · 2026-08-04
origin: spec · 2026-08-04 · spec "conversational-decision-prompts"
summary: "Let the user pick which pending decisions to walk instead of all-or-nothing"
---

# PB-0033 — Let the user pick which pending decisions to walk instead of all-or-nothing

## Value

Removing the 4-highest-confidence cap fixes silent skips, but it moves the cost onto the user's attention at the worst possible moment. A spec gate now walks *every* eligible item, one message each, with a full explainer, "what changed since filing," five numbered options with pros and cons, and a recommendation — before the user gets to the thing they actually came for, which is approving the spec. On a run where a resurfacing pool of a dozen items is eligible, this is a dozen chat rounds of unrelated product triage wedged into a spec review. The spec's only relief valve is the exit ramp, and it is binary: answer them all, or say "defer the rest" and drop everything remaining sight-unseen. A user who wants to decide the two items that matter today and postpone the other ten cannot do that; their choice is exhaustion or blanket deferral. The predictable failure is decision fatigue converting into reflexive deferral or reflexive dismissal, which quietly reproduces the "silent skips" defect the uncapped walk was meant to cure — the items get touched, but not considered. The walk opener already carries the count ("6 items eligible"); it just doesn't carry enough for the user to spend their attention deliberately.

## Suggestion

Make the walk opener a one-line-per-item manifest rather than a bare count — PB-NNNN, its summary line, and its scope-hint — followed by three ways in: walk all of them, name the ones you want to walk now (bare digits or PB ids), or defer the rest. Unpicked items take the ordinary defer no-op, so nothing new is needed in the lifecycle; the difference is that the user declined them *having seen them*, which is exactly the property the cap removal was chasing, and it is strictly more informed than today's blind "defer the rest." This is small enough to land inside § Walk mechanics as a fourth bullet and it composes with the existing exit ramp rather than replacing it. It also unlocks a natural follow-on later: once the opener is a manifest, ordering it by anything other than origin date (say, "items touching this spec first") becomes a presentational tweak instead of a new mechanic.
