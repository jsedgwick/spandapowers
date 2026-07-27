# Configurable Models and Volume Limits — Design

**Date:** 2026-07-26
**Status:** Design approved in brainstorming; spec pending user review

## Problem

Two problems, one shared cause.

**1. Fable is pinned everywhere and is no longer economical.** The 2026-06-10 Fable swap
(`docs/superpowers/specs/2026-06-10-fable-model-swap-design.md`) shifted every live subagent dispatch one
tier up (`opus → fable`, `sonnet → opus`); Fable is not included in Claude plans and is expensive. Every
dispatch site names a concrete model inline across **12 files** — 8 under `skills/`, 3 agent descriptions,
1 test file — so changing model policy means a repo-wide edit and a version bump.

**2. The volume knobs are hardcoded too.** A burndown run is 7 burn rounds (2 reviewers + 1 fixer each)
plus a round-8 inventory pass (2 reviewers) = **23 subagent dispatches** when it does not converge early,
and it runs at spec, plan, *and* impl — **~69 dispatches per feature cycle**, which dwarfs model choice.
The round cap, the stages each pass runs at, and whether leaves may escalate to dynamic Workflows are all
inline constants.

Both are the same defect: **operational policy is embedded in behavior-shaping skill text**, where it
cannot be changed without editing tuned content.

**And a third problem, downstream of fixing those two: the surface would still be invisible.** Making
policy configurable does not tell a user what their files actually resolve to, nor what a run cost them —
so the knobs get set blind and their effect is never observed. Two read-only affordances close that loop:
§ "Inspecting the resolved configuration" predicts the cost of the current settings *before* a run, and
§ "Run spend reporting" attributes the cost of each run *after* one.

## Goal

One configuration surface for operational policy; no concrete model name left in live skill text;
defaults that use no Fable; and the resolved policy and its realized cost both visible — predicted before
a run, attributed after one.

> **Bounding principle, load-bearing for this whole design: config controls how much work runs, never
> how the work is judged.**

Volume, model tier, and which stages run are configurable. Judgment thresholds, retry counts, merge rules,
and structural choices are not — those are tuned behavior-shaping content, and exposing them as settings
would let them be silently misconfigured. Anything not listed in § "The configuration surface" stays
inline by design, not by omission. The two visibility affordances sit outside the principle rather than
stretching it: they resolve, measure and print, and change no dispatch decision.

## Non-goals

- Reverting the 2026-06-10 swap as such. Defaults land on the pre-swap tiering because that is the correct
  Fable-free tiering, not because the swap is being undone. Fable remains fully supported as a configured
  value.
- Exposing every hardcoded constant. Rejected: the reviewer/fixer crash retry-once count, the
  high-escalation-rate threshold ("more than half of findings" at round 1), the 4-item decision-question
  cap at the advisor gate, the number of SDD reviewers per task, and the advisor's de-dup normalization.
- Any change to agent frontmatter. All four agents keep `model: inherit`; the model arrives via the Task
  tool's `model` parameter, which overrides frontmatter.
- Any change to historical specs. They record what was true when written.
- **A dispatch budget.** Nothing here caps a run's spend or degrades the burndown against a per-run or
  per-cycle dispatch allowance. It is the natural follow-on to § "Run spend reporting", and that
  measurement is its precondition — a budget tuned against estimated spend rather than observed spend is a
  budget tuned wrong. Deliberately deferred, not rejected; an implementer must not build it in this cycle.
- **Enforcing a project's configuration on a contributor.** See § "Resolution order" — **on Claude Code**
  the precedence order makes a floor unenforceable by construction, and that is the intended trade. On the
  other harnesses, which have no personal layer, the project file is the top layer and a floor *is* enforced
  there as a side effect; see § "Resolution order" → **Harness scope**.

## The configuration surface

### File format

A markdown file with two `##` sections and one table each. Markdown (not JSON/TOML) because every
consumer is an LLM reading it as text, and because it is the format this repo's configuration-shaped
content already uses. **All three layers use this identical format** — same sections, same keys, same
parsing — differing only in path, and in that the two optional layers may carry any subset of the rows.
The filenames are *not* uniform (`spandapowers.md` for the user and shipped layers,
`.spandapowers/config.md` for the project layer, whose directory already carries the name); each layer is
found at its own fixed path per § "Resolution order", so nothing globs for a filename.

**New file: `<plugin-root>/config/spandapowers.md`**

```markdown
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

## limits

| key                 | value          |
|---------------------|----------------|
| burndown.rounds     | 7              |
| burndown.stages     | spec,plan,impl |
| advisor.stages      | spec,plan,impl |
| workflow_escalation | enabled        |
```

### Resolution order

Three file layers. Each is **partial**: it need only contain the rows it changes, and may omit either
section entirely.

1. `~/.claude/spandapowers.md` — **user**, optional, personal, not checked in.
2. `<repo>/.spandapowers/config.md` — **project**, optional, checked into the consumer repo.
3. `<plugin-root>/config/spandapowers.md` — **shipped defaults**.

**Precedence is user > project > shipped: the personal file wins.** This deliberately inverts the
git-config convention, where the more local layer beats the more personal one. The inversion is the point
of the design rather than an oversight: the motivation for configurability at all is **cost control**, and
if a checked-in project file could raise volume above what a developer set on their own machine, then
cloning a repo would spend more of that developer's budget than they had allowed. Personal precedence
makes a spend ceiling that holds in every repo they touch — the only kind of ceiling worth setting.

**The accepted cost: a team cannot enforce a floor.** A contributor whose user file sets
`burndown.rounds = 2` runs a lighter review than the repo's checked-in posture asks for, silently, and the
repo cannot tell. The project layer is a shared **default**, not an enforced standard. No enforcement
machinery is added: a mechanism letting a repo override a user's spend ceiling would re-create exactly the
problem the precedence order exists to prevent, and detect-and-nag is the same enforcement with worse
ergonomics. It would also push config past the bounding principle — into judging whether the work was
reviewed *enough*, which is the user's call.

**What the project layer is for.** It makes a team's review posture a **project artifact** rather than a
per-developer secret. "This repo gets 7 rounds at spec and plan, 3 at impl, advisor at spec only" becomes
reviewable in a PR, travels with the repo, and is what a new contributor inherits by default without being
told. That, not enforcement, is its value.

**There is no inline fourth layer.** No dispatch site carries an inline default model, round cap, or stage
list — that is what the Goal requires and what § Verification checks. Configuration comes from those three
files or from nowhere. If the **shipped** file is missing or unreadable, the resolving skill **fails
loudly, naming the expected path**, and does not dispatch: it is the last layer, so a row with no value
there has nothing beneath it. Missing *user* and *project* files are both normal and silent.

**A "run" is one top-level skill invocation chain — each stage is its own run.** Entering
`brainstorming`, `writing-plans` or `subagent-driven-development` starts a run, whether the user invoked
it directly or an upstream skill handed off as a downstream pipeline transition (already how
`brainstorming` § "Top-level detection" treats the three). A feature cycle is therefore **three runs —
spec, plan, impl — resolving three times**, typically in three sessions; nothing carries across a run
boundary, since a memoized value could not survive a session boundary anyway. A user editing
`~/.claude/spandapowers.md` — or a teammate landing a change to `<repo>/.spandapowers/config.md` —
between spec and impl sees the change from the next stage on, never mid-stage.

**Resolved exactly once per run.** The top-level skill resolves both sections before any dispatch,
**memoizes the result for that run, and passes it to every skill or subagent it dispatches that consumes
a config key** — `burndown-reviews`, `product-advisor`, `delegating-research-spikes`, and, on question 2's
*not reachable* branch, the research delegate — as a single **`resolved_config`** value carrying both
tables' resolved rows; dispatches that consume no key (implementer, per-task reviewers) get nothing. That
is the one hand-off, stated here and only referenced elsewhere. Nothing re-reads the files mid-run and no
dispatch site resolves independently. **An invoked skill that needs config and receives no
`resolved_config` fails loudly, naming the parent that should have passed it, and dispatches nothing** —
the missing-plugin-file rule again; it must not quietly resolve for itself, which reintroduces the second
resolution point this rule exists to remove. **One carve-out: `escalating-to-workflows` is consulted, not
dispatched** — absent config there, the consult defaults to `enabled` (the shipped value, and today's
behavior), neither aborting nor falling through (§ "`workflow_escalation`"). Top-level entry points
(`/product-advisor` standalone, `requesting-code-review` invoked directly, and `/spandapowers-config` —
which resolves exactly as a run start would, but is not a run: it dispatches nothing and closes no report)
resolve for themselves at run start, exactly as the three stage entries do; the research delegate is a
**fourth such case, conditional on question 2 below**. Everything else in § "Who resolves what, and when" reads the run-level value at the point
noted there — the single point I1's once-per-run warning hangs on.

**Two environment questions must be settled empirically during implementation, with one recorded answer
each** — verified against a named Claude Code build, build and result recorded, per the 2026-06-10 spec's
precedent for environment claims. § Verification carries a criterion for each. (§ "Run spend reporting"
records a *third* environment claim, on an unrelated subject and under the same discipline — but that one
is **already settled**, answered empirically while this spec was written, not left open for
implementation. See § "Token observability — settled, not open".)

