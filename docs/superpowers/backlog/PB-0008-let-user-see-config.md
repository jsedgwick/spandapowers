---
id: PB-0008
status: done
origin: spec · 2026-07-27 · spec "configurable-models-and-limits"
summary: "Let a user see the config that will actually be used before a run spends dispatches"
resolution: "folded into spec docs/superpowers/specs/2026-07-26-configurable-models-and-limits-design.md (2026-07-27)"
---

# PB-0008 — Let a user see the config that will actually be used before a run spends dispatches

## Value

This design gives the user a persistent policy file but no way to ask what it resolves to. A developer who edits `~/.claude/spandapowers.md` — the load-bearing half, and the half most likely to contain a typo — learns whether it took effect only by starting a real feature cycle and watching for a warning line to scroll past mid-run. The spec's own mechanics make this sharp: fallback is per row, so a file can be half-honored; an unparseable `burndown.stages` silently re-enables all three stages behind a one-line warning; a collapsed `reviewer-a`/`reviewer-b` pair is warned once per run and then proceeds as configured. Every one of those signals is emitted *during* the thing the user was trying to change the cost of, and only into a transcript they may not be reading. There is also no answer to the plain question "which of these values came from my file and which from the shipped defaults?" — the merged result exists only inside a run's memoized `resolved_config` and is never shown to anyone.

## Suggestion

A read-only inspection surface — a `/spandapowers-config` slash command, or a documented "show me my config" affordance — that resolves both sections exactly as a run would and prints the merged table with provenance per row (`user` / `shipped`), plus every warning the resolution produced. It costs no dispatches and is the natural place to surface the derived consequence the user actually cares about ("at these settings a full cycle is up to N subagent dispatches"). The same command is the obvious home for a scaffold action — write a starter `~/.claude/spandapowers.md` containing every recognized key with its shipped value, so a user edits rather than authors, removing most of the typo class the warn-on-fallback rules exist to catch. It would also give the two environment questions in § "Resolution order" a cheap user-facing smoke test on any harness build.
