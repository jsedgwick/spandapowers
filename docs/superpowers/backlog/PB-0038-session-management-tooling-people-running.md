---
id: PB-0038
status: open
decision: undecided
origin: standalone · 2026-08-04 · manual
summary: "Session-management tooling for people running several Claude threads in one or more repos"
---

# PB-0038 — Session-management tooling for people running several Claude threads in one or more repos

## Value

On 2026-08-04 four sessions were alive in this repo at once and every predictable failure landed in one evening: a finished branch discovered its merge conflicts hours late because another session had rewritten the same three skill files; three separate sessions minted colliding PB-NNNN IDs from the same counter (one had to self-repair mid-run); the user answered a numbered prompt in the wrong window; "what is my other session doing" and "what is your session id" had no tooling and were answered by hand-parsing raw JSONL transcripts; and a liveness check misread an active burndown as idle because subagent activity lives in separate transcript files. Claude Code offers /resume and nothing else across threads — no inventory, no session↔branch mapping, no blocked-on-you view, no cross-session conflict awareness.

## Suggestion

A standalone plugin (not spandapowers core — general-purpose, Claude Code only). Read-only MVP from what already exists on disk (~/.claude/projects transcripts + subagent files + git worktree list): a session inventory (topic, stage, branch/worktree, true last-activity across parent+subagents, waiting-on-you state), wayfinding (label a session, print its resume invocation), and attention routing ("which threads are blocked on me" — design together with [[PB-0003]], the attention-signal entry). Then the write-adjacent tier: merge-order advice from touched-path overlap, a live conflict sentinel that fires when another session commits to files your branch modifies, and shared-counter allocation warnings. Full write-up: ~/hub/docs/2026-08-04-session-management-plugin.md.