1. **How a skill locates the plugin root.** `$CLAUDE_PLUGIN_ROOT`, which this repo already uses for
   exactly this purpose (`hooks/hooks.json` line 9, `hooks/session-start` line 49); or the skill's own
   base directory (`.../skills/<skill-name>`), whose grandparent is the plugin root — that has **no prior
   art here**, so the premise that a skill is handed its base directory must be tested, not assumed.
   Prefer `$CLAUDE_PLUGIN_ROOT` if both work. **If neither works, halt implementation and return to
   brainstorming** — the shipped-defaults layer would have no source, and this design forbids the two
   improvisations an implementer would otherwise reach for (an inline fourth-layer default, or a
   hardcoded absolute path into the versioned snapshot). The project layer does **not** rescue this: it is
   optional and absent in most repos, so it cannot serve as the guaranteed last layer. There is no third
   branch to build.
2. **Whether a dispatched subagent can reach the plugin root at all.** Load-bearing: the research delegate
   is *itself* a dispatched subagent, and it invokes `writing-plans`, `subagent-driven-development` and
   two internal burndown passes (`delegate-prompt.md` lines 101–104, 116–120) — all named config owners —
   so if subagents cannot read the plugin root, the delegate's whole internal cycle has no config source.
   Both branches are specified in advance:
   - **Reachable:** the delegate resolves for itself, and the interpolation carve-out in § "Who resolves
     what, and when" narrows to **pure prompt templates only**; no other dispatcher passes values in.
   - **Not reachable:** the delegate does *not* resolve for itself — every dispatcher passes
     `resolved_config` in, and `delegate-prompt.md` gains the hand-off recorded in § Changes.

**The two optional layers are the load-bearing ones.** Skills execute from a **versioned snapshot** under
`~/.claude/plugins/cache/spandapowers/spandapowers/<version>/`, so changing the shipped file means editing
this repo and re-snapshotting via `scripts/bump-version.sh`. The user and project files both live outside
the snapshot, are read live, and survive version bumps.

**Harness scope.** `~/.claude/spandapowers.md` is Claude-Code-specific, and a portable user-override
location across four harnesses is its own design — **out of scope for this cycle**. But
`<repo>/.spandapowers/config.md` is **not** harness-specific: it is a plain file in the consumer's own
repo, read by whatever agent is running there, so it works identically on Codex, Cursor
(`.cursor-plugin/`), OpenCode (`.opencode/`) and Gemini (`gemini-extension.json`). Those harnesses
therefore get a **real override layer**, not just the shipped defaults, and configuring anything there no
longer means editing the shipped file. What they still lack is only the *personal* layer, and the consequence is precise: on a
non-Claude-Code harness the project file is the top layer, so a repo's checked-in posture is authoritative
there and the spend-ceiling guarantee above does not hold. That is a materially smaller limitation than
the one this replaces, and the part of it still worth closing later. The shipped file continues to reach
every harness build (§ Changes records the sync-script disposition), so defaults are honored everywhere.

### Fallback granularity

Fallback is **per row**, not per file, and the rule is identical at both optional layers (user and
project); a bad row in the shipped layer has nothing beneath it and is fatal — see § Validation. A malformed or
missing row falls back to the next layer *for that row alone* — user → project → shipped — and the rest of
the file is still honored. A row whose value is unparseable is treated as absent. A user file may
therefore change one model and inherit everything else from the project file, which in turn changes one
limit and inherits the rest from shipped; a single resolved table can draw rows from all three.

### Validation

Values are not validated against an enum. An unknown model slug surfaces as a loud Task-tool
`InputValidationError` **before any agent spawns** — the fail-loudly behavior the 2026-06-10 spec verified
for `fable` on Claude Code 2.1.153. No defensive machinery; documented in `config/spandapowers.md` itself.

| key | recognized values |
|---|---|
| model rows | any slug; unvalidated (above) |
| `burndown.rounds` | an integer ≥ 1 |
| `burndown.stages`, `advisor.stages` | comma-separated subset of `spec,plan,impl`, or the literal `none` (§ "`burndown.stages` and `advisor.stages`") |
| `workflow_escalation` | exactly `enabled` or `disabled` — nothing else |

Anything outside those sets is unparseable and falls back per § "Fallback granularity".

**Fallback is never silent, and no key is an exception.** A row that is *present but unparseable* emits a
one-line warning naming the key and its file, then falls back. Not a courtesy: a typo'd `burndown.stages`
(`spec,pln`) falls back to the next layer — whatever the project file says, or the shipped
`spec,plan,impl` — and silently re-enables stages the user meant to drop, as destructive as a bad
`burndown.rounds` and the same silent destruction an empty cell produces. Every limits key warns on
fallback. A *missing* row does not warn; absence from a partial file is normal. **A bad value in the
*shipped* file is fatal, not a fallback**, since there is no layer beneath it: the resolving skill fails
loudly naming the path and dispatches nothing, as for a missing plugin file. Fallback-with-a-warning
applies to **user**- and **project**-file rows alike, and **the warning names the originating file** —
which is how a user tells a typo of their own from one they inherited by cloning the repo.

### Who resolves what, and when

Resolution happens once per run (above). This table names, per key, the file that needs it and where it
reads the run-level value — so no key is ownerless and no site re-resolves.

