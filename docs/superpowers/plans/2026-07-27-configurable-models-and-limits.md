# Configurable Models and Volume Limits — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use spandapowers:subagent-driven-development (recommended) or spandapowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace every inline model directive in live skill text with a three-layer configuration surface, expose four volume knobs, and make the resolved policy and each run's realized cost visible.

**Architecture:** A new `config/spandapowers.md` ships seven model roles and four limit keys. Two optional layers override it per row — `~/.claude/spandapowers.md` (user) and `<repo>/.spandapowers/config.md` (project) — with precedence `user > project > shipped`. Each top-level skill resolves once per run into a `resolved_config` value it forwards to the skills it dispatches; no dispatch site resolves independently and none names a model. A new `/spandapowers-config` command prints the merged result before a run; every run closes with a spend report attributing dispatches, wall-clock and tokens by role and by pass.

**Tech Stack:** Markdown skill files, YAML frontmatter, bash for verification. No code, no dependencies, no test framework.

**Spec:** `docs/superpowers/specs/2026-07-26-configurable-models-and-limits-design.md`

---

## How to verify work in this repo

This repo contains **no executable code** — the deliverable is behavior-shaping prose. There is no pytest, no build. The TDD analogue used throughout this plan is:

1. Run a `grep` that matches the **text you are about to remove**. It must return hits. That is your failing test.
2. Make the edit.
3. Run the same `grep`. It must return nothing. That is your passing test.
4. Run the task's **positive** grep, asserting the new text is present.

Every task below gives both greps with expected output. Do not skip step 1 — a grep that was always empty proves nothing, and several tasks in this plan depend on catching occurrences a line-counting grep misses.

**Work on the work branch, not `main`.** All line numbers in this plan are pre-edit and shift as you work; each task tells you how to re-locate its target by text.

---

## Task 1: Settle the two environment questions — BLOCKING

Nothing else in this plan can be built until these are answered. Task 2 onward assumes a skill can read `<plugin-root>/config/spandapowers.md`. If it cannot, this design has no build path (spec § "Resolution order", question 1).

**Files:**
- Create: `docs/superpowers/plans/2026-07-27-environment-findings.md`

- [ ] **Step 1: Record the build under test**

```bash
claude --version
```

Write the exact version string down; every finding below is recorded against it. At time of planning this was `2.1.220 (Claude Code)`.

- [ ] **Step 2: Test question 1 — can a skill locate the plugin root?**

Two candidate mechanisms, in preference order. Test `$CLAUDE_PLUGIN_ROOT` first — it has prior art in this repo at `hooks/hooks.json` line 9 and `hooks/session-start` line 49.

In a live session with the plugin loaded, ask the agent to run:

```bash
echo "CLAUDE_PLUGIN_ROOT=${CLAUDE_PLUGIN_ROOT:-<unset>}"
ls -la "${CLAUDE_PLUGIN_ROOT}/skills" 2>&1 | head -3
```

Expected if mechanism A works: the variable expands to a path under `~/.claude/plugins/cache/spandapowers/spandapowers/<version>/` and the `ls` lists skill directories.

If it is unset, test mechanism B: invoke any skill and check whether the harness states the skill's base directory in the loaded content (it appears as a `Base directory for this skill:` line). If it does, the plugin root is that path's grandparent.

- [ ] **Step 3: Record the question 1 answer**

Write to `docs/superpowers/plans/2026-07-27-environment-findings.md`:

```markdown
# Environment findings

**Build:** Claude Code <exact version string from Step 1>
**Date:** <YYYY-MM-DD>

## Question 1 — how a skill locates the plugin root

**Answer:** <`$CLAUDE_PLUGIN_ROOT` | skill base directory grandparent | NEITHER>

**Evidence:**
<paste the exact command output>

**Consequence:** every skill that resolves config uses <the chosen mechanism>.
```

- [ ] **Step 4: HALT CHECK — if neither mechanism works, stop**

If both mechanisms failed, **do not continue this plan.** The spec forbids the two improvisations available (an inline fourth-layer default, or a hardcoded absolute path into the versioned snapshot), and the project layer cannot serve as the last layer because it is optional and absent in most repos. Report to your human partner that question 1 failed, and return to brainstorming. There is no third branch to build.

- [ ] **Step 5: Test question 2 — can a dispatched subagent reach the plugin root?**

Dispatch any subagent and have it run the mechanism chosen in Step 3:

```bash
echo "from subagent: ${CLAUDE_PLUGIN_ROOT:-<unset>}"
cat "${CLAUDE_PLUGIN_ROOT}/skills/using-superpowers/SKILL.md" 2>&1 | head -2
```

This matters because the research delegate is itself a dispatched subagent that runs `writing-plans`, SDD and two internal burndown passes — all config consumers.

- [ ] **Step 6: Record the question 2 answer and its branch**

Append to the findings file:

```markdown
## Question 2 — can a dispatched subagent reach the plugin root

**Answer:** <REACHABLE | NOT REACHABLE>

**Evidence:**
<paste the exact command output>

**Branch selected:**
- REACHABLE -> the research delegate resolves for itself. The interpolation carve-out narrows
  to pure prompt templates only. No dispatcher passes `resolved_config` to the delegate.
  Task 14 uses its branch-A wording; Task 9 does NOT add a conditional input to
  writing-plans / subagent-driven-development.
- NOT REACHABLE -> the delegate does not self-resolve. `delegate-prompt.md` gains the
  `resolved_config` hand-off, and `writing-plans/SKILL.md` and
  `subagent-driven-development/SKILL.md` each declare a `resolved_config` input consumed
  instead of self-resolving when invoked inside the delegate.
  Task 14 uses its branch-B wording; Task 9 adds the conditional input.
```

- [ ] **Step 7: Commit**

```bash
git add docs/superpowers/plans/2026-07-27-environment-findings.md
git commit -m "docs: record environment findings for config resolution

Answers questions 1 and 2 from the configurable-models spec against a
named Claude Code build. Question 2's answer selects the branch used by
Tasks 9 and 14."
```

---

## Task 2: Create the shipped config file

**Files:**
- Create: `config/spandapowers.md`

- [ ] **Step 1: Verify the file does not exist yet**

```bash
ls config/spandapowers.md
```

Expected: `No such file or directory`

- [ ] **Step 2: Write the file**

Create `config/spandapowers.md`:

````markdown
# Spandapowers configuration

Operational policy for the spandapowers plugin: which model each dispatch role uses, and how
much review work runs. Edit this file to change the shipped defaults, or — better — override
it from one of the two optional layers below, which are read live and survive plugin upgrades.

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

| key                 | value          |
|---------------------|----------------|
| burndown.rounds     | 7              |
| burndown.stages     | spec,plan,impl |
| advisor.stages      | spec,plan,impl |
| workflow_escalation | enabled        |

**`burndown.rounds`** — how many burn rounds the review loop runs before its inventory pass.
This is the highest-leverage cost knob in the plugin: one burndown is `rounds x 3 + 2`
subagent dispatches, and it runs at up to three stages per feature cycle.

**`burndown.stages` / `advisor.stages`** — which stages each pass runs at. **To disable a pass
entirely, write the literal `none`.** Do *not* leave the cell empty: an empty value is
unparseable and falls back to the next layer, which is the opposite of disabling.

**`workflow_escalation`** — whether hard leaves may escalate to a dynamic Workflow.
**This is not an absolute kill switch.** It governs only escalations reached from a run that
resolved config. A fan-out entered directly by the session still escalates.

### Recognized values

| key | recognized values |
|---|---|
| model rows | any slug; not validated — see below |
| `burndown.rounds` | an integer >= 1 |
| `burndown.stages`, `advisor.stages` | comma-separated subset of `spec,plan,impl`, or the literal `none` |
| `workflow_escalation` | exactly `enabled` or `disabled` |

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
| 3 | **shipped** | `<plugin-root>/config/spandapowers.md` | this file |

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

Run **`/spandapowers-config`** to print the merged table with a provenance column showing which
layer each value came from, replay any warnings, and see how many subagent dispatches your
current settings imply per feature cycle. It costs no subagent dispatches.

`/spandapowers-config scaffold` writes a starter file with every recognized key commented out
at its shipped value, so you edit a correct file rather than authoring one from memory.

On harnesses without slash commands, ask in plain language — "show me my config", "what
settings am I running" — for the same result.

Every run also closes with a **spend report** attributing dispatch count, wall-clock and tokens
by role and by pass, so you can see which knob is worth turning.
````

- [ ] **Step 3: Verify the file parses as expected**

```bash
grep -c '^| ' config/spandapowers.md
grep -n 'user > project > shipped' config/spandapowers.md
grep -n 'not an absolute kill switch' config/spandapowers.md
```

Expected: a non-zero table-row count; a hit for the precedence statement; a hit for the required `workflow_escalation` disclosure.

- [ ] **Step 4: Confirm `config/` is NOT excluded from the Codex sync**

```bash
grep -n '"/config/"' scripts/sync-to-codex-plugin.sh
```

Expected: **no output.** `config/` ships to Codex and every other harness build — this is deliberate (spec § Changes → Downstream Codex sync). Do not add an exclusion. Do not add anything for `.spandapowers/` either: that is a consumer-repo path and never appears in this repository.

- [ ] **Step 5: Commit**

