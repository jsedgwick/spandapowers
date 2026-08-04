---
id: PB-0010
status: done
origin: spec · 2026-07-27 · spec "configurable-models-and-limits"
summary: "Per-project config so review volume can differ between a prototype and a production repo"
resolution: "folded into spec docs/superpowers/specs/2026-07-26-configurable-models-and-limits-design.md (2026-07-27)"
---

# PB-0010 — Per-project config so review volume can differ between a prototype and a production repo

## Value

The resolution order offers exactly two layers, and the user-editable one is global to the machine. A developer whose week spans a throwaway spike, an internal tool, and a repo with real users almost certainly wants different volume in each. Under this design they cannot express that: they either pick one setting and accept it is wrong for half their work, or they hand-edit their home-directory file between projects — precisely the fragile ritual the design set out to eliminate for model names. The mismatch is that the knobs are properties of *how much this codebase deserves*, but the only override layer is a property of *who is sitting at the keyboard*. It also shows up in the failure mode: because the user file is read live and survives version bumps, a low-volume setting from one afternoon's prototyping silently follows the developer into serious work the next morning with nothing to flag it.

## Suggestion

A project-scoped layer between the shipped defaults and the user file — a `spandapowers.md` checked in at the repo (or under `.claude/`) — carrying the same partial, per-row semantics, so a repository can declare its own review posture and a team can share it. That last part is the larger prize: a checked-in file makes review policy a project artifact everyone contributing through this plugin inherits, rather than a per-developer secret. Sequencing matters — worth deciding before the two-layer story is documented in the README and in `config/spandapowers.md` as the shape users learn, since adding a layer later means re-teaching the resolution rule. Narrower first step: a documented way to state a per-run volume override conversationally, mirroring the intent overrides that already beat config in both directions for the stage gate.

## Notes

This is the three-layer option the user was offered and declined at the 2026-07-27 brainstorm's config-location question; the advisor surfaced it independently on product grounds (team-shared review posture) rather than the mechanism grounds on which it was declined.
