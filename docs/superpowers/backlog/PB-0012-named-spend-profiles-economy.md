---
id: PB-0012
status: open
decision: kept-open · 2026-08-03
origin: plan · 2026-07-27 · plan "configurable-models-and-limits"
summary: "Named spend profiles (economy/default/thorough) selectable per run"
---

# PB-0012 — Named spend profiles (economy/default/thorough) selectable per run

## Value

The config surface exposes eleven independently-settable rows to a user whose actual intent is almost always one of two sentences: "I want this cheaper" or "this one matters, spend more." Nothing lets them express that. To go cheap they must reason about what `reviewer-a` vs `reviewer-b` vs `task-reviewer` each dispatch (the config file ships a whole explanatory table because the taxonomy is not self-evident), pick models for each, decide which stages to gate, and get it all through a hand-edited markdown table — an eleven-decision task, several with non-obvious interactions (a collapsed reviewer pair silently disables cross-model diversity; an empty `*.stages` cell falls back rather than disables, which the design itself calls "the single most costly misconfiguration available"). `scaffold` reduces typo risk but not decision count. The second half is temporal: the only per-run levers are the two intents, which are on/off. Someone who wants "run this one harder, it's the payments refactor" must edit their config, run, and remember to revert; someone wanting one throwaway cheap has the same problem in reverse. Config that must be edited and un-edited around a single run is friction that pushes people back to the defaults they installed the plugin to escape.

## Suggestion

A `profiles` section in the same three-layer file, each profile a named bundle of existing rows — shipped `economy`, `default`, `thorough` — plus a `profile` key naming the active default. Resolution is unchanged: a profile expands to rows, individual rows still override it, so the layer/precedence/provenance machinery needs only one extra source label (`profile:economy`). The payoff is per-run selection in plain language — "brainstorm this on economy", "run the plan pass thorough" — slotting beside the intent vocabulary already being built, giving a one-phrase lever matched to how people actually think about a task's importance. It also gives the project layer real usefulness: a repo can ship "this codebase is high-stakes, use `thorough`" as a reviewable one-line artifact instead of an eleven-row table nobody reads in a PR. Adjacent: with profiles named, `/spandapowers-config` can print the predicted dispatch count for each side by side, so the choice is made against numbers rather than adjectives.