```bash
git add config/spandapowers.md
git commit -m "feat(config): add shipped configuration file

Seven model roles and four volume knobs, plus the three-layer resolution
rule with user > project > shipped precedence. Ships to every harness."
```

---

## Task 3: Add the `/spandapowers-config` command

**Files:**
- Create: `commands/spandapowers-config.md`
- Read for shape: `commands/product-advisor.md`

- [ ] **Step 1: Verify the command does not exist**

```bash
ls commands/spandapowers-config.md
```

Expected: `No such file or directory`

- [ ] **Step 2: Write the command file**

Note the deliberate difference from `commands/product-advisor.md`: that file delegates to a skill. This one invokes no skill and dispatches no agent, so the body carries the behavior directly.

````markdown
---
description: "Print the merged spandapowers configuration with per-row provenance, replay any resolution warnings, and show how many subagent dispatches the current settings imply per feature cycle. Costs zero subagent dispatches."
---

Resolve and print the plugin's operational configuration. **Do not dispatch any subagent for
this — no Task tool call, no model invoked.** This command is pure resolution plus printing,
and that is what makes it usable as a habit rather than a considered action. Do not "improve"
it by dispatching an agent to explain the output.

## Default invocation

Resolve both config sections across all three layers, in precedence order **user > project >
shipped**, exactly as a run start would and using the same rules:

1. `~/.claude/spandapowers.md` — user, optional
2. `<repo>/.spandapowers/config.md` — project, optional
3. `<plugin-root>/config/spandapowers.md` — shipped defaults

Fallback is per row. If the shipped file is missing or unreadable, fail loudly naming the
expected path.

**Print the merged tables with a provenance column** — `user` / `project` / `shipped` — so the
answer to "why is this value 3?" sits on the same line as the value:

```
models
  role               model    from
  reviewer-a         opus     shipped
  reviewer-b         sonnet   shipped
  fixer              opus     shipped
  implementer        sonnet   user
  ...

limits
  key                  value            from
  burndown.rounds      3                user
  burndown.stages      spec,plan,impl   shipped
  advisor.stages       spec             project
  workflow_escalation  enabled          shipped
```

**Replay every warning the resolution produced**, each naming its originating file:

- an unparseable row (`~/.claude/spandapowers.md: burndown.stages = "spec,pln" is unparseable, falling back`);
- a collapsed `reviewer-a` / `reviewer-b` pair — the same warning a run emits;
- a `*.stages` cell that is empty and will therefore **fall back rather than disable**, which is
  the single most costly misconfiguration available.

**Print the derived consequence.** Compute and state the dispatch count the current settings
imply:

- per burndown: `burndown.rounds x 3 + 2`
- per cycle: that summed over the stages in `burndown.stages`, plus one advisor dispatch per
  stage in `advisor.stages`

At the shipped defaults that is `(7 x 3 + 2) x 3 + 3` = **72**. Print it as:

```
At these settings, a full spec/plan/impl cycle is up to 72 config-governed subagent dispatches.
(Excludes SDD's per-task implementer and task-reviewer dispatches, which scale with the plan's
task count and are not knowable before a plan exists.)
```

**The exclusion line is required** — without it the figure reads as a total, which it is not.

## `scaffold` argument

`/spandapowers-config scaffold` — and the plain request "set up my config file" — writes a
starter config file containing **every recognized key, commented out, at its shipped value**, so
the user edits a correct file rather than authoring one from memory. This removes most of the
typo class the warn-on-fallback rules exist to catch.

Default target is the user layer, `~/.claude/spandapowers.md`. Write the project layer,
`<repo>/.spandapowers/config.md`, on request.

**Never overwrite an existing file without explicit confirmation.** The user file holds their
spend ceiling; silently replacing it with defaults would raise their volume without their
knowing.

## Availability

`commands/` is excluded from the downstream Codex plugin, so this slash command is a Claude Code
surface. **The portable path is the plain-language affordance** — "show me my config", "what
settings am I running" — documented in `config/spandapowers.md` and the README, which ship
everywhere. An agent on any harness can perform the same resolve-and-print on request.
````

- [ ] **Step 3: Verify frontmatter and the required claims**

```bash
head -3 commands/spandapowers-config.md
grep -c 'zero subagent dispatches\|no Task tool call' commands/spandapowers-config.md
grep -n 'Never overwrite an existing file' commands/spandapowers-config.md
```

Expected: valid YAML frontmatter with a `description`; at least one hit for the zero-dispatch claim; a hit for the overwrite guard.

- [ ] **Step 4: Confirm no sync-script change is needed**

```bash
grep -n '"/commands/"' scripts/sync-to-codex-plugin.sh
```

Expected: a hit — `commands/` is **already** excluded. Make no edit to the sync script.

- [ ] **Step 5: Commit**

```bash
git add commands/spandapowers-config.md
git commit -m "feat(commands): add /spandapowers-config inspection command

Prints the merged three-layer config with per-row provenance, replays
resolution warnings, and derives the dispatches-per-cycle figure.
Dispatches nothing."
```

---

## Task 4: `burndown-reviews` — inputs, configuration, and authority scope

**Files:**
- Modify: `skills/burndown-reviews/SKILL.md`

- [ ] **Step 1: Confirm the current state**

```bash
grep -n 'fixer_model' skills/burndown-reviews/SKILL.md
grep -n 'Fable + Opus' skills/burndown-reviews/SKILL.md
grep -n '2026-06-10-fable-model-swap-design' skills/burndown-reviews/SKILL.md
```

Expected: hits for the `fixer_model` input bullet and pseudocode, the frontmatter description, and the authority paragraph. These are your failing tests.

- [ ] **Step 2: Rewrite the frontmatter description**

Replace `Drives Fable + Opus reviewers concurrently` with role wording naming no model:

```
description: "Multi-model subagent review loop run at superpowers checkpoints. Dispatched by brainstorming, writing-plans, and subagent-driven-development BEFORE their user-review gate. Drives two reviewer roles concurrently, applies findings round-by-round via a fixer subagent, escalates only when the orchestrator disagrees with a reviewer."
```

- [ ] **Step 3: Replace the `fixer_model` input bullet**

Delete the entire `- \`fixer_model\` — always \`fable\` …` bullet from § Inputs. In its place add three bullets:

```markdown
- `burndown_intent` — `skip` | `force` | `unset`, supplied by the invoking parent. `unset` is the
  conservative default for ambiguous user intent; it is **not** a skip.
- `resolved_config` — the run-level configuration value resolved once by the top-level skill and
  passed in. This skill **never resolves for itself**: if `resolved_config` is absent, fail loudly
  naming the parent that should have passed it, and dispatch nothing. A local re-resolution would
  reintroduce the second resolution point this rule exists to remove.
```

- [ ] **Step 4: Add the § Configuration section**

Immediately after § Inputs, add:

```markdown
## Configuration

This skill owns five config keys, all read from `resolved_config` at loop start:
`reviewer-a`, `reviewer-b`, `fixer`, `burndown.rounds`, and `burndown.stages`.

They are never read from a file here and never defaulted inline. See
`config/spandapowers.md` for the layers and precedence.
```

- [ ] **Step 5: Repoint and widen the authority paragraph**

Find the paragraph beginning `Model names in the 2026-05-04 spec predate the 2026-06-10 Fable swap`. Replace it entirely:

```markdown
Model names, the round cap, and stage gating in the 2026-05-04 spec predate the 2026-07-26
configuration surface (see `docs/superpowers/specs/2026-07-26-configurable-models-and-limits-design.md`);
this skill file is authoritative over that spec for **all three** — model selection (reviewer
roles, fixer role, any model-override behavior), **round count** (`burndown.rounds` replaces its
7-round pseudocode), and **stage gating** (which that spec does not contemplate) — including
where its pseudocode, its dispatch table, and its user-voice fixer-override feature say
otherwise.
```

The widening is load-bearing: scoped to model selection only, a reader sent to the old spec "for the why and the edge cases" would hit a conflicting round cap with no precedence rule.

- [ ] **Step 6: Verify**

```bash
grep -n 'fixer_model' skills/burndown-reviews/SKILL.md
grep -c 'Fable\|fable' skills/burndown-reviews/SKILL.md
grep -n 'resolved_config\|burndown_intent' skills/burndown-reviews/SKILL.md
```

Expected: the first two greps still show the loop-initialization and step-F occurrences (Task 6 removes those); the third shows the new inputs. The frontmatter and authority paragraph no longer name a model.

- [ ] **Step 7: Commit**

```bash
git add skills/burndown-reviews/SKILL.md
git commit -m "refactor(burndown): declare resolved_config and burndown_intent inputs

Removes the fixer_model parameter, adds the config inputs, and widens the
authority note to cover round count and stage gating as well as models."
```

---

## Task 5: `burndown-reviews` — generalize all eight round literals

The spec identifies **eight** literals derived from the default cap. A line-counting scan misses some — work the list.

**Files:**
- Modify: `skills/burndown-reviews/SKILL.md`

- [ ] **Step 1: Find every cap-derived literal**

```bash
grep -n 'round 7\|through 7\|round 8\|r8\|r18\|round 9\|Round-8' skills/burndown-reviews/SKILL.md
```

Expected: hits at the loop bound, two "round 8 still runs" sites, the inventory-pass heading, the `r8` stamps and the `r18` example, the "8 for the initial inventory" line, the voice-tunable "round 9, 10", and the trajectory-report caveat.

