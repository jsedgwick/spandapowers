---
id: PB-0013
status: open
decision: kept-open · 2026-08-03
origin: impl · 2026-07-27 · plan "configurable-models-and-limits"
summary: "Surface when a personal config silently caps what a repo's project layer asked for"
---

# PB-0013 — Surface when a personal config silently caps what a repo's project layer asked for

## Value

The three-layer precedence deliberately makes `user` beat `project` so a cloned repo can never raise a personal spend ceiling — a sound call. But resolution emits warnings for exactly two things (an unparseable row, a collapsed reviewer pair), and `/spandapowers-config`'s provenance column prints only the *winning* layer. Nothing tells a user that a project layer asked for something different and lost. The concrete case: a developer joins a team that checked in `.spandapowers/config.md` declaring "this codebase is high-stakes: `burndown.rounds` 7, all three stages", and who set `burndown.rounds: 2` in their user file one afternoon while prototyping. They clone, run, and get 2 rounds forever with no signal the repo's stated posture is being overridden. `config/spandapowers.md` names the tradeoff ("a team cannot enforce a floor") as accepted — but the accepted cost was *no enforcement*, not *no visibility*, and the whole product argument for the project layer is that a team's posture becomes an artifact that travels with the repo, which it cannot be if the person it travels to never sees it. **This is a risk this cycle created**: before the project layer existed there was nothing to shadow.

## Suggestion

Make a shadowed row visible without making it enforceable. Cheapest first step: a fourth column or annotation in `/spandapowers-config`'s merged table — `burndown.rounds  2  user  (project asks 7)` — since the command already reads all three layers and holds the shadowed values at print time. Costs nothing and gives "why is my review lighter than my teammate's?" a one-command answer. Natural follow-on: a once-per-run line when any row is shadowed *downward* by the user layer in a repo that has a project file at all, on the same footing as the collapsed-pair warning — informational, never blocking. Sequencing matters: the moment teams start checking these files in is the moment the confusion starts, so the inspection-command half is worth landing early. Opens an adjacent surface — "adopt this repo's posture for this run" as a one-phrase per-run lift, the honest way to opt into a floor you can see.
