# Spandapowers configuration

Operational policy for the spandapowers plugin: which model each dispatch role uses, how much
review work runs, and which optional passes are on. You can edit this file to change the shipped
defaults — but an edit here takes effect **only after a version bump refreshes the installed
plugin snapshot**, so until then `/spandapowers:config` and every run keep reporting the old
value. Prefer overriding from one of the two optional layers below: they are read live, take
effect on the next run, and survive plugin upgrades.

**Config controls how much work runs, never how the work is judged.** Judgment thresholds,
retry counts and merge rules are deliberately not configurable.

## models

| role              | model  |
|-------------------|--------|
| reviewer-a        | opus   |
| reviewer-b        | sonnet |
| fixer             | opus   |
| implementer       | opus   |
| task-reviewer     | opus   |
| research-delegate | opus   |
| advisor           | opus   |

**What each role dispatches**

| role | fires |
|---|---|
| `reviewer-a` | burndown reviewer #1, and escalated review-panel slot A |
| `reviewer-b` | burndown reviewer #2, and escalated review-panel slot B |
| `fixer` | the burndown fixer, once per round |
| `implementer` | the SDD implementer, once per task |
| `task-reviewer` | SDD spec-compliance, code-quality, and routine final reviewers |
| `research-delegate` | the background research-spike delegate |
| `advisor` | the product advisor, at both depths |

`reviewer-a` and `reviewer-b` **should** resolve to different models — cross-model review
diversity is the entire reason the pair exists. A collapsed pair is supported but warned: you
get a one-line warning at the start of each run, and the run proceeds as you configured it.

**Configuring `fable` requires Claude Code >= 2.1.170** (verified floor). On builds without
`fable` support the dispatch fails loudly at validation rather than silently downgrading.

## limits

| key                  | value          |
|----------------------|----------------|
| burndown.rounds      | 7              |
| burndown.stages      | spec,plan,impl |
| advisor.stages       | spec,plan,impl |
| workflow_escalation  | enabled        |
| backlog_surfacing    | enabled        |
| backlog_registration | enabled        |

**`burndown.rounds`** — how many burn rounds the review loop runs before its inventory pass.
This is the highest-leverage cost knob in the plugin: one burndown is `rounds x 3 + 2`
subagent dispatches, and it runs at up to three stages per feature cycle.

**`burndown.stages` / `advisor.stages`** — which stages each pass runs at. **To disable a pass
entirely, write the literal `none`.** Do *not* leave the cell empty: an empty value is
unparseable and falls back to the next layer, which is the opposite of disabling.

**`workflow_escalation`** — whether hard leaves may escalate to a dynamic Workflow.
**This is not an absolute kill switch.** It governs only escalations reached from a run that
resolved config. A fan-out entered directly by the session still escalates.

**`backlog_surfacing`** — whether `brainstorming` surfaces topic-matched documents and backlog
items at run start. `disabled` turns off that surfacing only; the `/backlog` command itself is
always available, because invoking it is the explicit request.

**`backlog_registration`** — whether documents self-register into `docs/superpowers/doc-index.md`
when `brainstorming` writes a spec or `writing-plans` writes a plan, and whether a supersession
prompt fires on a strong topic match.

- `enabled` — register, and ask once on a strong match. **In a non-interactive run (`claude -p`,
  cron) this degrades to `quiet` automatically**: there is nobody to answer a prompt.
- `quiet` — register, never prompt. Supersession is marked by hand in `/backlog`. Choose this if
  the prompt is unwelcome but you still want the index.
- `disabled` — do not register at all. `/backlog`'s reconcile pass becomes the only route into the
  index.

`quiet` exists so that being annoyed by the prompt does not cost you the index.

### Recognized values

| key | recognized values |
|---|---|
| model rows | any slug; not validated — see below |
| `burndown.rounds` | an integer >= 1 |
| `burndown.stages`, `advisor.stages` | comma-separated subset of `spec,plan,impl`, or the literal `none` |
| `workflow_escalation` | exactly `enabled` or `disabled` |
| `backlog_surfacing` | exactly `enabled` or `disabled` |
| `backlog_registration` | exactly `enabled`, `quiet`, or `disabled` |

Model slugs are **not** validated against a list. A typo surfaces as a loud Task-tool
`InputValidationError` before any agent spawns — there is no defensive fallback and none is
wanted.

## The three layers

Configuration resolves from three files. Each is **partial**: it need only carry the rows it
changes, and may omit either section entirely.

| # | layer | path | notes |
|---|---|---|---|
| 1 | **user** | `~/.claude/spandapowers.md` | optional, personal, not checked in, Claude Code only |
| 2 | **project** | `<repo>/.spandapowers/config.md` | optional, checked into your repo, works on every harness |
| 3 | **shipped** | `<plugin-root>/config/spandapowers.md` | this file; **edits take effect only after a version bump refreshes the installed plugin snapshot** — the two layers above are read live |

**Precedence is `user > project > shipped` — your personal file wins.**

This deliberately inverts the git-config convention, where the more local layer beats the more
personal one. The inversion is the point: your personal file is a **spend ceiling**, and a
checked-in project file must not be able to raise it. Otherwise cloning a repo could spend more
of your budget than you allowed.

The accepted cost is that **a team cannot enforce a floor**. The project layer is a shared
*default*, not an enforced standard — it makes a team's review posture a project artifact that
travels with the repo and is reviewable in a PR, which is its actual value.

**The project file is never created for you.** It lives in your repo, not in this plugin.
Nothing here creates it and no run treats its absence as a problem.

**Fallback is per row, not per file.** A malformed or missing row falls back to the next layer
for that row alone — user, then project, then shipped — and the rest of the file is still
honored. A single resolved table can draw rows from all three layers.

**Fallback is never silent.** A row that is present but unparseable emits a one-line warning
naming the key and the file it came from, then falls back. A *missing* row does not warn —
absence from a partial file is normal. **A bad value in this shipped file is fatal, not a
fallback**, since there is no layer beneath it.

## Seeing what you actually have

Run **`/spandapowers:config`** to print the merged table with a provenance column showing which
layer each value came from, replay any warnings, and see how many subagent dispatches your
current settings imply per feature cycle. It costs no subagent dispatches.

`/spandapowers:config scaffold` writes a starter file with every recognized key commented out
at its shipped value, so you edit a correct file rather than authoring one from memory.

On harnesses without slash commands, ask in plain language — "show me my config", "what
settings am I running" — for the same result.

Every run also closes with a **spend report** attributing dispatch count, wall-clock and tokens
by role and by pass (dispatch count, wall-clock and tokens — **no dollar estimate is computed**;
the usage block carries no model attribution, so a cost figure could only be guessed), so you can
see which knob is worth turning.