- [ ] **Step 2: Generalize each one**

| current text | replacement |
|---|---|
| `For each round 1 through 7:` | `For each round 1 through \`burndown.rounds\`:` |
| `round 8 still runs` (fatal abort) | `the inventory pass (round \`burndown.rounds + 1\`) still runs` |
| `round 8 still runs` (non-progress short-circuit) | `the inventory pass (round \`burndown.rounds + 1\`) still runs` |
| `After the loop (round 8 — inventory pass):` | ``After the loop (round `burndown.rounds + 1` — inventory pass):`` |
| `fable-r8-{n}` / `opus-r8-{n}` | ``a-r{rounds+1}-{n}` / `b-r{rounds+1}-{n}`` |
| `8 for the initial inventory` | ``\`burndown.rounds + 1\` for the initial inventory`` |
| `sequential numbering (round 9, 10, ...)` | ``sequential numbering (round `burndown.rounds + 2`, `+ 3`, ...)`` |
| `Round-8 inventory rows` / `round 8 doesn't judge or fix` | ``Inventory-pass rows`` / ``the inventory pass doesn't judge or fix`` |

- [ ] **Step 3: Restate the `r18` example as visibly derived — do NOT delete it**

Find `(e.g., \`r18\` after 10 extension rounds concluding at round 18)`. Replace with:

```
(e.g., at the default cap of 7: inventory is `r8`, and 10 extension rounds conclude at
`r18` — that is `burndown.rounds + 1 + 10`, derived, not a fixed number)
```

The worked example is what makes the adjacent "Do NOT hardcode `r8`" warning land. Keeping it while showing its arithmetic is the point.

- [ ] **Step 4: Extend the two "Do NOT hardcode" warnings**

Both existing warnings stay. Extend each to name the configured cap, e.g.:

```
Do NOT hardcode `r8` for post-extension inventory passes — and do NOT hardcode it at all:
the inventory round is `burndown.rounds + 1`, which is 8 only at the shipped default.
```

- [ ] **Step 5: Verify no cap-derived literal survives**

```bash
grep -nE '\bround (7|8|9)\b|\br8\b|\br18\b|through 7|Round-8' skills/burndown-reviews/SKILL.md
```

Expected: **only** hits inside the deliberately-retained worked example from Step 3 and the extended warnings from Step 4, each visibly showing its derivation. No bare literal loop bound, stamp, or heading.

- [ ] **Step 6: Commit**

```bash
git add skills/burndown-reviews/SKILL.md
git commit -m "refactor(burndown): generalize eight round literals to burndown.rounds

Loop bound, both round-8-still-runs sites, the inventory heading and
stamps, the r18 example, and the voice-tunable extension numbering.
The r18 worked example is retained but shown as derived."
```

---

## Task 6: `burndown-reviews` — reviewer roles, fixer role, I1 carve-out, merge variables

**Files:**
- Modify: `skills/burndown-reviews/SKILL.md`

- [ ] **Step 1: Confirm the model names are still there**

```bash
grep -n 'model="fable"\|model="opus"\|fixer_model_for_stage\|final_fable\|final_opus' skills/burndown-reviews/SKILL.md
```

Expected: hits at step A, the loop initialization, step F, and the inventory-pass merge. Your failing test.

- [ ] **Step 2: Rename the fixer variable and source it from config**

Loop initialization — replace:

```
fixer_model_for_stage = fable   # fixed for all stages; not tunable
```

with:

```
fixer_model_resolved = resolved_config.models.fixer   # from config; see § Configuration
```

Renaming off the `fixer_model_*` stem is deliberate: it keeps the `fixer_model` verification grep unambiguous.

Step F — replace `` `model=fixer_model_for_stage` (always `fable`) `` with `` `model=fixer_model_resolved` (from config) ``.

- [ ] **Step 3: Replace the step A reviewer dispatch**

Replace `one with \`model="fable"\`, one with \`model="opus"\`` with:

```
one with the resolved `reviewer-a` model, one with the resolved `reviewer-b` model (both taken
from `resolved_config`; the Task tool's `model` parameter overrides the agent's `model: inherit`
frontmatter)
```

- [ ] **Step 4: Restamp the finding IDs**

`fable-r{round}-{n}` / `opus-r{round}-{n}` → `a-r{round}-{n}` / `b-r{round}-{n}`, everywhere they appear.

- [ ] **Step 5: Rewrite the I1 carve-out in role terms**

Replace the parenthetical beginning `**Deliberate carve-out — do not "consistency-fix":**` with:

```
(**Deliberate carve-out — do not "consistency-fix":** the `reviewer-a` + `reviewer-b` pairing is
intentional cross-*model* review diversity between two distinct roles, the entire reason the pair
exists; do not collapse it to one role. The two roles **should** resolve to different models — a
collapsed pair is a supported-but-warned configuration, warned once at the run's config-resolution
point, never enforced or silently substituted here. The escalated review panels are a separate,
gated carve-out.)
```

The panel parenthetical is load-bearing and must survive.

- [ ] **Step 6: Remove the version-floor note**

Delete the line `The \`fable\` model slug requires Claude Code ≥ 2.1.170 …` from step A. It is a property of the *value* `fable`, not of this skill, and now lives in `config/spandapowers.md` (I3).

- [ ] **Step 7: Rename the merge variables**

`final_fable + final_opus` → `final_reviewer_a + final_reviewer_b`.

This removes the same-name/different-referent collision the Fable swap introduced against the 2026-05-04 spec's pseudocode, where `final_opus` denotes the *first* reviewer.

- [ ] **Step 8: Verify no model name survives**

```bash
grep -niE '\b(fable|opus|sonnet|haiku)\b' skills/burndown-reviews/SKILL.md
```

Expected: **no output.**

- [ ] **Step 9: Commit**

```bash
git add skills/burndown-reviews/SKILL.md
git commit -m "refactor(burndown): replace model names with config roles

Step A dispatches reviewer-a/reviewer-b, step F uses fixer_model_resolved,
finding IDs restamped a-/b-, merge variables renamed, I1 carve-out
restated in role terms, version floor relocated to the config file."
```

---

## Task 7: `burndown-reviews` — stage gate and trajectory spend columns

**Files:**
- Modify: `skills/burndown-reviews/SKILL.md`

- [ ] **Step 1: Add the stage gate before the loop**

At the top of § "Loop execution", before the initialization block:

```markdown
**Stage gate (before anything else).** Resolve `burndown.stages` from `resolved_config` and
combine it with `burndown_intent`:

| | stage listed in `burndown.stages` | stage not listed |
|---|---|---|
| `burndown_intent == unset` | run | **skip** |
| `burndown_intent == skip` | skip | skip |
| `burndown_intent == force` | run | **run** |

On a skip, return the one-line notice `burndown-reviews: skipped by config ({stage} not in
burndown.stages)` — or `skipped by user intent` for an intent skip — and dispatch nothing.
Explicit user intent overrides config in both directions.
```

- [ ] **Step 2: Extend the trajectory report columns**

In § "Trajectory report", change the column list from:

```
Round | Findings | H | M | L | nit | Applied | Override | Escalated (kept/skipped) | Deferred
```

to:

```
Round | Findings | H | M | L | nit | Applied | Override | Escalated (kept/skipped) | Deferred | Dispatches | Wall | Tokens
```

Add below it:

```markdown
The three spend columns come from each dispatch's usage block (`subagent_tokens`,
`duration_ms`); the Σ totals row carries them too. If a build stops returning that block, emit
the `Tokens` column with an explicit unavailable marker — never an estimate, and never silently
omitted.

**The inventory-pass caveat does not extend to the spend columns.** Its rows show Findings +
severity breakdown only for the judge/fix columns, but the inventory pass dispatches two
reviewers and its spend is real.

**Adjacent per-role table.** Below the trajectory table, emit one row per role this burndown
dispatched — `reviewer-a`, `reviewer-b`, `fixer` — with the same three measures. Role
attribution has no axis in a round-indexed table and cannot be expressed as more columns.

| Role | Dispatches | Wall | Tokens |
|---|---|---|---|

These two tables are the burndown's whole contribution to spend reporting. The run-level report
(§ "Run spend reporting" in the spec) covers the roles the *parent* dispatches and does not
repeat these three.
```

Do **not** add a second emission point — the existing "after every termination" trigger covers the new content.

- [ ] **Step 3: Verify**

```bash
grep -n 'Dispatches | Wall | Tokens' skills/burndown-reviews/SKILL.md
grep -n 'skipped by config' skills/burndown-reviews/SKILL.md
grep -c 'burndown.stages' skills/burndown-reviews/SKILL.md
```

Expected: hits for all three.

- [ ] **Step 4: Commit**

```bash
git add skills/burndown-reviews/SKILL.md
git commit -m "feat(burndown): add config stage gate and spend columns

Stage gate resolves burndown.stages against burndown_intent with explicit
intent winning both ways. Trajectory report gains Dispatches/Wall/Tokens
plus an adjacent per-role table."
```

---

## Task 8: Rename the two skip flags — exhaustively

**This task is where a careless implementer fails.** The flags appear 36 times on 28 lines: several lines carry one twice, so a line-based checklist misses eight occurrences.

