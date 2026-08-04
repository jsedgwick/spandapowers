---
id: PB-0037
status: open
decision: undecided
origin: plan · 2026-08-04 · plan "conversational-decision-prompts"
summary: "Let a user answer several walk items at once instead of only being able to bulk-defer"
---

# PB-0037 — Let a user answer several walk items at once instead of only being able to bulk-defer

## Value

With the cap removed, a gate walk can present eight or ten items one message at a time, and the only bulk verb the contract gives the user is "defer the rest" — which is a no-op that guarantees every one of those items comes back at the next gate. The spec is explicit that "Keep open = mute" and "Ask me later = defer" are different outcomes, so a user who has looked at the list and genuinely wants six of those items muted has no way to say so: their choices are six separate round-trips of chat, or a bulk defer that resolves nothing and re-fires the same six next run. The uncapped walk is a real improvement over the silent skip it replaces, but it converts a decision that used to cost one widget into N conversational turns, and the exit ramp intentionally doesn't clear the queue. Users who are decisive about a batch are the ones penalized most — the walk's per-item pacing is right for the item you need to think about and pure friction for the seven you don't.

## Suggestion

Consider extending the answer semantics with bulk forms beyond deferral — "keep the rest open", "dismiss items 3, 5 and 7", or a positional multi-answer where a user who read the walk opener can reply with several digits at once. The exit ramp already establishes that a reply can resolve more than the item in front of the user, so this is widening an accepted pattern rather than inventing one; the design questions are which verbs are safe to bulk-apply (fold-in almost certainly should not be, since it is the only outcome that edits the artifact mid-run and the contract already flags a hasty yes as the expensive mistake), and whether a bulk dismiss gets a confirmation echo listing what it touched. It pairs well with PB-0033: if the user can see and filter the pending set up front, being able to act on a subset of it in one reply is the other half of the same capability, and the two would be worth designing together.
