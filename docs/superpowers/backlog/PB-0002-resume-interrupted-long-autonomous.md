---
id: PB-0002
status: open
decision: kept-open · 2026-08-03
origin: standalone · 2026-07-24 · manual
summary: "Resume an interrupted long autonomous run instead of restarting from task 1"
---

# PB-0002 — Resume an interrupted long autonomous run instead of restarting from task 1

## Value

The README's headline promise is that "Claude can work autonomously for a couple hours at a time" via subagent-driven-development. But SDD tracks task completion only in TodoWrite, which is in-session and ephemeral — and each completed task is committed to git as it lands. If a two-hour run dies partway (context exhaustion, a crashed harness, a dropped connection, the user closing the laptop), the developer comes back to a worktree with N tasks committed and no in-session memory of where the run was. Their only recourse is to re-drive SDD from the top and hope it re-derives which plan tasks are already done from the commit log, or to manually point it at "start from task 12." A user who kicked off a long autonomous plan and lost the session cannot currently resume cleanly at the next unstarted task. The longer and more autonomous the run — exactly the runs this product is proud of — the more painful the interruption, and long unattended runs are precisely the ones most likely to be interrupted.

## Suggestion

Consider a durable run-state checkpoint for SDD (and executing-plans): a small file recording the plan path, the ordered task list, and per-task status, updated as each task's review loop closes and committed alongside the task. On re-entry, SDD would detect the checkpoint, reconcile it against the git log, and offer "resume at task 12 of 23" rather than starting fresh. This turns the "couple hours autonomous" claim into "couple hours autonomous, and survivable if interrupted." It also composes naturally with using-git-worktrees (the worktree already persists the work) and with any future progress/notification surface, since the same state file is what a status view would read.