**Files:**
- Modify: `skills/brainstorming/SKILL.md`, `skills/writing-plans/SKILL.md`, `skills/subagent-driven-development/SKILL.md`, `skills/product-advisor/SKILL.md`, `skills/delegating-research-spikes/background-delegate-profile.md`, `skills/delegating-research-spikes/delegate-prompt.md`
- Do NOT modify: `skills/delegating-research-spikes/test-scenarios.md`

- [ ] **Step 1: Get the authoritative occurrence list**

```bash
grep -rno 'burndown_skip\|advisor_skip' skills/ | wc -l
grep -rno 'burndown_skip\|advisor_skip' skills/
```

Expected: **36**. Work this output line by line and **check off occurrences, not lines.**

- [ ] **Step 2: Rename everywhere except the eval record**

`burndown_skip` → `burndown_intent`, `advisor_skip` → `advisor_intent`, at every occurrence under `skills/` **except** `skills/delegating-research-spikes/test-scenarios.md` line 272, which transcribes what a past run actually did and keeps the old name.

Renaming is not enough on its own — the surrounding prose must still read correctly. Two sites are load-bearing prose rules, not simple references:

- **`subagent-driven-development/SKILL.md` line 298** re-derives `diff_paths` "because that pass is skipped when `burndown_skip` is true". Restate: "…when `burndown_intent == skip`, or when the burndown was skipped by config".
- **`brainstorming/SKILL.md` line 59** is a context-file existence guard keyed on the burndown having been skipped. Same widening: the guard must fire on a config-gated skip too, not only an intent skip.

- [ ] **Step 3: Update the boolean checks to three-valued comparisons**

Every `if <flag> is true … skip this section` becomes `if <intent> == skip`. The re-check-here / last-write-wins discipline is otherwise unchanged.

- [ ] **Step 4: Widen the preconditions**

At `brainstorming` L24/L26, `writing-plans` L21/L23, `subagent-driven-development` L47/L48 — widen each boolean to its own three-valued intent:

```markdown
**Burndown intent detection (precondition).** Before starting any checklist step, determine the
user's intent for the burndown review this run: `skip` on a clear skip intent (e.g. "skip the
burndown for this one"); `force` **only** on an explicit affirmative instruction (e.g. "run the
burndown on this"); otherwise `unset`. Treat ambiguous intent ("maybe skip it") as `unset` —
the conservative default is not a skip. Pass the value as `burndown_intent`.
```

Mirror it for `advisor_intent`. **Preserve the "the two flags are independent" sentence** in each advisor precondition, restated in the new names — SDD's § "Product Advisory Pass" depends on it.

- [ ] **Step 5: Verify the rename is exhaustive**

```bash
grep -rno 'burndown_skip\|advisor_skip' skills/ | wc -l
grep -rno 'burndown_skip\|advisor_skip' skills/
```

Expected: **1**, and it is `skills/delegating-research-spikes/test-scenarios.md:272`. Any other number means occurrences were missed — a line-counting grep would have passed here with eight still unrenamed.

- [ ] **Step 6: Commit**

```bash
git add skills/
git commit -m "refactor: rename skip booleans to three-valued intents

burndown_skip -> burndown_intent, advisor_skip -> advisor_intent at all
35 live occurrences; the eval record keeps the old name. Preconditions
widened to skip|force|unset with unset as the conservative default; the
two load-bearing prose rules updated in place."
```

---

## Task 9: Add run-start resolution to the four top-level entries

**Files:**
- Modify: `skills/brainstorming/SKILL.md`, `skills/writing-plans/SKILL.md`, `skills/subagent-driven-development/SKILL.md`, `skills/requesting-code-review/SKILL.md`

- [ ] **Step 1: Confirm no resolution step exists yet**

```bash
grep -rn 'resolved_config' skills/brainstorming/SKILL.md skills/writing-plans/SKILL.md skills/subagent-driven-development/SKILL.md skills/requesting-code-review/SKILL.md
```

Expected: **no output.** These files are the only producers of the run-level value, and right now they produce nothing.

- [ ] **Step 2: Add the run-start resolution step to each**

In `brainstorming` and `writing-plans` this is a new precondition step. In SDD it merges with the `implementer`/`task-reviewer` resolution as a **fifth Pre-flight step** (SDD currently has four: promoted-now launch check, burndown intent detection, advisor intent detection, capture `diff_base`).

```markdown
**Run-start config resolution (precondition).** This skill is the top-level entry for its stage,
so it owns *resolution* — it owns no config keys itself. Before any dispatch:

1. Resolve both config sections across all three layers in precedence order **user > project >
   shipped** — `~/.claude/spandapowers.md`, then `<repo>/.spandapowers/config.md`, then
   `<plugin-root>/config/spandapowers.md`. Fallback is per row. If the **shipped** file is
   missing or unreadable, fail loudly naming the expected path and dispatch nothing.
2. Hold the result as `resolved_config` for the whole run. Nothing re-reads the files mid-run.
3. **Compare the resolved `reviewer-a` and `reviewer-b`. If they are equal, emit one warning:**
   `reviewer-a and reviewer-b both resolve to <model> — cross-model review diversity is
   disabled. Proceeding as configured.` This step is the **only** site that check lives at.
4. Forward `resolved_config` to every skill you dispatch that consumes a config key —
   `burndown-reviews`, `product-advisor`, `delegating-research-spikes`. Dispatches that consume
   no key (the implementer, per-task reviewers) get nothing.
```

For `requesting-code-review/SKILL.md`, the same step applies — a direct code-review request is a top-level entry — but it forwards nothing; it consumes `reviewer-a`/`reviewer-b` itself for the escalation panel.

- [ ] **Step 3: BRANCH — only if question 2 answered NOT REACHABLE**

Check `docs/superpowers/plans/2026-07-27-environment-findings.md`. If question 2 is **NOT REACHABLE**, add to `writing-plans/SKILL.md` and `subagent-driven-development/SKILL.md` only:

```markdown
**Session-hosted only.** Resolve at run start **only when session-hosted**. When invoked inside
the background research delegate, do not resolve: declare a `resolved_config` input and take the
value from `delegate-prompt.md`, failing loudly if it is absent.
```

If question 2 is **REACHABLE**, skip this step entirely — the delegate resolves for itself and no dispatcher passes values in.

- [ ] **Step 4: Verify**

```bash
grep -c 'resolved_config' skills/brainstorming/SKILL.md skills/writing-plans/SKILL.md skills/subagent-driven-development/SKILL.md skills/requesting-code-review/SKILL.md
grep -rn 'cross-model review diversity is' skills/ | wc -l
```

Expected: each file has hits; the I1 warning text appears in exactly the four resolver files.

- [ ] **Step 5: Commit**

```bash
git add skills/
git commit -m "feat: resolve config once per run at the four top-level entries

brainstorming, writing-plans, SDD and requesting-code-review each resolve
all three layers at run start, hold resolved_config, emit the I1
collapsed-pair warning, and forward to the skills they dispatch."
```

---

## Task 10: Pass `resolved_config` and the intents at every invocation site

**Files:**
- Modify: `skills/brainstorming/SKILL.md`, `skills/writing-plans/SKILL.md`, `skills/subagent-driven-development/SKILL.md`

- [ ] **Step 1: Get the authoritative invocation list**

```bash
grep -rn 'burndown-reviews\|product-advisor\|delegating-research-spikes' skills/
```

Every line that **invokes** one of the three (as opposed to naming it in prose) must pass `resolved_config`. Work it line by line — this grep is the authority, not any count.

- [ ] **Step 2: Update the three burndown invocations**

At `brainstorming` L53, `writing-plans` L153, `subagent-driven-development` L290 — drop `fixer_model=fable` and add the two new arguments:

```
Invoke the `burndown-reviews` skill with `stage=<stage>`, `artifact_path=<path>`,
`predecessor=<path>`, `burndown_intent=<the detected intent>`, and `resolved_config`.
```

`resolved_config` is the sole source for the `reviewer-a`, `reviewer-b`, `fixer`, `burndown.rounds` and `burndown.stages` values the skill reads at loop start. Omit it and the invoked skill fails loudly.

- [ ] **Step 3: Update the three advisor invocations**

At `brainstorming` L54, `writing-plans` L159, `subagent-driven-development` L296 — these are **separate dispatches** from the burndown ones and are easy to miss:

```
Invoke the `product-advisor` skill with `stage=<stage>`, `artifact_path=<path>`,
`backlog_path=docs/superpowers/product-backlog.md`, `origin_ref=<ref>`,
`advisor_intent=<the detected intent>`, and `resolved_config`.
```

- [ ] **Step 4: Update the research-spike delegation**

At `brainstorming` L43, the REQUIRED SUB-SKILL invocation of `delegating-research-spikes`, pass **both** `resolved_config` and `burndown_intent`. The former is the sole source of the `research-delegate` model on **either** branch of question 2 — the host picks the delegate's model regardless. The latter is what that skill forwards into its own step-3 host burndown. Omit either and the spike run fails loudly.

- [ ] **Step 5: Verify every invocation carries the value**

```bash
grep -rn 'burndown-reviews` skill with\|product-advisor` skill with' skills/ | grep -v resolved_config
```

Expected: **no output.** Any hit is an invocation that will fail loudly at runtime.

```bash
grep -rn 'fixer_model' skills/
```

