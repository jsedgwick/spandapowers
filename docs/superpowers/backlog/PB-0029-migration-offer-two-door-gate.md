---
id: PB-0029
status: wontfix
decision: undecided
observed: 1 · last 2026-08-04
origin: spec · 2026-08-04 · spec "file-per-issue-backlog"
summary: "The migration offer is a two-door gate with no \"not now\" and no discoverable way back"
resolution: "mooted at the 2026-08-04 spec gate — James declared the format greenfield and had all five repos hand-migrated the same day, so the in-product migration offer this entry critiques was removed from the design entirely"
---

# PB-0029 — The migration offer is a two-door gate with no "not now" and no discoverable way back

## Value

The offer fires mid-run — a user is in the middle of a brainstorm or a plan, and gets asked "split your backlog into one file per entry?" The two answers on offer are "yes, do it now and commit it" and "no, never ask again." A user who wants to look at what the split would produce before agreeing has no door: accepting means a 27-file rewrite and a commit they have not inspected, and declining is permanent. The spec does say "a later explicit user request bypasses the stamp check," but nothing anywhere tells the user that such a request is possible or what to type. So the realistic outcome for a cautious user is a permanent decline made under time pressure, after which they carry the dual-format shim forever and are never told again that the other layout exists. The spec itself calls the shim "the whole ongoing tax of a declined migration" — a tax the user opted into in one distracted keystroke.

## Suggestion

Consider a third answer — "not now" — that proceeds against the monolith without stamping, so the offer returns on the next interactive run (the same treatment the spec already gives non-interactive runs, which explicitly leave the offer "still owed"). Alongside it, name the re-trigger in the decline path itself: the decline message, and ideally the stamp line, should state the exact invocation that runs the split later. Worth considering too whether the offer should say what it will do in numbers ("27 entries → 27 files, one commit, monolith deleted, history retained") so "yes" is an informed answer rather than a leap.
