---
id: PB-0017
status: open
decision: kept-open · 2026-07-27
origin: spec · 2026-07-27 · spec "backlog-browsing-and-doc-index"
summary: "Repos that keep design documents outside `docs/` get an index that is permanently empty of exactly the documents the feature exists for"
---

# PB-0017 — Repos that keep design documents outside `docs/` get an index that is permanently empty of exactly the documents the feature exists for

## Value

The indexable set is hard-coded to `.md` under `docs/`, the exclusion list is explicitly not configurable, and `/backlog index <path>` refuses anything outside that tree. In this repo that is fine, because `docs/ideas/`, `docs/plans/` and `docs/superpowers/` are where everything lives. But spandapowers is a plugin that runs in other people's repositories, and the handoff that motivated this design measured four *other* repos. Self-registration will always work anywhere, because `brainstorming` and `writing-plans` write to paths they choose. The class of document that self-registration explicitly does not cover — idea docs, handoffs, spikes, research notes, the very class § "Problem" builds its entire case on — is written by hand, wherever that project happens to put hand-written documents: `rfcs/`, `notes/`, `design/`, `adr/`, a top-level `ROADMAP.md`. For a user in one of those repos, `/backlog` shows a document section containing only the specs and plans the tool itself generated, the orphan block never surfaces the actual orphans, run-start surfacing never fires on the pre-written transfer prompt, and there is no message anywhere telling them why — the feature looks like it is working.

## Suggestion

Consider whether the indexable root deserves to be a single config row rather than a constant — one additional path or small list, resolved through the existing user > project > shipped layering, defaulting to `docs/` so this repo and every superpowers-native repo behave exactly as specified today. That keeps the three exclusions and every other rule untouched; only the tree being walked changes, and reconcile's set difference, the inbound-reference grep and the bare view all take the new root without alteration. If a config row feels like too much surface for a first release, the cheaper version is to relax only the manual form — let `/backlog index <path>` accept any `.md` in the repo, since that path is explicitly user-chosen and one document at a time, while leaving automatic reconcile discovery scoped to `docs/`. That alone gives the `rfcs/`-shaped user a way in, and it is a change to one refusal rule rather than to the walk. Either way, worth deciding deliberately rather than inheriting `docs/` from the repo the design was written in.