Expected: only `fixer_model_resolved` inside `skills/burndown-reviews/SKILL.md`.

- [ ] **Step 6: Commit**

```bash
git add skills/
git commit -m "feat: forward resolved_config and intents to all seven invocation sites

Three burndown invocations, three advisor invocations, and the
research-spike delegation. fixer_model=fable dropped."
```

---

## Task 11: Widen the parents' downstream prose for the third skip case

Moving the gate into the invoked skill adds **skipped by config** alongside `No suggestions.` and an intent skip. Each parent's post-gate prose contemplates only the latter two.

**Files:**
- Modify: `skills/brainstorming/SKILL.md` (line 57), `skills/writing-plans/SKILL.md` (lines 163, 169), `skills/subagent-driven-development/SKILL.md` (line 311)

- [ ] **Step 1: Find the affected prose**

```bash
grep -rn 'nothing was written' skills/
grep -rn 'new, {m} resurfaced' skills/
```

- [ ] **Step 2: Widen each rule to three cases**

Replace `On a \`No suggestions.\` run or when \`advisor_intent\` was set, nothing was written — skip the commit` with:

```markdown
On any of **three** cases nothing was written, so skip the commit: a `No suggestions.` run; an
intent skip (`advisor_intent == skip`); or a **config-gated skip**, where the invoked skill
returned its "skipped by config" notice because the stage is not in `advisor.stages`.
```

- [ ] **Step 3: Handle the mandated result line**

The result line `product-advisor: {stage}, {n} new, {m} resurfaced, {k} folded in` has no `{n}`/`{m}` on a config-gated skip. Add:

```markdown
On a config-gated skip, report the invoked skill's "skipped by config" notice **verbatim, in
place of the counted result line** — invent no counts, drive no gate questions, attempt no
backlog commit.
```

- [ ] **Step 4: Verify**

```bash
grep -rn 'skipped by config' skills/ | wc -l
```

Expected: hits in the invoked skills (Tasks 7 and 15) **and** in each parent's downstream prose.

- [ ] **Step 5: Commit**

```bash
git add skills/
git commit -m "fix: widen parents' post-gate prose for config-gated skips

A config-gated skip leaves advisor_intent == unset, so the two-case rules
read as 'something was written' while no counts exist for the mandated
result line."
```

---

## Task 12: `subagent-driven-development` — model roles, I2, BLOCKED fallback, panels

**Files:**
- Modify: `skills/subagent-driven-development/SKILL.md`, `skills/subagent-driven-development/code-quality-reviewer-prompt.md`

- [ ] **Step 1: Confirm the current state**

```bash
grep -n 'Fable\|there isn.t one\|Opus' skills/subagent-driven-development/SKILL.md
```

- [ ] **Step 2: Rewrite § Model Selection**

Replace `All SDD subagents run **Fable** — the implementer, the spec-compliance reviewer, the code-quality reviewer, and the final reviewer. There is no cheaper/faster tier and no per-task model selection.` with:

```markdown
SDD subagents take their model from config roles, resolved once at run start (see the
run-start resolution Pre-flight step): the implementer dispatches on the `implementer` role;
the spec-compliance reviewer, the code-quality reviewer and the **routine** final
whole-implementation reviewer all dispatch on `task-reviewer`. There is **no per-task model
selection** — the role is fixed per dispatch kind, and only the role's configured model varies.
```

- [ ] **Step 3: Apply I2 — drop the "no bigger model" justification**

Locate by **text**, not line number (line 105 is the closing fence of the preceding graphviz block). Find `When a leaf is genuinely complex, the lever is not a bigger model (there isn't one) — it is escalating that leaf to a dynamic Workflow.` Drop the parenthetical only:

```
When a leaf is genuinely complex, the lever is not a bigger model — it is escalating that leaf
to a dynamic Workflow. See spandapowers:escalating-to-workflows.
```

The imperative survives verbatim; only its justification clause changes. This is tuned behavior-shaping content — make no other edit to it.

- [ ] **Step 4: Fix BLOCKED handling**

Case 1: `re-dispatch (still Fable)` → `re-dispatch (same model)`.

Case 2 currently reads `If the task requires more reasoning, escalate the **same leaf** to a dynamic Workflow — there is no more capable model than Fable, so the lever is multi-agent decomposition.` Replace:

```
2. If the task requires more reasoning, escalate the **same leaf** to a dynamic Workflow — the
   lever is not swapping in a bigger model, it is multi-agent decomposition. See
   spandapowers:escalating-to-workflows. **If `workflow_escalation` is `disabled`, this case has
   no Workflow branch: escalate to the human instead** (case 4's remedy). This is the one
   genuinely new fallback the escalation switch introduces — every other site already documents
   a non-Workflow path.
```

- [ ] **Step 5: Fix the final-review escalation panel**

Replace `**Fable + Opus** — review-diversity carve-out` with `the **`reviewer-a` + `reviewer-b`** roles — review-diversity carve-out`, and note they are resolved by this skill at panel dispatch.

Add the disambiguation the spec requires:

```markdown
The final whole-implementation review is **one dispatch with one role**: normally a single
`task-reviewer` dispatch; only when *escalated* does it become a `reviewer-a` + `reviewer-b`
pair, and then it is no longer a `task-reviewer` dispatch.
```

- [ ] **Step 6: Interpolate the panel roles in the code-quality path**

`code-quality-reviewer-prompt.md` line 11 dispatches via `requesting-code-review/code-reviewer.md` and line 26 inherits its escalation guidance — so **SDD is a second dispatcher of that template**. Add to the dispatch instruction:

```markdown
Before dispatching, resolve `reviewer-a` and `reviewer-b` from `resolved_config` and
**interpolate both into the prompt**, exactly as `requesting-code-review/SKILL.md` does.
Otherwise an escalated code-quality review reaches `code-reviewer.md`'s escalation block with
both role values unresolved.
```

- [ ] **Step 7: Verify**

```bash
grep -niE '\b(fable|opus|sonnet|haiku)\b' skills/subagent-driven-development/
```

Expected: **no output.**

- [ ] **Step 8: Commit**

```bash
git add skills/subagent-driven-development/
git commit -m "refactor(sdd): config roles, I2 rewrite, BLOCKED fallback, panel roles

Model Selection now names implementer/task-reviewer roles. I2 drops the
'there isn't one' justification while the imperative survives verbatim.
BLOCKED case 2 gains its escalate-to-human fallback for
workflow_escalation=disabled. The code-quality path interpolates panel roles."
```

---

## Task 13: `requesting-code-review` — the one prompt-template edit

**Files:**
- Modify: `skills/requesting-code-review/code-reviewer.md`, `skills/requesting-code-review/SKILL.md`

- [ ] **Step 1: Confirm the file has no Task-tool fence**

```bash
grep -n '```' skills/requesting-code-review/code-reviewer.md | head
head -3 skills/requesting-code-review/code-reviewer.md
```

Expected: fences only around a bash block and an example-output block — **no Task-tool block**. The file opens `# Code Review Agent / You are reviewing code changes…`, so its **whole text is the prompt delivered to a full-tool-access reviewer.** This is why it is the one prompt template this design edits.

- [ ] **Step 2: Replace the panel model names**

Line 114's `(**Fable + Opus** — a deliberate review-diversity carve-out, the only non-Fable model permitted here)` becomes:

```
(the **`reviewer-a` + `reviewer-b`** roles — a deliberate review-diversity carve-out; the two
roles are the only models permitted here, and both values are interpolated by whichever
orchestrator dispatched this template)
```

- [ ] **Step 3: Restate lines 112 and 114 as the orchestrator's decision**

Because this text reaches a reviewer with full tool access, it must not read as licence for that reviewer to spawn a Workflow itself. Reframe the escalation block:

```markdown
**Escalation is decided by the orchestrator that dispatched you, before your turn — not by you.**
If that orchestrator escalated this review, it dispatches the multi-model panel described below
and interpolates both role values. You do not spawn a Workflow, and you do not decide whether
this dispatch should have been one.
```

Add **no gate text and no flag value** here — `workflow_escalation` is never interpolated into a prompt template.

- [ ] **Step 4: Add the run-start step and interpolation to SKILL.md**

`requesting-code-review/SKILL.md` gained its run-start resolution in Task 9. Add at line 43's dispatch:

```markdown
Interpolate the resolved `reviewer-a` and `reviewer-b` values into the `code-reviewer.md`
prompt at dispatch — a prompt template cannot own config, so the dispatching orchestrator
resolves and substitutes.
```

- [ ] **Step 5: Verify**

```bash
grep -niE '\b(fable|opus|sonnet|haiku)\b' skills/requesting-code-review/
grep -n 'decided by the orchestrator' skills/requesting-code-review/code-reviewer.md
```

Expected: no model names; a hit for the reframed escalation ownership.

- [ ] **Step 6: Commit**

```bash
git add skills/requesting-code-review/
git commit -m "refactor(code-review): panel roles and orchestrator-owned escalation

code-reviewer.md has no Task-tool fence, so its whole text reaches a
full-tool-access reviewer. Restates the escalation block as the
dispatcher's decision so workflow_escalation cannot leak there."
```

---

## Task 14: `delegating-research-spikes`

**Files:**
- Modify: `skills/delegating-research-spikes/SKILL.md`, `delegate-prompt.md`, `background-delegate-profile.md`

