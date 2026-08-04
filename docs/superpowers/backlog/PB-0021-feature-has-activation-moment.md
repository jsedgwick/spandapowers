---
id: PB-0021
status: done
origin: plan · 2026-07-27 · plan "backlog-browsing-and-doc-index"
summary: "The feature has no activation moment in an existing repo, so pre-existing documents require a chore nothing invites"
resolution: "folded into plan docs/superpowers/plans/2026-07-27-backlog-browsing-and-doc-index.md (2026-07-27) — one activation line at run-start surfacing, plus register creates doc-index.md when absent rather than dropping the row."
---

# PB-0021 — The feature has no activation moment in an existing repo, so pre-existing documents require a chore nothing invites

## Value

Read the plan's sequencing as a user experiences it. `docs/superpowers/doc-index.md` is deliberately not created, and correctly so. Self-registration only ever adds documents written *after* install. Everything that existed before reaches the index by exactly one route: reconcile's opt-in backfill, which fires only when the user types `/backlog` — a command nothing in the flow ever mentions. Nothing in `brainstorming`, nothing in `writing-plans`, nothing at install or upgrade points at it. And the motivating example is a document that existed *beforehand*. So for every repo that already has documents — which is every repo the § "Problem" measurements were taken from (54, 32, 19 and 9 files) — the feature is inert on day one and stays inert until the user independently discovers `/backlog`, runs it, and works through 35 documents ten at a time across four sittings. A user who installs the plugin and keeps brainstorming gets specs quietly registering into a file describing only their newest work, while the accumulated back catalogue — the part with the answers in it — stays invisible. The plan makes this visible in a way the spec did not, because the plan is what shows that no task anywhere creates a path from a normal session to the backfill.

## Suggestion

Consider adding one activation moment, and only one. The natural site is the run-start surfacing block: when surfacing runs, finds nothing, and the index is absent or holds fewer rows than there are indexable documents, print a single line — "no document index yet; `/backlog` will build one" — once, and remember the decline exactly the way `## Declined` already remembers reconcile's offers. That reuses machinery the plan already builds, fires when the user is most likely to want prior art, and costs one line on one run rather than a nag. A second, smaller thing worth pinning while the plan is open: define what `register` does when `doc-index.md` does not exist. The spec says a missing index is "treated as empty" and that reconcile offers to create it, and the plan forbids scaffolding — which leaves the commonest sequence in a fresh install (write a spec before ever running `/backlog`) undefined. Having `register` create the file with its one real row is the reading that makes self-registration work from install; having it no-op silently means a user's first several specs never register and nothing says so.
