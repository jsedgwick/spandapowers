---
id: PB-0034
status: open
decision: kept-open · 2026-08-04
origin: spec · 2026-08-04 · spec "conversational-decision-prompts"
summary: "Let the user correct a decision they just made before the walk's changes are committed"
---

# PB-0034 — Let the user correct a decision they just made before the walk's changes are committed

## Value

The spec makes every answer land immediately — the transition and any fold-in edit are applied before the next item is presented — and it explicitly tells the user that fold-in is "the expensive mistake." So it names the hazard and then gives the user no way out of it. In a chat walk where the whole point is that a bare digit is a complete answer, mis-answers are *more* likely than with a widget: numbering restarts every message, digits are easy to fat-finger, and the user is reading fast because there are many items. Under the widget a mis-click at least had a visible selected state; in prose, the user types "3", the agent applies it, and the next item scrolls past. There is no stated way to say "wait — go back to PB-0007, I meant 4." The user who realizes at item eight that item three got dismissed instead of promoted has to know to hand-edit product-backlog.md, and if the mis-answer was a fold-in they also have to find and revert an edit to the spec they are in the middle of reviewing. Yet the window for a cheap correction is wide open: the spec says the backlog commit still happens once, after the walk.

## Suggestion

Close the walk with a recap — one line per item decided, showing the choice that was applied — and offer to revise any of them before the backlog commit lands. Revision is just re-running that item's transition, plus reverting the fold-in edit in the fold-in case, so the surface area is one closing message plus a re-entry path into a single item. Sequence it after the walk rather than as a per-item confirmation: confirming each answer inline would double the message count and undo the very compression the exit ramp exists to protect. A recap also pays for itself independently of correction — after ten prose messages the user has no consolidated view of what they just agreed to, and the recap is the natural place to report the {k} folded in count that the parent already owes.