- [ ] **Step 1: Add the inputs**

To § Inputs in `SKILL.md`:

```markdown
- `resolved_config` — passed by the invoking parent (`brainstorming` L43). This skill is always a
  sub-skill, never a top-level entry: it never self-resolves. Absent, fail loudly naming the
  parent and dispatch nothing.
- `burndown_intent` — passed by the same parent, forwarded verbatim into this skill's own step-3
  host burndown.
```

- [ ] **Step 2: Wire step 3's host burndown**

`SKILL.md` line 46 (listed again at line 109 as the REQUIRED SUB-SKILL) is a **live `burndown-reviews` invocation** and is easy to miss. Pass `resolved_config` **and** `burndown_intent`, both forwarded verbatim — the spike-spec burndown is part of the host's spec run and inherits its intent and stage gate. Omit either and every spike run aborts at step 3.

- [ ] **Step 3: Replace the delegate model directive**

`SKILL.md` line 54: `Dispatch the delegate on model **fable**` → `Dispatch the delegate on the resolved **`research-delegate`** model from `resolved_config``.

`delegate-prompt.md` line 27: `- **You run on model \`fable\`.**` → `- **Your model is set by the `research-delegate` config role.**`

- [ ] **Step 4: Fix the flag-rename fallout — these files mandate the old flag BY NAME**

`background-delegate-profile.md` lines 50, 57, 270 and `delegate-prompt.md` line 120 all say "never set `burndown_skip`". A pure rename orphans the rule. Restate each as:

```
**never set `burndown_intent = skip`** on either internal burndown
```

**The correct value is `unset`, not `force`.** The rule exists to stop the delegate *suppressing* a burndown — not to let it override the user's configured `burndown.stages`.

- [ ] **Step 5: BRANCH on question 2**

Check the findings file from Task 1.

**If NOT REACHABLE:** add to `delegate-prompt.md` a hand-off carrying the run's resolved models and limits for the delegate's internal `writing-plans`, SDD and burndown passes. Task 9 Step 3 already added the receiving input on both skills.

**If REACHABLE:** the delegate resolves for itself. Add to `delegate-prompt.md`:

```markdown
- **You resolve config yourself.** You are an orchestrator for your own leaves: resolve all three
  config layers at the start of your internal cycle and hold `resolved_config` for it.
```

- [ ] **Step 6: Verify**

```bash
grep -niE '\b(fable|opus|sonnet|haiku)\b' skills/delegating-research-spikes/SKILL.md skills/delegating-research-spikes/delegate-prompt.md skills/delegating-research-spikes/background-delegate-profile.md
grep -rn 'burndown_intent = skip' skills/delegating-research-spikes/ | wc -l
```

Expected: no model names in those three files (`test-scenarios.md` is exempt and untouched); four hits for the restated prohibition.

- [ ] **Step 7: Commit**

```bash
git add skills/delegating-research-spikes/
git commit -m "refactor(spikes): config inputs, delegate role, prohibition restated

Declares resolved_config and burndown_intent, wires step 3's host
burndown, and restates the four 'never set burndown_skip' mandates that
a pure rename would have orphaned."
```

---

## Task 15: `product-advisor` — inputs, gate, and the standalone carve-out

**Files:**
- Modify: `skills/product-advisor/SKILL.md`

- [ ] **Step 1: Confirm the input list is closed**

```bash
sed -n '/## Inputs/,/^## /p' skills/product-advisor/SKILL.md
```

Expected: a closed list with no gate input — the gate cannot be resolved without amending it.

- [ ] **Step 2: Add the two inputs and a Configuration note**

```markdown
- `advisor_intent` — `skip` | `force` | `unset`, supplied by the invoking parent. `unset` is the
  conservative default for ambiguous intent; it is not a skip.
- `resolved_config` — the run-level configuration value. At the three checkpoint-driven stages
  this is how the skill gets `advisor` and `advisor.stages`; absent, fail loudly naming the
  parent and dispatch nothing. At `stage=standalone` the skill is the top-level entry and
  resolves for itself instead, emitting I1's warning on a collapsed pair.
```

- [ ] **Step 3: Add the stage gate before Announce**

```markdown
**Stage gate (before step 1).** Resolve `advisor.stages` from `resolved_config` and combine with
`advisor_intent`, same table as the burndown gate: `skip` → return; `force` → run; `unset` → run
iff `stage` is listed. On a config-gated skip return the one-line notice
`product-advisor: skipped by config ({stage} not in advisor.stages)` **without reading the
backlog or dispatching**.

**Carve-out:** `stage=standalone` — the `/product-advisor` slash command and direct user
invocation — **bypasses both the intent check and `advisor.stages` entirely.** Invoking it *is*
the explicit request, and explicit intent wins.
```

- [ ] **Step 4: Update the dispatch mapping**

Lines 98–100 currently pick a model per stage. Both branches now resolve the **`advisor`** role for the model; the stage → **depth** mapping is unchanged and remains the single source of truth:

```markdown
   - `stage=spec` or `plan` → the `advisor` model, `depth="light"`
   - `stage=impl` or `stage=standalone` → the `advisor` model, `depth="deep"`
   - The stage → **depth** mapping is the single source of truth; parents never pass `depth`.
     The model comes from the `advisor` config role at every stage.
```

- [ ] **Step 5: Update line 29 and the frontmatter**

Line 29's `advisor_skip` does not apply (the user explicitly asked for it) → renamed to `advisor_intent` and restated as the standalone carve-out above.

Frontmatter description: drop `(Fable+light at spec/plan, Opus+deep at impl)` and the standalone `(Opus)`; describe depth only.

- [ ] **Step 6: Verify**

```bash
grep -niE '\b(fable|opus|sonnet|haiku)\b' skills/product-advisor/SKILL.md
grep -n 'advisor.stages' skills/product-advisor/SKILL.md
```

Expected: no model names; the gate present.

- [ ] **Step 7: Commit**

```bash
git add skills/product-advisor/SKILL.md
git commit -m "refactor(advisor): config inputs, stage gate, single advisor role

Adds advisor_intent and resolved_config to the closed input list, gates on
advisor.stages with the standalone carve-out, and collapses the
light/deep model split to one advisor role. Depth stays stage-driven."
```

---

## Task 16: `escalating-to-workflows` — the single canonical gate

This skill owns the flag. **No per-site gate text is added anywhere else** — half-gating would read as the ungated sites being deliberately exempt.

**Files:**
- Modify: `skills/escalating-to-workflows/SKILL.md`

- [ ] **Step 1: Add the inert-when-disabled rule**

Near the top of the skill:

```markdown
## The escalation switch

**This skill is inert when `workflow_escalation` is `disabled`.** When it is, no escalation
site takes the dynamic-Workflow branch; each falls through to the non-Workflow remedy already
documented beside it — provide more context and re-dispatch, break the task into smaller
pieces, or escalate to the human. **This line is authoritative for every escalation site**, and
no site carries its own gate text.

The value is read from the `resolved_config` held by the orchestrator consulting this skill.
**This skill is exempt from the generic fail-loudly rule:** with no config available at a
consult — for instance a fan-out entered directly by the session, which is neither a config
consumer nor a self-resolving top-level entry — the consult **defaults to `enabled`**, the
shipped value and today's behavior. It never aborts the run and never falls through, because a
site permanently unable to escalate whatever the user configured is exactly the half-gating
this design rules out.

**Consequence, stated plainly:** `disabled` governs only consults reached from a run that
resolved config. A fan-out entered directly by the session still escalates. This is documented
beside the key in `config/spandapowers.md` so a user does not read the knob as an absolute
kill switch.
```

- [ ] **Step 2: Verify no per-site gate text was added**

```bash
grep -rn 'escalating-to-workflows' skills/ | wc -l
grep -rn 'workflow_escalation' skills/
```

Expected: the first count is the live escalation-site set (its output is the authority — do not hand-count). The second shows `workflow_escalation` appearing **only** in `escalating-to-workflows/SKILL.md` and in SDD's BLOCKED case 2 fallback from Task 12. Any other hit is per-site gate text that should not exist.

- [ ] **Step 3: Commit**

```bash
git add skills/escalating-to-workflows/SKILL.md
git commit -m "feat(escalation): single canonical workflow_escalation gate

One inert-when-disabled rule authoritative for every escalation site.
Exempt from fail-loudly: an unconfigured consult defaults to enabled."
```

---

## Task 17: Agent descriptions

**Files:**
- Modify: `agents/burndown-reviewer.md`, `agents/burndown-fixer.md`, `agents/product-advisor.md`

- [ ] **Step 1: Confirm the model names**

```bash
grep -n 'Fable\|Opus' agents/*.md
```

- [ ] **Step 2: Rewrite the three descriptions in role terms**

`agents/burndown-reviewer.md`:
```
  Critical reviewer of a Superpowers-driven artifact (spec, plan, or impl). Dispatched concurrently as the `reviewer-a` and `reviewer-b` roles by the burndown-reviews skill; the orchestrator picks each model from resolved config at dispatch time via the `model` parameter. Reads the artifact and the predecessor context, returns a list of structured findings. Does not edit any file.
```

`agents/burndown-fixer.md`:
```
  Applies a reconciled finding list to a Superpowers-driven artifact. Dispatched by the burndown-reviews skill on the `fixer` config role.
```