| config key | owned by | reads it |
|---|---|---|
| **none — owns *resolution*, not keys** | `skills/brainstorming/SKILL.md` (spec run), `skills/writing-plans/SKILL.md` (plan run), `skills/subagent-driven-development/SKILL.md` (impl run): the top-level entry for its stage (**session-hosted only on question 2's *not reachable* branch**) | **resolves** both sections at run start, before any dispatch, and forwards `resolved_config` to each consumer it dispatches — `burndown-reviews`, `product-advisor` and `delegating-research-spikes`, which have no other source. On question 2's *not reachable* branch, `writing-plans` and SDD invoked **inside** the delegate do not resolve: they take `resolved_config` from `delegate-prompt.md` |
| `reviewer-a`, `reviewer-b`, `fixer`, `burndown.rounds`, `burndown.stages` | `skills/burndown-reviews/SKILL.md` | at loop start, before the stage gate |
| `implementer`, `task-reviewer` | `skills/subagent-driven-development/SKILL.md` | at run start |
| `reviewer-a`, `reviewer-b` (SDD final-review **escalation panel**) | `skills/subagent-driven-development/SKILL.md` | at panel dispatch |
| `reviewer-a`, `reviewer-b` (code-review **escalation panel** — `requesting-code-review` path) | `skills/requesting-code-review/SKILL.md` — the **dispatching orchestrator**, *not* `code-reviewer.md` | interpolated into the prompt at dispatch |
| `reviewer-a`, `reviewer-b` (code-review **escalation panel** — **SDD code-quality path**) | `skills/subagent-driven-development/SKILL.md` — `code-quality-reviewer-prompt.md` line 11 dispatches *via* `requesting-code-review/code-reviewer.md` and line 26 inherits its escalation guidance, so SDD is the dispatcher here | interpolated into the prompt at dispatch |
| `research-delegate` | `skills/delegating-research-spikes/SKILL.md` | at delegate dispatch |
| `advisor`, `advisor.stages` | `skills/product-advisor/SKILL.md` | before Announce |
| `workflow_escalation` | `skills/escalating-to-workflows/SKILL.md` | when consulted at an escalation site |
| **every key — reads all, acts on none** | `commands/spandapowers-config.md` (§ "Inspecting the resolved configuration") | resolves both sections on invocation, exactly as a run start would, then prints and dispatches nothing |

**A prompt template cannot own config.** `skills/requesting-code-review/code-reviewer.md` is not a skill
an orchestrator reads — it is a **prompt template whose text executes inside a dispatched subagent**.
However question 2 resolves, values a prompt template uses are **resolved by the dispatching orchestrator
and interpolated into the prompt** before dispatch; the same rule holds for any other such file. That
template has two escalation-panel model values and **two** dispatchers (`requesting-code-review` and SDD's
code-quality path); both must interpolate, or an escalated review reaches line 114 with both role values
unresolved. The carve-out covers those two values and **nothing else** — `workflow_escalation` is never
interpolated (§ "`workflow_escalation`").

### Inspecting the resolved configuration

Three files that each override each other per row are not readable by inspection: a user cannot tell what
their settings resolve to by opening any one of them. A read-only surface makes the merged result visible.

**Entry points.** A new slash command **`/spandapowers-config`**, plus a documented plain-language
affordance — "show me my config", "what settings am I running" — so the capability is reachable without
knowing the command name.

**What it prints.** It resolves both sections across all three layers **exactly as a run start would**,
using the same rules and the same code path a run uses; a divergence between what it shows and what a run
does would make it worse than nothing. Output is the merged table with a **provenance column per row** —
`user` / `project` / `shipped` — so the answer to "why is this value 3?" is on the same line as the value.

It also replays **every warning the resolution produced**, which is otherwise only visible mid-run:

- an unparseable row, named with its originating file (§ Validation);
- a collapsed `reviewer-a`/`reviewer-b` pair — I1's warning;
- a `*.stages` cell that will **fall back rather than disable** (the empty-cell trap in
  § "`burndown.stages` and `advisor.stages`"), the single most costly misconfiguration available.

**The derived consequence.** It prints the number the user actually cares about: **at these settings, a
full spec/plan/impl cycle is up to N subagent dispatches.** `N` is computed with the arithmetic already in
§ Problem — per burndown, `burndown.rounds × 3 + 2`; per cycle, that summed over the stages in
`burndown.stages`, plus one advisor dispatch per stage in `advisor.stages`. At the shipped defaults that
is § Problem's **69** config-governed burndown dispatches (`(7 × 3 + 2) × 3`) **plus one advisor dispatch
per stage in `advisor.stages`** (`+ 3`) = **72** — the 3-dispatch delta against § Problem's figure is the
advisor, which § Problem excludes. The figure covers the config-governed dispatches only; SDD's per-task
`implementer` and `task-reviewer` dispatches scale with the plan's task count and are not knowable before
a plan exists, and the printed line **says so** rather than letting `N` be read as a total.

**It costs zero subagent dispatches.** It is pure resolution plus printing — no Task tool call, no model
invoked. That is what makes it usable as a habit rather than a considered action, and an implementer must
not "improve" it by dispatching an agent to explain the output.

**Scaffold action.** The same command can write a starter `~/.claude/spandapowers.md` (or the project
file) containing **every recognized key, commented out, with its shipped value** — so a user *edits* a
correct file rather than authoring one from memory. This removes most of the typo class that the
warn-on-fallback rules exist to catch: a key that is already spelled correctly on the page cannot be
misspelled by a user who is only uncommenting it. **It must never overwrite an existing file without
explicit confirmation** — the user file is the layer holding their spend ceiling, and silently replacing it
with defaults would raise volume without their knowing.

**Secondary benefit: a cheap smoke test for the two environment questions.** Question 1 (how a skill
locates the plugin root) and question 2 (whether a dispatched subagent can reach it) are otherwise
observable only by starting a real run and watching what happens. Invoking `/spandapowers-config` on a
given harness build reaches the shipped layer for free, and is **evidence for question 1 only insofar as
it uses the same plugin-root mechanism the skills use** — the command body is a slash command, not a
skill, so it exercises neither `$CLAUDE_PLUGIN_ROOT`-in-a-skill nor a skill's own base directory as such.
The **authoritative** criterion remains § Verification's "Shipped-default path exercised with neither
optional layer present", which runs through a real skill; § Verification carries a smoke-test criterion
for the command alongside it.

**Harness reach.** `commands/` is excluded from the downstream Codex plugin
(`scripts/sync-to-codex-plugin.sh`, `EXCLUDES` array), so the slash command itself is a Claude-Code
surface. The **plain-language affordance is the portable path**: it is documented in
`config/spandapowers.md` and the README, both of which ship everywhere, so an agent on any harness can
perform the same resolve-and-print on request. No sync-script change is made for this.

## Section 1 — Models

### Role table

Seven roles, one per distinct dispatch kind. The granularity lets the **high-volume** roles be turned down
independently of the **high-judgment** ones — `reviewer-a`, `reviewer-b` and `fixer` fire once per burndown
round at each of three stages, while `research-delegate` fires rarely.

| role | default | dispatch sites | volume |
|---|---|---|---|
| `reviewer-a` | `opus` | burndown reviewer #1 (step A, and the inventory pass); **escalated** review-panel slot A — `code-reviewer.md` line 114 (both dispatch paths) and the SDD final-review panel (line 278) | 1/round × stages |
| `reviewer-b` | `sonnet` | burndown reviewer #2 (same sites); **escalated** review-panel slot B (same sites) | 1/round × stages |
| `fixer` | `opus` | burndown step F | 1/round × stages |
| `implementer` | `opus` | SDD implementer | 1/task |
| `task-reviewer` | `opus` | SDD spec-compliance reviewer, code-quality reviewer, and the **routine (non-escalated)** final whole-implementation reviewer | 2/task + 1/impl run |
| `research-delegate` | `opus` | `delegating-research-spikes` delegate | rare |
| `advisor` | `opus` | `product-advisor` agent, both depths | 1/stage |

Defaults are the pre-swap tiering — `opus` where the best model is wanted, `sonnet` as the diversity
second. No default uses Fable.

**SDD's final whole-implementation review appears once, not twice.** Normally it is a single
`task-reviewer` dispatch; only when *escalated* to the two-model panel does it become a `reviewer-a` +
`reviewer-b` pair, and then it is no longer a `task-reviewer` dispatch. One dispatch, one role, always.

**Accepted coupling.** `reviewer-a`/`reviewer-b` therefore span both the high-volume per-round pair and
the rare, highest-blast-radius escalation panels, awkwardly beside the split that motivates the
granularity. Accepted deliberately: the panels *are* reviewer dispatches, drawing on the same diversity
invariant (I1), and an eighth role for a site firing a handful of times per repo-year would violate the
per-dispatch-kind principle more than the coupling does. Consequence, stated explicitly: retuning the
panels retunes the per-round pair too.

### Two deliberate consequences

**`advisor` collapses to a single role.** Today: `fable` at light (spec/plan), `opus` at deep
(impl/standalone) — the *better* model on the *lighter* pass. That inversion is deliberate in the
2026-07-24 advisor spec on a cost rationale ("redirect is cheap" / "paid once per run"), but does not
survive a tier shift coherently: shifting down would put the deep whole-codebase synthesis pass on
`sonnet`, contradicting that spec's "the model best suited to high-judgment synthesis". One role,
defaulting to `opus`, resolves it. **Depth is unchanged** — still stage-driven exactly as today (`light`
at spec/plan, `deep` at impl/standalone), with `skills/product-advisor/SKILL.md` the single source of
truth. Only the model becomes configurable.

**`fixer` becomes tunable.** It is currently hard-locked ("not a tunable parameter — no code path may set
it to anything other than `fable`"), justified by "call-site traceability and minimal diff" — not a
behavioral guarantee — so config-tunability breaks nothing it was protecting. The `fixer_model` **input
parameter is therefore removed entirely** from `burndown-reviews` and all three call sites: the fixer
model comes from config, and two channels for one value is how they drift.

## Section 2 — Limits

### `burndown.rounds` (default `7`)

Replaces the inline round cap in `skills/burndown-reviews/SKILL.md`. Every round number written as a
literal derived from the default cap generalizes to an expression in `rounds`: **the loop bound is
`rounds`, the inventory pass is `rounds + 1`, the first post-extension round is `rounds + 2`** (written
`9` today). Worked examples that bake in the arithmetic — the `r18` post-extension stamp — are restated as
visibly derived rather than deleted. This extends a discipline the skill already half-enforces ("Do NOT
hardcode `r8`…"; "Do NOT hardcode '7 rounds'"); the remaining literals are the ones that escaped it. The
**"run more rounds"** voice tunable is unaffected: it still restarts the inner loop for a user-specified
count with sequential numbering, overriding `burndown.rounds` for that extension, as explicit user intent
always does.

### `burndown.stages` and `advisor.stages` (default `spec,plan,impl`)

Comma-separated subset of `spec,plan,impl`. A stage not listed means the pass is skipped with a one-line
notice, exactly as today under the per-run skip flags.

**To disable a pass entirely, write the literal `none`** — the row is `| burndown.stages | none |`. Do
*not* leave the cell empty: an empty or whitespace-only value is **unparseable** and falls back to the
next layer — the project file if it sets the row, the shipped `spec,plan,impl` otherwise — the exact
opposite of disabling.
`none` is the disabled sentinel for `burndown.stages` and `advisor.stages` **and nothing else**; in
particular it is *not* an intent value (the neutral intent is `unset`, below). Any other unrecognized
`*.stages` value, empty included, is unparseable and falls back.

**Interaction rule with the existing per-run skip flags — explicit user intent wins in both directions:**

| | config lists the stage | config omits the stage |
|---|---|---|
| user says nothing (`unset`) | pass runs | pass skipped |
| user says "skip the burndown" (`skip`) | pass skipped | pass skipped |
| user says "run the burndown on this" (`force`) | pass runs | **pass runs** |

Config is the persistent default; a conversational instruction overrides it either way — the repo's own
instruction priority (`using-superpowers` § "Instruction Priority") applied to configuration. The
conservative-default detection discipline is unchanged: ambiguous intent is not a skip.

**Where the gate lives.** Responsibility splits cleanly and identically for both passes:

- The **parent skill** owns *user intent*, as today. Its skip detection widens from a boolean to a
  three-valued intent — `skip` | `force` | `unset`. `force` is set only on an explicit affirmative
  instruction; the conservative default for ambiguous intent is `unset`.
- **Two independent values, never one.** `burndown_skip` becomes **`burndown_intent`** and `advisor_skip`
  becomes **`advisor_intent`**; they are *not* collapsed into one shared value. The independence is a
  load-bearing guarantee in the live skills and survives verbatim in force: brainstorming's "A user may
  skip one review and keep the other — the two flags are independent", and the same sentence in
  `writing-plans` and in `subagent-driven-development` (whose § "Product Advisory Pass" *depends* on it —
  it re-derives `diff_paths` precisely because the burndown pass may have been skipped while the advisor
  pass runs). Any combination is legal: skip the burndown and keep the advisor, force one, leave the
  other `unset`.
- The **invoked skill** (`burndown-reviews`, `product-advisor`) owns the *config gate*. It receives
  `stage`, **its own** intent value, and `resolved_config` (§ "Resolution order"), and resolves the table
  above: `skip` → return immediately; `force` → run; `unset` → run iff `stage` is listed in the `*.stages`
  value it reads from `resolved_config`.

This puts the gate at one site per pass rather than three, keeping each skill's stage policy in the file
that already owns it. A config-gated no-op returns a one-line "skipped by config" notice — a **third**
skip case beside `No suggestions.` and an intent skip, which the parents' downstream prose widens to cover
(§ Changes) — so the parent's reporting contract is still satisfied.

**Carve-out:** the `standalone` stage — the `/product-advisor` slash command and direct user invocation —
**ignores `advisor.stages` entirely**. Invoking it *is* the explicit request, and explicit intent wins.
`advisor.stages` governs only the three checkpoint-driven passes.

### `workflow_escalation` (default `enabled`)

**This section is the single canonical statement of the escalation gate. Nothing in § Changes restates
it, and no per-site gate text is added at any escalation site.**

**One mechanism, one gate.** `skills/escalating-to-workflows/SKILL.md` — the skill every escalation site
already routes through — gains one line stating that the whole skill is **inert** when `workflow_escalation`
is `disabled`, and that escalation sites fall through to their documented non-Workflow remedies. **That line
is authoritative for every escalation site.** The live sites are deliberately **not enumerated here**:
§ Verification's escalation-site grep derives them and its output is the authority, because a hand-maintained
list in this spec goes stale against the skills it describes. Gating a subset would be worse than gating
none — half-gating is how a reader concludes the ungated sites are deliberately exempt. Every site inherits
the flag by routing through the skill.

**Every escalation decision is a dispatching orchestrator's, so the flag reaches every site — but the
orchestrator does not always hold `resolved_config`:** `dispatching-parallel-agents` is entered directly by
the session and is neither a `resolved_config` consumer nor a self-resolving top-level entry. **A consult
with no `resolved_config` available therefore defaults to `enabled`** — the shipped value, and today's
behavior — never falling through to the non-Workflow remedy, which would leave such a site permanently
non-escalating whatever the user configured: exactly the half-gating ruled out above.

**The user-visible consequence, which must be disclosed and not buried:** `workflow_escalation = disabled`
governs only consults reached from a run that holds `resolved_config`. A fan-out entered directly by the
session — `dispatching-parallel-agents`, today the one such site — still escalates. The knob is therefore
not an absolute kill switch, and § Changes requires this sentence to appear in `config/spandapowers.md`
beside the key, so a user reading "exactly `enabled` or `disabled`" is not misled about its reach. The prompt-template
sites are orchestrator-facing for **two different reasons; do not state it as one blanket claim.** Verified
**by fence position**: `spec-reviewer-prompt.md` line 63 (fence closes at line 61) and
`code-quality-reviewer-prompt.md` line 26 (fence spans lines 9–18) sit outside the block those files hand to
the subagent, so SDD, the dispatcher, reads them. Verified **by who decides**: `delegate-prompt.md` lines 29
and 104 are read by the delegate, itself the orchestrator of its own leaves, holding `resolved_config` under
either branch of question 2; `code-reviewer.md` lines 112 and 114 get **no fence argument — that file has no
Task-tool block at all, so its whole text is the prompt delivered to a full-tool-access reviewer** and are
orchestrator-facing on the *decision* instead: whether to escalate *this single-reviewer dispatch* is always
settled by the dispatching SKILL.md before dispatch, never inside the reviewer's own turn. That file is
therefore **the one prompt template edited for this flag** (§ Changes), restating both lines as addressed to
the dispatcher — otherwise the kill switch leaks at both of its sites. So `workflow_escalation` is still
**never interpolated into a prompt template**, the carve-out staying scoped to the two escalation-panel model
values; any site where the *subagent* decides must be re-shaped so the orchestrator decides, not patched by
interpolating the flag.

**Fallback when disabled.** Sites fall through to the remedies already documented beside them — more
context and re-dispatch, break the task into smaller pieces, or escalate to the human. That is *almost*
always a pre-existing path, but **not universally**: **SDD BLOCKED case 2**
(`subagent-driven-development/SKILL.md` line 125, "If the task requires more reasoning") names the dynamic
Workflow as its *only* documented remedy, so disabling escalation would leave it with no branch. Its
fallback when `workflow_escalation` is `disabled` is **escalate to the human** — case 4's remedy, the one
genuinely new fallback here, written into the SDD edit rather than left implicit.

## Run spend reporting

Every run closes with a **spend report** — every run, meaning **every self-resolving top-level entry that
dispatches**: the three stage entries, a direct `requesting-code-review`, `/product-advisor` standalone,
and, on question 2's *reachable* branch, the research delegate (§ Changes assigns the step to each).
`/spandapowers-config` is the one self-resolver excluded, because it dispatches nothing and so has no
spend to report. The load-bearing requirement is that it is an **attribution, not
a total**: it must show specifically where the time *and* the money went. A single number tells a user
their cycle was expensive, which they already knew; it does not tell them which knob to turn.

### What it attributes

Two axes, both required, at minimum **dispatch count, wall-clock time, and tokens** per cell:

- **By role** — `reviewer-a`, `reviewer-b`, `fixer`, `implementer`, `task-reviewer`, `research-delegate`,
  `advisor`. This is the axis that maps onto the model table, so a user can see whether their
  `reviewer-b = sonnet` choice actually mattered against `fixer` firing once per round.
- **By pass/stage** — which pass (burndown, advisor, SDD implementation, research spike) and which stage
  consumed the run. This is the axis that maps onto the limits table.

**Nested spend is itemized, not absorbed.** The research delegate is *itself* a dispatched subagent that
runs `writing-plans`, SDD and two internal burndown passes (§ "Resolution order", question 2), so a single
`research-delegate` usage block can hide dozens of nested dispatches — potentially the largest single line
in a run. Reporting it as one opaque row would defeat the section's whole purpose at exactly the point
where the spend is biggest. So **the delegate returns its own spend breakdown to the host, which merges it**
rather than reporting one aggregate row. Consequences an implementer must honor:

- `delegate-prompt.md` gains a spend-breakdown return alongside its existing return contract — the delegate
  already closes with a run-spend report of its own (it is a listed run-close entry), so this reuses that
  artifact rather than adding a second accounting path.
- **Double-counting is the hazard.** Whether the host's `research-delegate` usage block already includes
  nested subagent tokens is not established, and this spec does not assume it. The implementation must
  determine it empirically and then follow one rule, stated in the report: either the host's block is the
  total and the merged breakdown *partitions* it, or the block covers the delegate's own turns only and the
  breakdown *adds* to it. The report must never present a figure that is the sum of an aggregate and its
  own components.
- The delegate's merged rows keep their own role and pass labels, so a `fixer` dispatch inside the
  delegate's internal burndown is attributed to `fixer`, marked as delegate-nested rather than host-level.

**Tokens, not cost.** The usage block returns one undifferentiated `subagent_tokens` total per dispatch —
no input/output split and no model attached (§ "Token observability") — so a currency figure cannot be
measured, only derived from a pricing table plus an assumption about token type. The report therefore
states **tokens**. If a cost figure is ever wanted, it is a **labelled estimate** derived from tokens ×
the configured model for that role, presented as an estimate and never as a measured number.

It also reports:

- **Rounds actually run versus the configured cap.** Early convergence is the single largest saving
  available and is currently invisible: a run that converges at round 3 of 7 saved 12 dispatches and never
  says so. A user who cannot see that will not lower the cap, and will not learn that they could.
- **Which passes were skipped, and why** — distinguishing **intent-skipped** ("skip the burndown" this
  run) from **config-skipped** (the stage is not in `*.stages`). Those are different user actions with
  different fixes: one recurs by default, the other was a one-off. Collapsing them into "skipped" loses the
  distinction the three-valued intent exists to carry.

### Relationship to the existing trajectory report

`burndown-reviews` **already emits a report at every termination** (§ "Trajectory report", columns:
Round | Findings | H | M | L | nit | Applied | Override | Escalated | Deferred). The spend report
**extends that surface rather than duplicating it**, in two parts:

1. **Three columns added to the existing trajectory table** — `Dispatches | Wall | Tokens` — because the
   per-round axis is one the table already indexes, and a second round-indexed table would force the
   reader to join two tables by round to answer "which round was expensive?".
2. **One adjacent per-role table** under the same § "Trajectory report" heading, because role attribution
   has no axis in a round-indexed table at all and cannot be expressed as more columns. That table only
   ever sees the three roles the burndown itself dispatches — `reviewer-a`, `reviewer-b`, `fixer`.

The **run-level** report — the pass/stage axis, the rounds-versus-cap line, and the skip accounting — is
emitted by the top-level skill at run close, since it spans passes the burndown never sees (advisor, SDD,
research spike).

**The run-level report also carries a per-role table**, for the roles the **parent** dispatched:
`implementer`, `task-reviewer`, `advisor`, `research-delegate`. Without it the by-role axis has no home
for four of the seven roles, and at impl the dominant spend — `implementer` and `task-reviewer` — would be
unattributable anywhere. The burndown's own three roles are **not** repeated there: they appear as a
single **pass total** for the burndown, pointing at the trajectory report's per-role table for the
breakdown. The two role tables therefore partition the seven roles between them, and no figure appears on
two of them.

### Whole-cycle roll-up — scoped out

**No cross-stage roll-up is built.** § "Resolution order" establishes that a feature cycle is three
separate runs, typically in three sessions, and that **nothing carries across a run boundary**. A
whole-cycle figure at impl would require the first persisted cross-run state in this design, and inventing
a record file for a reporting nicety is not worth that. The cycle-level number is already available where
it is more useful anyway: `/spandapowers-config` predicts it before the cycle starts.

### Token observability — settled, not open

**Whether a dispatching orchestrator can observe a subagent's token usage and wall-clock time: yes.**
Unlike § "Resolution order"'s two questions, this one needs no implementation-time experiment — it was
answered empirically while this spec was being written. Every `Task` dispatch during the 2026-07-26/27
burndown of this document returned a usage block to the orchestrator, of the form:

```
<usage>subagent_tokens: 81405
tool_uses: 32
duration_ms: 410423</usage>
```

Verified on Claude Code **2.1.220**, across all 17 reviewer and fixer dispatches of
this spec's own burndown. So all three attribution axes the report needs — **dispatch count** (counted by
the orchestrator), **tokens** (`subagent_tokens`), and **wall-clock** (`duration_ms`) — are available per
dispatch, which is exactly the granularity the per-role and per-stage breakdown requires. `tool_uses` is
also returned and is a reasonable fourth column if it proves informative.

Two rules survive from treating this as a risk:

- The implementation reads these fields; it **must never estimate tokens from dispatch counts and present
  the result as measured.** A fabricated cost number is worse than an absent one, because the user tunes
  against it.
- If a future build or a non-Claude-Code harness stops returning the block, the report degrades to
  dispatch count and wall-clock and **says token figures are unavailable on this build** — it does not
  silently omit the column.

### Why this earns its place

The value is **comparative**: two runs of the same shape under different settings make the knobs legible
in a way the config file's prose cannot. It is also what teaches the lesson § Problem opens with — that
**volume dwarfs model choice** — which runs against the user's instinct to reach for the model table
first. Note the deliberate sequencing with § "Inspecting the resolved configuration": **A predicts cost
before a run, B measures it after.** A dispatch budget that acted on either is explicitly out of scope
(§ Non-goals).

## Invariants that must be re-expressed

Four invariants are phrased in terms of Fable specifically and stop being well-formed once the model is
configurable.

### I1 — Reviewer diversity

`reviewer-a` and `reviewer-b` **SHOULD** resolve to different models. Cross-model review diversity is the
entire reason the pair exists — but a collapsed pair is a **supported-but-warned configuration**, not an
error. Deliberately not a MUST: nothing enforces it, and nothing should. An implementer must not add
enforcement, substitution, or a hard failure here.

The carve-out prose in step A ("**Deliberate carve-out — do not 'consistency-fix'**") is rewritten from
model names to role names: intentional cross-*model* diversity between two distinct roles; do not collapse
it to one. The parenthetical about the escalated review panels being a separate gated carve-out is
load-bearing and is preserved, restated in role terms.

**If a user override collapses them,** the orchestrator emits a one-line warning **at the run's single
config-resolution point** — the run-start resolution step § Changes adds — and **proceeds as configured**.
Because resolution happens exactly once per run, the warning fires **once per stage-driven run (three per
feature cycle), plus once per direct `requesting-code-review` invocation** — that entry is a top-level
resolver (§ "Resolution order"), is not tied to a stage, and may recur any number of times per cycle. Each
run warns once however many files consume `reviewer-a`/`reviewer-b` (§ Verification derives that set by
grep; do not hand-count it here), whereas warning at dispatch would emit `burndown.rounds + 1` identical
lines per stage — **24 per feature cycle** at the default cap, against 3. It does not silently substitute a
different model: a silent override would be a worse failure than a degraded pair.
`/spandapowers-config` prints the same warning without dispatching, so a user can discover a collapsed
pair before a run rather than at the top of one.

### I2 — The "no more capable model" claim

`skills/subagent-driven-development/SKILL.md` asserts "there is no more capable model than Fable, so the
lever is multi-agent decomposition" and "the lever is not a bigger model (there isn't one)". Both stop
being true by construction once the model is configurable, and are rewritten to preserve the behavioral
push without the factual dependency: "the lever is not swapping in a bigger model — it is escalating that
leaf to a dynamic Workflow", the "(there isn't one)" parenthetical dropped. This is tuned behavior-shaping
content, so the edit is minimal: **the imperative survives verbatim; only its justification clause
changes.** § "Model Selection" and its "no per-task model selection" claim are also rewritten — per-task
selection remains unsupported, but the models come from config roles rather than a hardcoded name.

### I3 — The Claude Code ≥ 2.1.170 floor

Stated unconditionally in burndown step A today because `fable` was hardcoded there. It is a property of
the *value* `fable`, not of the burndown skill, so it moves into `config/spandapowers.md` beside the model
table, restated conditionally: configuring `fable` for any role requires Claude Code ≥ 2.1.170 (verified
floor); on builds without `fable` support the dispatch fails loudly at validation rather than silently
downgrading.

### I4 — Unknown slugs

Covered in § "Validation". Documented in the config file; no defensive code path.

## Changes (live content only)

Line numbers are pre-edit and will shift during implementation.

### New: `config/spandapowers.md`

The two tables from § "The configuration surface", plus the **three-layer** resolution order and its
`user > project > shipped` precedence (with the one-sentence reason: the personal file is a spend ceiling,
so a repo cannot raise it), the per-row fallback rule, § Validation's recognized-values table and
warn-on-fallback rule, the I1 diversity invariant, the I3 Fable version floor, the I4 no-validation note,
and a pointer to `/spandapowers-config` and its plain-language equivalent. Single source of truth for
operational policy, written to be read directly by a user.

**Project layer — documented here, never created.** `<repo>/.spandapowers/config.md` is a file in the
*consumer's* repo, not in this one. Nothing in this plugin creates it, and no run treats its absence as a
problem; it is documented in `config/spandapowers.md` and the README so a team knows the layer exists, and
`/spandapowers-config`'s scaffold action can write a starter copy on request. Say explicitly that it is
optional, checked in, and **overridden by** a contributor's `~/.claude/spandapowers.md` — a reader who
assumes git-config precedence will otherwise expect the opposite.

**No sync-script entry for `.spandapowers/`.** It is a **consumer-repo** path, not a plugin path — it
never appears in this repository, so `scripts/sync-to-codex-plugin.sh` has nothing to include or exclude
for it. Recorded here so an implementer does not re-derive it or add a spurious exclusion.

**Required disclosure beside `workflow_escalation`:** the reach limitation stated in § `workflow_escalation`
— the flag governs only consults reached from a run holding `resolved_config`, so a fan-out entered
directly by the session still escalates. A user must not read "exactly `enabled` or `disabled`" as an
absolute kill switch.

**Downstream Codex sync.** `config/` is a new top-level directory, and `scripts/sync-to-codex-plugin.sh`
(the `EXCLUDES=( ... )` array, lines 44–76) excludes specific top-level paths from the downstream Codex
plugin. `config/` is **not** added to that list — `config/spandapowers.md` **ships** to Codex and every
other harness build (§ "Resolution order" → harness scope). No sync-script edit is required; this line
puts the ship-it decision on the record rather than leaving it an accident of the exclusion list.

### New: `commands/spandapowers-config.md`

The `/spandapowers-config` slash command specified in § "Inspecting the resolved configuration". Follow
the established shape of `commands/product-advisor.md`: YAML frontmatter with a `description`, then body
prose that states what the command does and what it does *not* do — but **unlike** that file, this command
invokes no skill and dispatches no agent, so the body carries the behavior directly rather than delegating.

- **Default invocation:** resolve both sections across all three layers, print the merged table with a
  provenance column, replay every resolution warning with its originating file, and print the derived
  `N` dispatches-per-cycle line with its stated exclusion of per-task SDD dispatches.
- **Argument:** a `scaffold` argument (`/spandapowers-config scaffold`, and the plain request "set up my
  config file") writes the starter file — user layer by default, project layer on request — with every
  recognized key commented out at its shipped value. **Never overwrites without explicit confirmation.**
- State in the body that the command **costs zero subagent dispatches** and must not be "improved" into
  dispatching one, and that the same result is available by asking in plain language.
- **Not synced to Codex:** `commands/` is already in `sync-to-codex-plugin.sh`'s `EXCLUDES` array, so no
  script edit is needed and none should be made — the portable path is the plain-language affordance
  documented in `config/spandapowers.md` and the README (§ "Inspecting the resolved configuration").

### `skills/burndown-reviews/SKILL.md` — the bulk of the change

- **Frontmatter description:** "Drives Fable + Opus reviewers concurrently" → role wording, naming no model.
- **§ Inputs:** delete the `fixer_model` bullet (line 21); add a `burndown_intent` input
  (`skip` | `force` | `unset`) per § "Where the gate lives"; add a **`resolved_config`** input passed by
  the invoking parent, plus a short § "Configuration" noting that `reviewer-a`, `reviewer-b`, `fixer`,
  `burndown.rounds` and `burndown.stages` are read from it, that this skill owns them, and that a missing
  `resolved_config` is a loud failure naming the parent — never a local re-resolution.
- **§ Loop execution, before the loop:** resolve the `burndown.stages` gate against `stage` and
  `burndown_intent`; on a config-gated skip return the one-line notice without dispatching.
- **§ Spec, authority paragraph** (line 28): repoint from the 2026-06-10 Fable-swap spec to this spec and
  **widen its stated scope**. It claims authority over the 2026-05-04 burndown spec for *model selection*
  only; the skill now also diverges from that spec on **round count** (`burndown.rounds` replaces its
  7-round pseudocode) and **stage gating** (which that spec does not contemplate). It must therefore read
  as authoritative for all three over that spec's pseudocode, dispatch table, and user-voice
  fixer-override feature — otherwise a reader sent there "for the why and the edge cases" hits a
  conflicting round cap with no precedence rule.
- **Loop initialization** (line 39): `fixer_model_for_stage = fable   # fixed for all stages; not
  tunable` → **`fixer_model_resolved`**, taken from config, comment updated to match. Renaming off the
  `fixer_model_*` stem is deliberate — it keeps § Verification's `fixer_model` grep unambiguous.
- **Loop bound** (line 42): "For each round 1 through 7" → `1 through burndown.rounds`.
- **Step A** (line 46): `model="fable"` / `model="opus"` → the resolved `reviewer-a` / `reviewer-b`;
  finding-ID stamps `fable-r{round}-{n}` / `opus-r{round}-{n}` → `a-r{round}-{n}` / `b-r{round}-{n}`;
  carve-out prose rewritten per I1; the line-48 version-floor note removed here, relocated per I3.
- **Step F** (line 64): "`model=fixer_model_for_stage` (always `fable`)" →
  "`model=fixer_model_resolved` (from config)".
- **Round-number generalization** — **eight** literals derived from the default cap, each restated as an
  expression in `burndown.rounds` per § "`burndown.rounds`": line 42 (loop bound, above); line 71 and
  line 75 ("round 8 still runs", on fatal abort and on the non-progress short-circuit); line 77 ("After
  the loop (round 8 — inventory pass)"); line 79 (`fable-r8-{n}` / `opus-r8-{n}` inventory stamps **and**
  the post-extension example "(e.g., `r18` after 10 extension rounds concluding at round 18)"); line 84
  ("8 for the initial inventory"); line 94 (§ Voice tunables — "sequential numbering (round 9, 10, ...)",
  where `9` is `burndown.rounds + 2`); line 104 (trajectory report: "Round-8 inventory rows", "round 8
  doesn't judge or fix"). The line-79 `r18` example is **retained, not deleted**, restated so its
  arithmetic is visibly derived (`rounds + 1 + 10` extension rounds = `r18` at the default cap) — the
  worked example is what makes the adjacent "Do NOT hardcode `r8`" warning land. Those "Do NOT hardcode"
  warnings (lines 79, 84) are retained and extended to cover the configured cap.
- **Round-8 merge variables** (line 80): `final_fable + final_opus` → `final_reviewer_a +
  final_reviewer_b`, removing the same-name/different-referent collision the Fable swap introduced against
  the 2026-05-04 spec's pseudocode (where `final_opus` denotes the *first* reviewer) and that spec papered
  over with a correspondence map. New map, spec-side only: `final_opus` → `final_reviewer_a`,
  `final_sonnet` → `final_reviewer_b`.
- **§ Trajectory report** (lines 98–104) — the spend-report extension of § "Run spend reporting". Add
  `Dispatches | Wall | Tokens` to the existing column list (line 102) and its Σ totals row, plus an
  **adjacent per-role table** below it — one row per role this run dispatched, same three measures. The
  report's existing termination trigger (line 88, "after every termination") is unchanged and covers the
  new content; do not add a second emission point. Per the degradation rule in § "Token observability —
  settled, not open": if a future build or harness stops returning the usage block, the `Tokens` column is
  emitted with an explicit unavailable marker, never an estimate and never silently omitted. The round-8 caveat ("inventory rows show Findings + severity breakdown only") does **not**
  extend to the new columns: the inventory pass dispatches two reviewers and its spend is real.

### Run-close spend report — every dispatching top-level entry

Each file that starts a **run** gains a **run-close step** emitting the run-level half of § "Run spend
reporting". The step is **scoped to what the file actually holds** — an implementer must not emit a field
with no source:

| file | emits |
|---|---|
| `brainstorming/SKILL.md`, `writing-plans/SKILL.md`, `subagent-driven-development/SKILL.md` | the **full** step: pass/stage attribution, the parent-dispatched per-role table, the rounds-actually-run versus configured-cap line, and the skip accounting distinguishing **intent-skipped** from **config-skipped** |
| `requesting-code-review/SKILL.md` | dispatch count, wall-clock and tokens **by role and by pass only**. It runs no burndown and no advisor, so it holds no `burndown_intent`, no `advisor_intent` and no round cap: the rounds-vs-cap line and the skip accounting are **omitted, not emitted empty** |
| `skills/product-advisor/SKILL.md`, **`stage=standalone` only** | the same reduced form. A standalone advisor run is real spend and must report it; the three checkpoint-driven stages report through their parent instead, and add nothing here |
| `delegating-research-spikes/delegate-prompt.md`, on question 2's ***reachable*** branch only | the full step for the delegate's own internal cycle, which it self-resolves and whose internal burndowns it dispatches. On the *not reachable* branch the delegate is not a resolver and emits no run-close report |

The three stage entries, `requesting-code-review` and standalone `product-advisor` already gain a
run-*start* resolution step; these bracket it.

- The pass/stage figures come from what the parent dispatched or invoked during the run. The burndown's
  own per-round and per-role detail stays in its trajectory report and is **not** restated here — the
  run-level report names the burndown pass and its totals, and points at that table. The run-level per-role
  table covers only the roles the **parent** dispatched — `implementer`, `task-reviewer`, `advisor`,
  `research-delegate` — per § "Relationship to the existing trajectory report".
- The skip accounting reads each pass's own three-valued intent and the resolved `*.stages` value, both
  of which the parent already holds; no new state is introduced to produce it. It applies to the three
  stage entries and the delegate only — the entries above that hold neither.
- **No cross-run persistence** — see § "Whole-cycle roll-up". Each run reports its own spend and nothing
  more.

### Burndown and advisor call sites — the flag rename

**The rename is exhaustive, not site-counted.** `burndown_skip` → `burndown_intent` and `advisor_skip` →
`advisor_intent` at **every occurrence of the two flags under `skills/`** — enumerate them with
`grep -rno 'burndown_skip\|advisor_skip' skills/` and work that output line by line; it is the authority, not
any count here (§ Verification), and its one exemption is the eval-record file `test-scenarios.md`. Several
lines carry a flag twice, so **check off occurrences, not lines, or some are missed.**

**Do not work from a fixed per-skill site count.** The flags appear in preconditions, in re-check guards
far from them, *and* inside prose rules that go stale silently if the name changes under them — SDD line
298 re-derives `diff_paths` "because that pass is skipped when `burndown_skip` is true", and brainstorming
line 59 is a context-file existence guard keyed on the burndown having been skipped. Both are load-bearing
and must be updated in place.

The principal sites, which additionally change *shape*:

| file | burndown precondition | advisor precondition | burndown re-check / invoke | advisor re-check / invoke |
|---|---|---|---|---|
| `skills/brainstorming/SKILL.md` | L24 | L26 | L50 / L53 (checklist step 8, sub-step 8.3) | L54 (step 9 — re-check and invoke on one line) |
| `skills/writing-plans/SKILL.md` | L21 | L23 | L151 / L153 | L159 (§ "Product Advisory Pass") |
| `skills/subagent-driven-development/SKILL.md` | L47 | L48 | L284 / L290 | L296 (§ "Product Advisory Pass") |

- **Preconditions** (L24/L26, L21/L23, L47/L48): widen each boolean to its own three-valued intent, each
  `skip` | `force` | `unset`. The conservative default is unchanged — ambiguous intent resolves to
  `unset`, not `skip`. The "the two flags are independent" sentence in each advisor precondition is
  **preserved**, restated in the new names.
- **Re-check sites** (L50, L151, L284 burndown; L54, L159, L296 advisor): each `if <flag> is true … skip
  this section` becomes `if <intent> == skip`. The re-check-here / last-write-wins discipline is
  otherwise unchanged.
- **Run-start resolution — each of these three files is the top-level entry for its stage**, so each
  gains a run-start step: resolve both config sections per § "Resolution order", hold `resolved_config`
  for the run, and **compare the resolved `reviewer-a` and `reviewer-b`, emitting I1's collapsed-pair
  warning when they are equal** — this step is the only site that check lives at. They own no keys; they
  own *resolution*, and are the only producers of the run-level value the invoked skills read. New step
  in `brainstorming` and `writing-plans`; in SDD it merges with the `implementer` / `task-reviewer`
  resolution **this spec adds at SDD run start (a fifth Pre-flight step)** — SDD is both resolver and
  forwarding parent. On question 2's *not reachable* branch, `writing-plans` and SDD resolve at run start
  **only when session-hosted**: invoked inside the delegate they instead declare a `resolved_config`
  input and take the value from `delegate-prompt.md`, failing loudly if it is absent.
- **Burndown invocations** (L53, L153, L290): drop the `fixer_model=fable` argument; pass
  `burndown_intent` **and `resolved_config`**. The latter is the sole source for the `reviewer-a`,
  `reviewer-b`, `fixer`, `burndown.rounds` and `burndown.stages` values `burndown-reviews` reads at loop
  start; omit it and the invoked skill fails loudly per § "Resolution order".
- **Advisor invocations** (L54, L159, L296): pass `advisor_intent` **and `resolved_config`** (the source
  for `advisor` and `advisor.stages`). These are separate dispatches from the burndown invocations;
  without them the advisor never receives its gate input or its config.
- **Research-spike delegation** — `brainstorming/SKILL.md` L43, the REQUIRED SUB-SKILL invocation of
  `delegating-research-spikes`: pass `resolved_config` **and `burndown_intent`** — the former the sole source
  of the `research-delegate` model on **either** branch of question 2 (the host picks the delegate's model
  regardless), the latter what that skill forwards into its own step-3 host burndown. It is not a top-level
  entry and has no other source; omit either and the spike run fails loudly.
- **Downstream "nothing was written" / result-line prose — a third skip case.** Moving the gate into the
  invoked skill adds *skipped by config* alongside `No suggestions.` and an intent skip; each parent's
  post-gate prose contemplates only the latter two — `brainstorming/SKILL.md` line 57 ("On a
  `No suggestions.` run or when `advisor_skip` was set, nothing was written — skip the commit", then the
  mandated result line `product-advisor: spec, {n} new, {m} resurfaced, {k} folded in`),
  `writing-plans/SKILL.md` lines 163 and 169, and `subagent-driven-development/SKILL.md` line 311. After a
  pure rename a config-gated skip leaves `advisor_intent == unset`, so each rule reads as "something *was*
  written" while the parent has no `{n}`/`{m}` for the mandated line. Each widens to **three** cases, and
  on a config-gated skip the parent reports the invoked skill's "skipped by config" notice **verbatim, in
  place of the counted result line** — inventing no counts, driving no gate questions, attempting no
  backlog commit. Same widening for the burndown prose (SDD line 298, brainstorming line 59, above).
- The stage gate itself is **not** added at any of the six burndown/advisor sites — it lives in the
  invoked skill per § "Where the gate lives".

### `skills/subagent-driven-development/SKILL.md`

- **§ Model Selection** (line 109): "All SDD subagents run **Fable**" → the implementer resolves
  `implementer`; the spec-compliance, code-quality and final reviewers resolve `task-reviewer`. "There is
  no cheaper/faster tier and no per-task model selection" → per-task selection stays unsupported, wording
  referencing config roles.
- **Line 111** — "the lever is not a bigger model (there isn't one) — it is escalating that leaf to a
  dynamic Workflow": drop the parenthetical per I2; the rest survives verbatim. (Locate it by that text,
  not by line number: line 105 is the closing fence of the preceding graphviz block.)
- **BLOCKED handling** (lines 124–125): case 1's "re-dispatch (still Fable)" → "(same model)"; case 2's
  Fable claim rewritten per I2, plus its `workflow_escalation`-disabled fallback (escalate to the human)
  as specified in § "`workflow_escalation`".
- **Code-quality reviewer dispatch** (`code-quality-reviewer-prompt.md` lines 11 and 26): this path
  dispatches through `requesting-code-review/code-reviewer.md` and inherits its escalation guidance, so SDD
  must **resolve `reviewer-a` / `reviewer-b` and interpolate both into the prompt** at dispatch, exactly as
  `requesting-code-review/SKILL.md` does. Otherwise an escalated code-quality review reaches
  `code-reviewer.md` line 114 with both role values unresolved.
- **Final-review escalation panel** (line 278): "**Fable + Opus** — review-diversity carve-out" → the
  `reviewer-a` + `reviewer-b` roles, resolved by this skill at panel dispatch.

### `skills/requesting-code-review/`

- `code-reviewer.md` **escalation block (lines 112–114)** — the one prompt-template file this design
  edits, for two separate reasons. Line 114's "**Fable + Opus** — a deliberate review-diversity carve-out,
  the only non-Fable model permitted here" → the `reviewer-a` + `reviewer-b` roles, carve-out restated in
  role terms; **both values are interpolated by whichever orchestrator dispatched this template** (§ "Who
  resolves what, and when"). Separately: this file carries **no Task-tool fence**, so its whole text
  reaches a full-tool-access reviewer — restate lines 112 and 114 as what the **dispatching orchestrator**
  decides before dispatch, so the reviewer cannot read them as licence to spawn a Workflow itself
  (§ "`workflow_escalation`"). No gate text and no flag value is added here.
- `SKILL.md`: a direct code-review request is a **top-level entry**, so this file gains the same run-start
  step as the three stage entries — resolve both sections per § "Resolution order", hold
  `resolved_config`, and emit I1's warning on a collapsed `reviewer-a`/`reviewer-b`. Line 43: interpolate
  both resolved values into the `code-reviewer.md` prompt at dispatch.

### `skills/delegating-research-spikes/`

- **§ Inputs:** declare **`resolved_config`** and **`burndown_intent`** inputs passed by the invoking parent
  (`brainstorming` L43), plus the fail-loudly-naming-the-parent rule when `resolved_config` is absent,
  mirroring `burndown-reviews` § Inputs. Always a sub-skill, never a top-level entry: it never self-resolves.
- **Step 3's host burndown** (`SKILL.md` line 46; line 109 lists it again as the REQUIRED SUB-SKILL) is a
  **live `burndown-reviews` invocation**: pass `resolved_config` **and** `burndown_intent`, both forwarded
  verbatim from what this skill received at `brainstorming` L43 — the spike-spec burndown is part of the
  host's spec run and inherits its intent and stage gate. Omit either and every spike run aborts at step 3.
- `SKILL.md` (line 54): "Dispatch the delegate on model **fable**" → the `research-delegate` model
  resolved from `resolved_config`. `delegate-prompt.md` (line 27): "**You run on model `fable`.**" → a
  model-agnostic statement of the delegate's runtime.
- **Conditional hand-off:** if question 2 in § "Resolution order" resolves to *not reachable*, the
  delegate prompt additionally carries the run's resolved models and limits, for its internal
  `writing-plans`, SDD and burndown passes — and, so the hand-off has a receiver, `writing-plans/SKILL.md`
  and `subagent-driven-development/SKILL.md` each declare a `resolved_config` input under that condition
  (§ Changes → Run-start resolution), consumed instead of self-resolving when invoked inside the delegate.
- **Flag-rename fallout — these files mandate the old flag *by name*, so renaming it orphans the rule.**
  `background-delegate-profile.md` lines 50, 57 (the intercept-table row citing "the 'Never set
  `burndown_skip`' rule above") and 270, plus `delegate-prompt.md` line 120 ("Run full burndown on both
  internal passes — **never set `burndown_skip`**") all restate as: **never set `burndown_intent = skip`**
  on either internal burndown. The correct value is `unset`, not `force` — the rule exists to stop the
  delegate *suppressing* a burndown, not to let it override the user's configured `burndown.stages`.

### `skills/product-advisor/SKILL.md`

- **Frontmatter description:** drop "(Fable+light at spec/plan, Opus+deep at impl)" and the standalone
  "(Opus)"; describe depth only.
- **§ Inputs** (lines 20–27): a **closed input list** that today declares no gate input, so the gate cannot
  be resolved without amending it. Add an `advisor_intent` input (`skip` | `force` | `unset`) and a
  **`resolved_config`** input, mirroring the two `burndown-reviews` § Inputs bullets, plus the same short
  § "Configuration" note for `advisor` and `advisor.stages`, including the fail-loudly rule. (At
  `stage=standalone` the skill is the top-level entry and resolves for itself — warning per I1 on a
  collapsed pair; the input is how the three checkpoint-driven stages get their value.)
- **Line 29** — the standalone paragraph's "`advisor_skip` does not apply (the user explicitly asked for
  it)": renamed to `advisor_intent` and restated as the standalone carve-out of § "Where the gate lives"
  (`stage=standalone` bypasses both the intent check and `advisor.stages`).
- **Dispatch mapping** (lines 98–100): both branches resolve the `advisor` role for the model; the
  stage → **depth** mapping is unchanged and remains the single source of truth.
- **Before step 1 (Announce):** resolve the `advisor.stages` gate against `stage` and `advisor_intent`
  per § "Where the gate lives", with the `standalone` carve-out. On a config-gated skip, return the
  one-line notice without reading the backlog or dispatching.

### `skills/escalating-to-workflows/SKILL.md`

Add the single inert-when-`disabled` line specified in § "`workflow_escalation`". This skill owns the flag;
no per-site gate text is added anywhere else. It reads `workflow_escalation` from the `resolved_config` held
by the orchestrator consulting it, and is **exempt from the generic fail-loudly rule** (§ "Resolution
order"): with no config available at a consult it defaults to `enabled`, never aborting the run.

### `agents/` (three descriptions)

`burndown-reviewer.md`, `burndown-fixer.md`, `product-advisor.md`: rewrite the `description` frontmatter to
name roles rather than models. `model: inherit` is unchanged in all three (and in `code-reviewer.md`).

### `tests/burndown-reviews/MANUAL-VERIFICATION.md`

- Test prompt (line 14): drop `fixer_model=fable` from the invocation.
- **Generalize the file's own pass criteria off the default cap.** Line 19 ("Loop returns 'clean' before
  round 7, OR hits round 8 inventory …") and line 22 ("If the loop fails to converge (round 8 residual
  …)") hardcode the shipped default; restate both as `burndown.rounds` / `burndown.rounds + 1`, so a
  tester running the new `burndown.rounds = 3` case is not reading criteria naming rounds that will never
  occur. The test file is not exempt from the stale-literal defect § Verification polices in the skill.
- Add a config-resolution case: set a user-level `~/.claude/spandapowers.md` overriding
  `burndown.rounds`, confirm the loop honors it and the trajectory report's round count matches.
- **That case must specify teardown, as a step of the test, not a footnote** — unlike the file's
  disposable `/tmp` fixtures it writes a **real, persistent file in the tester's home directory** that
  would silently alter every later burndown run on that machine. Back up any existing
  `~/.claude/spandapowers.md` (e.g. to `….bak`) before writing the override; on completion delete the test
  file and restore the backup if one existed, stated as a required final step.
- Add a second case exercising the **shipped-default path with no user file present** (§ Verification).
  The backup step above already leaves the machine in that state, so the two cases compose.
- Add a third case for **three-layer precedence**: a project-level `.spandapowers/config.md` in the test
  repo setting `burndown.rounds`, overridden by the user file, then honored once the user row is removed.
  The project file lives in a disposable test repo, so it needs no teardown beyond discarding that repo —
  state that, so a tester does not apply the home-directory backup ceremony where it is not needed.

### `README.md` — discovery surface

Config is persistent, user-editable policy, and nothing else in this change tells a user it exists: a
`RELEASE-NOTES.md` entry is an announcement, not a discovery surface. Add a short section **after the
top-level `## Updating` heading at line 124** — *not* the `### Updating` subsection at line 48 under
`## Installation` / `### Claude Code` — alongside the other post-install topics, naming **all three**
paths —
`~/.claude/spandapowers.md` (user), `<repo>/.spandapowers/config.md` (project, checked in, optional and
never created for you), `<plugin-root>/config/spandapowers.md` (shipped defaults) — the override semantics
(partial, per-row, **user > project > shipped**, with the one-line reason it inverts git-config
precedence), the fact that the user and project files are read live while the shipped file requires a
version bump, and a pointer to `config/spandapowers.md` for the full key list. The config file is the
reference; the README is the pointer.

Add one bullet for discovery of the inspection surface: **`/spandapowers-config`** prints the merged
configuration with per-row provenance and the resulting dispatches-per-cycle figure, costs nothing, and
can scaffold a starter file — and the same is available by asking in plain language on any harness.
Mention that every run closes with a spend report attributing time and tokens by role and by pass, so a
user knows to look for it.

### `RELEASE-NOTES.md` and version

Add an entry describing the three-layer configuration surface and its `user > project > shipped`
precedence, the Fable-free defaults, `/spandapowers-config`, and the run spend report — noting the
breaking change (the `fixer_model` parameter no longer exists). Bump the version so the snapshot cache
picks up `config/` and `commands/spandapowers-config.md`.

## Out of scope

- **Historical specs stay unmodified.** `2026-06-10-fable-model-swap-design.md`,
  `2026-07-24-product-advisor-design.md` and `2026-05-04-burndown-reviews-design.md` record what was true
  when written; only the burndown skill's authority note is repointed, at this spec.
- **No `model: inherit` changes.** See § Non-goals.
- **No new harness support and no third-party dependencies.** The config file is plain markdown read by
  the agent; nothing is added to `package.json`.

## Verification

- **`grep -rni fable .` from the repo root** returns nothing outside three by-design survivals: the I3
  version-floor note in `config/spandapowers.md`; **everything under `docs/`** — historical specs *and*
  historical plans (`docs/superpowers/plans/2026-06-11-fable-model-swap.md`,
  `docs/plans/`, `product-backlog.md`, and the plan this cycle itself produces); and existing
  `RELEASE-NOTES.md` entries (line 33 today), an append-only record never rewritten — the new entry may
  of course mention Fable. Repo-root scope is what makes those exemptions do real work.
- `grep -rn 'fixer_model' skills/ tests/` returns **only** `fixer_model_resolved` occurrences inside
  `skills/burndown-reviews/SKILL.md` — no `fixer_model=` argument and no `fixer_model_for_stage` survives
  anywhere.
- **Count occurrences, not lines:** `grep -rno 'burndown_skip\|advisor_skip' skills/ | wc -l` returns
  **1** — `skills/delegating-research-spikes/test-scenarios.md` line 272, which keeps the old name because
  it transcribes what a past run did. All **35 other occurrences** (of 36 today, on 28 lines) are renamed,
  including the `delegating-research-spikes` sites naming the flag inside a prohibition. A
  line-counting `grep -rn` would pass with eight occurrences unrenamed, so it is not the criterion.
- **No dispatch site in an operational skill instruction names a concrete model slug.** Run the slug grep
  at **repo-root scope**: no `model=` argument, agent-dispatch instruction, or "you run on model X"
  statement names a slug anywhere. Exempt, and deliberately not edited (none appear in § Changes):
  `config/spandapowers.md` (the one place slugs belong); `docs/` and `RELEASE-NOTES.md` (historical
  record, above); `skills/delegating-research-spikes/test-scenarios.md` (eval record — 8 opus/sonnet
  occurrences recording past runs); `skills/writing-skills/anthropic-best-practices.md` (vendored guidance
  — quoted slugs only); and `tests/explicit-skill-requests/*.sh` (`--model haiku` drives the harness
  under test, not a plugin dispatch).
- **Coverage is derived, not counted.** This spec deliberately enumerates no site list; three greps do, and
  **their output — never a count written here — is the authority.** (a) `grep -rn 'burndown-reviews\|product-advisor\|delegating-research-spikes' skills/`:
  every line that *invokes* one of the three (rather than naming it in prose) passes `resolved_config`; work
  it line by line. (b) `grep -rn 'escalating-to-workflows' skills/`: every hit but that skill's own frontmatter
  `name:` line is a live escalation site, and none carries per-site gate text. (c) `grep -rn
  'reviewer-a\|reviewer-b' skills/` after the edit: every consumer of the two roles, each taking its value from
  `resolved_config`, none re-resolving, so I1's warning fires once per run whatever the set's size. Beyond (a):
  no invoked skill reads a config file directly at `stage` ∈ {`spec`, `plan`, `impl`}; the only self-resolvers
  are `product-advisor` standalone, a direct `requesting-code-review` request, `/spandapowers-config`, and the
  delegate on question 2's *reachable* branch. With `resolved_config` withheld the invoked skill **fails
  loudly naming the parent and dispatches nothing** — except `escalating-to-workflows`, which defaults an
  unconfigured consult to `enabled`.
- **Three-layer precedence holds in both directions.** With a project file setting `burndown.rounds = 7`
  and a user file setting it to `2`, a run uses **2** — the user file wins, and the reverse ordering
  (project raising the user's ceiling) does not occur. With the user row removed, the same run uses the
  project's `7`; with the project file removed too, the shipped default. Per-row partiality holds at each
  step: a user file changing only `burndown.rounds` still inherits the project file's model rows.
- **Project layer works with no user layer.** With `~/.claude/spandapowers.md` absent, a
  `<repo>/.spandapowers/config.md` row is honored — the case that carries the non-Claude-Code harnesses,
  where it is the top layer.
- **`/spandapowers-config` costs nothing and matches a real run.** Invoking it dispatches **no** subagent,
  and the values it prints match what the next run in the same repo actually resolves. **Verified against
  observable proxies, not against a printed resolved-config line** — no run emits its resolved config, and
  this design deliberately does not add one (a per-run config line is output every user pays for forever,
  to serve a test). Under a non-default user file, compare the command's output against three things runs
  already emit: rounds actually run (trajectory report) against the printed `burndown.rounds`; roles
  appearing in the spend report against the printed model table; and passes reported config-skipped against
  the printed `*.stages`. These test the values that actually drove dispatch, which is the property that
  matters.
  Its warnings fire for a collapsed `reviewer-a`/`reviewer-b` pair, an unparseable row (named with its
  file), and an empty `*.stages` cell. Its scaffold action refuses to overwrite an existing file without
  confirmation.
- **The inspection command smoke-tests question 1, and is not the authority on it.** Invoking
  `/spandapowers-config` on the named build resolves `<plugin-root>/config/spandapowers.md` without
  starting a run; build and result recorded alongside questions 1 and 2's other evidence. It counts as
  evidence **only insofar as it uses the same plugin-root mechanism the skills use** — it is a slash
  command, not a skill. The authoritative criterion is the "Shipped-default path exercised with neither
  optional layer present" bullet below, which runs through a real skill.
- **Spend report attributes, and does not fabricate.** A run that exercises more than one role and more
  than one pass closes with a report broken out **by role and by pass/stage**, showing dispatch count,
  wall-clock and tokens per cell (no currency figure, or a visibly labelled estimate — § "What it
  attributes"); it states rounds actually run against the configured cap, and
  distinguishes intent-skipped from config-skipped passes. The burndown's trajectory table carries the
  three new columns and the adjacent per-role table, with no figure duplicated between the two surfaces.
  **Token attribution reads the dispatch usage block** (`subagent_tokens` / `duration_ms`), already
  verified available — see § "Token observability". No figure in the report is estimated; on a hypothetical
  build that stops returning the block, the report says token figures are unavailable rather than omitting
  the column silently.
- The `burndown-reviews` manual verification passes, including the new round-count override case and its
  teardown.
- **Shipped-default path exercised with neither optional layer present.** With `~/.claude/spandapowers.md`
  moved aside and no `<repo>/.spandapowers/config.md`, a burndown run resolves every model and limit from
  `<plugin-root>/config/spandapowers.md`, confirming question 1's chosen mechanism works on the named
  build. The user-override case does *not* cover this: overriding `burndown.rounds` passes even if
  plugin-root resolution is entirely broken.
- **Subagent reachability answered on the record.** A run that dispatches the background research delegate
  demonstrates which branch of question 2 holds; build and result recorded alongside question 1's.
- **Missing shipped config fails loudly.** With the shipped config file temporarily renamed and neither
  optional layer present, a run **fails naming the expected path** and dispatches nothing — it does not
  fall back to an inline default (there are none). Same for a malformed `burndown.rounds` in the shipped
  file. A missing *user* or *project* file, by contrast, produces no message at all.
- **Round-count generalization:** no round number written as a literal derived from the default cap
  survives in `skills/burndown-reviews/SKILL.md` **or under `tests/burndown-reviews/`** — not only `7` and
  `8` but `9` (SKILL.md line 94) and `18` (line 79), each expressed in terms of `burndown.rounds` or shown
  as visibly derived arithmetic. The only literal cap in the repo is the shipped default.