`agents/product-advisor.md`:
```
  Product-lens advisor for a Superpowers-driven artifact (spec, plan, impl, or standalone). Dispatched by the product-advisor skill on the `advisor` config role — light depth at spec/plan, deep at impl and standalone. Reads the artifact and the open backlog, returns product/functional suggestions (missing capabilities, natural feature surfaces, product risks, UX friction) — never implementation tweaks. Does not edit code, the artifact, or the backlog.
```

- [ ] **Step 3: Verify frontmatter is otherwise untouched**

```bash
grep -n 'model: inherit' agents/*.md
grep -niE '\b(fable|opus|sonnet|haiku)\b' agents/
```

Expected: `model: inherit` still present in all four agent files (including `code-reviewer.md`, which needs no edit); no model names anywhere in `agents/`.

- [ ] **Step 4: Commit**

```bash
git add agents/
git commit -m "docs(agents): describe dispatch roles rather than model names

model: inherit unchanged in all four — the model always arrives via the
Task tool's model parameter."
```

---

## Task 18: Run-close spend reports

Each file that starts a **run** gains a run-close step. The step is **scoped to what the file actually holds** — do not emit a field with no source.

**Files:**
- Modify: `skills/brainstorming/SKILL.md`, `skills/writing-plans/SKILL.md`, `skills/subagent-driven-development/SKILL.md`, `skills/requesting-code-review/SKILL.md`, `skills/product-advisor/SKILL.md`, `skills/delegating-research-spikes/delegate-prompt.md`

- [ ] **Step 1: Add the full step to the three stage entries**

```markdown
**Run-close spend report.** At the end of the run, emit:

1. **By pass/stage** — dispatch count, wall-clock and tokens for each pass (burndown, advisor,
   SDD implementation, research spike) and stage. Take the figures from each dispatch's usage
   block (`subagent_tokens`, `duration_ms`).
2. **Per-role table for the roles this skill dispatched** — `implementer`, `task-reviewer`,
   `advisor`, `research-delegate`. The burndown's own three roles are **not** repeated here:
   they appear as a single burndown pass total pointing at the trajectory report's per-role
   table. The two tables partition the seven roles; no figure appears on both.
3. **Rounds actually run versus the configured cap** — e.g. "burndown converged at round 3 of 7
   (saved 12 dispatches)". Early convergence is the single largest saving available and is
   otherwise invisible.
4. **Which passes were skipped and why** — distinguishing **intent-skipped** ("skip the burndown"
   this run) from **config-skipped** (the stage is not in `*.stages`). Different user actions
   with different fixes: one recurs by default, the other was a one-off.

**Never estimate.** No currency figure is reported — the usage block returns one undifferentiated
token total with no model attached, so cost can only be derived, not measured. If a cost figure
is ever shown it must be **visibly labelled an estimate**. If a build stops returning the usage
block, say token figures are unavailable rather than silently omitting them.

**No cross-run persistence.** Each run reports its own spend and nothing more; a feature cycle is
three separate runs. The cycle-level figure is available from `/spandapowers-config`, which
predicts it before the cycle starts.
```

- [ ] **Step 2: Add the reduced step to `requesting-code-review/SKILL.md`**

```markdown
**Run-close spend report.** Emit dispatch count, wall-clock and tokens **by role and by pass
only**. This skill runs no burndown and no advisor, so it holds no `burndown_intent`, no
`advisor_intent` and no round cap: the rounds-versus-cap line and the skip accounting are
**omitted, not emitted empty**.
```

- [ ] **Step 3: Add the same reduced step to `product-advisor/SKILL.md`, standalone only**

```markdown
**Run-close spend report — `stage=standalone` only.** A standalone advisor run is real spend and
must report it: dispatch count, wall-clock and tokens by role and by pass. The three
checkpoint-driven stages report through their parent instead and add nothing here.
```

- [ ] **Step 4: BRANCH — the delegate, only if question 2 answered REACHABLE**

If **REACHABLE**, add the full step to `delegate-prompt.md` for the delegate's own internal cycle, which it self-resolves and whose internal burndowns it dispatches. If **NOT REACHABLE**, the delegate is not a resolver and emits no run-close report — skip this step.

- [ ] **Step 5: Add the nested-spend rule to `delegate-prompt.md` in both branches**

```markdown
**Return your spend breakdown to the host.** Your single dispatch can hide dozens of nested
ones — your internal `writing-plans`, SDD and two burndown passes. Return an itemized breakdown
alongside your existing return contract, keeping each row's own role and pass labels so a
`fixer` dispatch inside your internal burndown is attributed to `fixer`, marked delegate-nested.

**Double-counting is the hazard.** Whether the host's usage block for your dispatch already
includes your nested subagent tokens is not established. Determine it empirically, then state in
the report which rule applies: either the host's block is the total and your breakdown
**partitions** it, or the block covers only your own turns and your breakdown **adds** to it.
Never present a figure that sums an aggregate with its own components.
```

- [ ] **Step 6: Verify**

```bash
grep -rln 'Run-close spend report' skills/
grep -rn 'visibly labelled an estimate\|labelled an estimate' skills/ | wc -l
```

Expected: the six files above (five if question 2 was NOT REACHABLE); at least one hit for the no-fabrication rule.

- [ ] **Step 7: Commit**

```bash
git add skills/
git commit -m "feat: run-close spend reports at every dispatching top-level entry

Attribution by role and by pass, rounds-run vs cap, and intent- vs
config-skipped passes. Scoped per file so no field is emitted without a
source. Delegate returns an itemized breakdown with a double-counting rule."
```

---

## Task 19: Update the burndown manual verification

**Files:**
- Modify: `tests/burndown-reviews/MANUAL-VERIFICATION.md`

- [ ] **Step 1: Confirm the stale literals**

```bash
grep -n 'fixer_model\|round 7\|round 8' tests/burndown-reviews/MANUAL-VERIFICATION.md
```

Expected: hits at the test prompt (line 14) and the pass criteria (lines 19, 22).

- [ ] **Step 2: Fix the test prompt**

Drop `fixer_model=fable` from the invocation on line 14.

- [ ] **Step 3: Generalize the pass criteria off the default cap**

Line 19's `Loop returns "clean" before round 7, OR hits round 8 inventory with **fewer than half the round-1 finding count** in the residual` becomes:

```
Loop returns "clean" before round `burndown.rounds`, OR hits the round `burndown.rounds + 1`
inventory pass with **fewer than half the round-1 finding count** in the residual.
```

Line 22's `(round 8 residual ≥ half of round 1's finding count)` becomes `(inventory-pass residual ≥ half of round 1's finding count)`.

Without this, a tester running the new `burndown.rounds = 3` case reads criteria naming rounds that will never occur.

- [ ] **Step 4: Add the round-count override case, with teardown as a numbered step**

```markdown
## Case: user-layer round-count override

Unlike this file's disposable `/tmp` fixtures, this case writes a **real, persistent file in the
tester's home directory** that would silently alter every later burndown run on that machine.
Teardown is a required step, not a footnote.

1. Back up any existing user config:
   `[ -f ~/.claude/spandapowers.md ] && mv ~/.claude/spandapowers.md ~/.claude/spandapowers.md.bak`
2. Write a user file containing only:
   ```markdown
   ## limits

   | key             | value |
   |-----------------|-------|
   | burndown.rounds | 3     |
   ```
3. Run a burndown that will not converge early.
4. **Expected:** the loop runs at most 3 burn rounds, the inventory pass is round 4, and the
   trajectory report's round count matches. No round 7 or 8 appears anywhere.
5. **Teardown (required):** `rm ~/.claude/spandapowers.md`, then
   `[ -f ~/.claude/spandapowers.md.bak ] && mv ~/.claude/spandapowers.md.bak ~/.claude/spandapowers.md`

## Case: shipped-default path with no optional layer present

Step 1 of the previous case already leaves the machine in this state, so the two compose.

1. With `~/.claude/spandapowers.md` absent and no `<repo>/.spandapowers/config.md`, run a burndown.
2. **Expected:** every model and limit resolves from `<plugin-root>/config/spandapowers.md`; the
   loop runs 7 rounds. This is the case that confirms question 1's mechanism actually works — the
   override case above passes even if plugin-root resolution is entirely broken.

## Case: three-layer precedence

The project file lives in a disposable test repo, so it needs **no teardown** beyond discarding
that repo — do not apply the home-directory backup ceremony here.

1. In a scratch repo, create `.spandapowers/config.md` setting `burndown.rounds` to `7`.
2. Add a user file setting it to `2`. Run a burndown. **Expected: 2** — the user file wins.
3. Remove the user row. Run again. **Expected: 7** — the project file is honored.
4. Remove the project file. Run again. **Expected: the shipped default.**
5. Confirm per-row partiality: a user file changing only `burndown.rounds` still inherits the
   project file's model rows.
```

- [ ] **Step 5: Verify**

```bash
grep -n 'fixer_model' tests/burndown-reviews/MANUAL-VERIFICATION.md
grep -nE '\bround (7|8)\b' tests/burndown-reviews/MANUAL-VERIFICATION.md
```

Expected: no `fixer_model`; no bare cap-derived round literal outside the deliberately-stated expectations in the new cases.

- [ ] **Step 6: Commit**

```bash
git add tests/burndown-reviews/MANUAL-VERIFICATION.md
git commit -m "test(burndown): generalize pass criteria and add three config cases

Round-count override with required teardown, shipped-default path, and
three-layer precedence in both directions."
```

---

## Task 20: README discovery section

**Files:**
- Modify: `README.md`

- [ ] **Step 1: Locate the correct heading — there are two**

```bash
grep -n 'Updating' README.md
```

Expected: `### Updating` around line 48 (under `## Installation` / `### Claude Code`) and `## Updating` around line 124. **Use the top-level `## Updating` at line 124**, alongside the other post-install topics — not the line-48 subsection.

- [ ] **Step 2: Add the configuration section**

```markdown
## Configuring models and review volume

Spandapowers reads its operational policy — which model each dispatch role uses, and how much
review work runs — from up to three files:

| layer | path | notes |
|---|---|---|
| **user** | `~/.claude/spandapowers.md` | optional, personal, not checked in |
| **project** | `<repo>/.spandapowers/config.md` | optional, checked into your repo, **never created for you** |
| **shipped** | `<plugin-root>/config/spandapowers.md` | the defaults |

**Precedence is `user > project > shipped` — your personal file wins.** This deliberately inverts
the git-config convention, because your personal file is a spend ceiling: a repo you clone must
not be able to raise it.

Each layer is **partial and per-row** — a user file that changes one model inherits everything
else. The user and project files are read live; changing the shipped file requires a version bump
so the plugin snapshot picks it up.

See `config/spandapowers.md` for the full key list, recognized values, and defaults.

**`/spandapowers-config`** prints your merged configuration with a per-row provenance column,
replays any warnings, and shows how many subagent dispatches your current settings imply per
feature cycle. It costs nothing to run, and `/spandapowers-config scaffold` writes a starter file
with every key commented out at its default. On harnesses without slash commands, ask in plain
language for the same thing.

Every run closes with a **spend report** attributing dispatch count, wall-clock and tokens by
role and by pass — so you can see which knob is actually worth turning.
```

- [ ] **Step 3: Verify placement**

```bash
grep -n 'Configuring models and review volume' README.md
awk 'NR>120 && NR<135' README.md
```

Expected: the new section sits after the top-level `## Updating`, not inside the Installation subsection.

- [ ] **Step 4: Commit**

```bash
git add README.md
git commit -m "docs(readme): document the three config layers and inspection command

A RELEASE-NOTES entry is an announcement, not a discovery surface."
```

---

## Task 21: Release notes and version bump

**Files:**
- Modify: `RELEASE-NOTES.md`
- Run: `scripts/bump-version.sh`

- [ ] **Step 1: Add the entry**

Append a new entry to `RELEASE-NOTES.md`:

```markdown
- **Configurable models and review volume.** Model choice and review volume now come from a
  three-layer configuration surface — `~/.claude/spandapowers.md` (user),
  `<repo>/.spandapowers/config.md` (project), and the shipped
  `<plugin-root>/config/spandapowers.md` — resolved per row with **`user > project > shipped`**
  precedence, so a checked-in project file cannot raise a developer's spend ceiling. Seven model
  roles and four volume knobs (`burndown.rounds`, `burndown.stages`, `advisor.stages`,
  `workflow_escalation`) replace every inline model directive in skill text.
- **Defaults no longer use Fable.** The shipped tiering is `opus` for judgment roles and `sonnet`
  as the review-diversity second. Fable remains fully supported as a configured value (requires
  Claude Code >= 2.1.170).
- **New `/spandapowers-config`.** Prints the merged configuration with per-row provenance,
  replays resolution warnings, and derives how many dispatches your settings imply per feature
  cycle. Costs zero subagent dispatches; `scaffold` writes a starter file.
- **Run spend reports.** Every run now closes with an attribution of dispatch count, wall-clock
  and tokens by role and by pass, plus rounds-run-versus-cap and why each skipped pass was
  skipped.
- **BREAKING:** the `fixer_model` parameter no longer exists. The fixer model comes from the
  `fixer` config role. Any call site passing `fixer_model=` must drop it.
```

- [ ] **Step 2: Bump the version**

```bash
./scripts/bump-version.sh
```

This refreshes the plugin snapshot cache so `config/` and `commands/spandapowers-config.md` are picked up. Without it the new files exist in the repo but not in the executing snapshot.

- [ ] **Step 3: Verify the snapshot has the new files**

```bash
NEW_VERSION=$(node -p "require('./package.json').version")
ls ~/.claude/plugins/cache/spandapowers/spandapowers/${NEW_VERSION}/config/spandapowers.md
ls ~/.claude/plugins/cache/spandapowers/spandapowers/${NEW_VERSION}/commands/spandapowers-config.md
```

Expected: both files present.

- [ ] **Step 4: Commit**

```bash
git add RELEASE-NOTES.md package.json
git commit -m "release: configurable models and volume limits

Three-layer config surface, Fable-free defaults, /spandapowers-config,
and run spend reporting. BREAKING: fixer_model parameter removed."
```

---

## Task 22: Final verification sweep

Every criterion below comes from the spec's § Verification. **Coverage is derived by grep, not by any count written in the plan** — the greps' output is the authority.

**Files:** none modified unless a check fails.

- [ ] **Step 1: No Fable outside the by-design survivals**

```bash
grep -rni fable . --exclude-dir=.git
```

Expected: hits **only** in `config/spandapowers.md` (the I3 version-floor note), everything under `docs/` (historical specs and plans, including this plan), and `RELEASE-NOTES.md`. Any hit under `skills/`, `agents/`, `commands/` or `tests/` is a defect.

- [ ] **Step 2: No `fixer_model` parameter survives**

```bash
grep -rn 'fixer_model' skills/ tests/
```

Expected: only `fixer_model_resolved`, inside `skills/burndown-reviews/SKILL.md`.

- [ ] **Step 3: Flag rename is exhaustive — count occurrences, not lines**

```bash
grep -rno 'burndown_skip\|advisor_skip' skills/ | wc -l
```

Expected: **1** (`test-scenarios.md:272`). A line-counting `grep -rn` would pass here with eight occurrences unrenamed, so it is not the criterion.

- [ ] **Step 4: No dispatch site names a model slug**

```bash
grep -rniE '\b(fable|opus|sonnet|haiku)\b' skills/ agents/ commands/
```

Expected: hits only in the exempt files — `skills/delegating-research-spikes/test-scenarios.md` (eval record), `skills/writing-skills/anthropic-best-practices.md` (vendored guidance, quoted slugs). No `model=` argument, agent-dispatch instruction, or "you run on model X" statement anywhere.

- [ ] **Step 5: Every invocation forwards `resolved_config`**

```bash
grep -rn 'burndown-reviews\|product-advisor\|delegating-research-spikes' skills/
```

Work it line by line: every line that **invokes** one of the three passes `resolved_config`. Lines that merely name one in prose do not.

- [ ] **Step 6: No skill re-resolves independently**

```bash
grep -rn 'resolved_config' skills/
```

Expected: the only self-resolvers are the three stage entries, `requesting-code-review`, `product-advisor` at `stage=standalone`, `/spandapowers-config`, and — on question 2's *reachable* branch — the delegate. Every other consumer reads the passed value.

- [ ] **Step 7: One canonical escalation gate**

```bash
grep -rn 'workflow_escalation' skills/
```

Expected: `escalating-to-workflows/SKILL.md` and SDD's BLOCKED case-2 fallback only. No per-site gate text anywhere else.

- [ ] **Step 8: No cap-derived round literal survives**

```bash
grep -rnE '\bround (7|8|9)\b|\br8\b|\br18\b' skills/burndown-reviews/ tests/burndown-reviews/
```

Expected: only the deliberately-retained worked example and the extended "Do NOT hardcode" warnings, each visibly derived. The only literal cap in the repo is the shipped default in `config/spandapowers.md`.

- [ ] **Step 9: Run the manual verification**

Execute `tests/burndown-reviews/MANUAL-VERIFICATION.md` end to end, including all three new config cases and the required home-directory teardown.

- [ ] **Step 10: Record the environment answers in the spec's terms**

Confirm `docs/superpowers/plans/2026-07-27-environment-findings.md` names the build and answers both questions, and that the branch taken in Tasks 9, 14 and 18 matches question 2's recorded answer.

- [ ] **Step 11: Commit any fixes**

```bash
git add -A
git commit -m "fix: final verification sweep corrections"
```

If nothing failed, there is nothing to commit — say so rather than making an empty commit.

---

## Notes for the implementer

**Task 1 is a hard gate.** If question 1 fails, stop and return to brainstorming. Do not invent an inline default or hardcode a path into the versioned snapshot — the spec forbids both, and the project layer cannot substitute because it is optional and usually absent.

**Question 2's answer changes three tasks.** Tasks 9, 14 and 18 each have a branch. Read the findings file before starting them; do not guess.

**Two greps in this plan are deliberately occurrence-based, not line-based** (Tasks 8 and 22). Several lines carry a flag twice. A line-counting check passes with eight occurrences unrenamed.

**Do not add per-site escalation gate text.** One canonical gate lives in `escalating-to-workflows`. Half-gating reads as the ungated sites being deliberately exempt, which is worse than not gating at all.

**The I2 edit in Task 12 is tuned behavior-shaping content.** The imperative survives verbatim; only its justification clause changes. Do not improve the surrounding prose.
