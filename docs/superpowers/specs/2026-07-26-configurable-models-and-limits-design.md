# Configurable Models and Volume Limits — Design

**Date:** 2026-07-26
**Status:** Design approved in brainstorming; spec pending user review

## Problem

Two separate problems, one shared cause.

**1. Fable is pinned everywhere and is no longer economical.** The 2026-06-10 Fable swap
(`docs/superpowers/specs/2026-06-10-fable-model-swap-design.md`) shifted every live subagent
dispatch one tier up: `opus → fable`, `sonnet → opus`. Fable is not included in Claude plans
and is expensive. Every dispatch site now names a concrete model inline, across nine files, so
changing model policy means a repo-wide edit and a version bump.

**2. The volume knobs are hardcoded too.** A burndown run is 7 burn rounds (2 reviewers + 1
fixer each) plus a round-8 inventory pass (2 reviewers) = **23 subagent dispatches** when it
does not converge early, and it runs at spec, plan, *and* impl — **~69 dispatches per feature
cycle**. That is the dominant cost in the plugin and it dwarfs model choice. The round cap, the
stages each review pass runs at, and whether leaves may escalate to dynamic Workflows are all
inline constants.

Both are the same defect: **operational policy is embedded in behavior-shaping skill text**,
where it cannot be changed without editing tuned content.

## Goal

Introduce a single configuration surface for operational policy, remove every concrete model
name from live skill text, and set defaults that use no Fable.

**Bounding principle, load-bearing for this whole design:**

> **Config controls how much work runs, never how the work is judged.**

Volume, model tier, and which stages run are configurable. Judgment thresholds, retry counts,
merge rules, and structural choices are not — those are tuned behavior-shaping content, and
exposing them as settings would let them be silently misconfigured. Anything not listed in
§ "The configuration surface" stays inline by design, not by omission.

## Non-goals

- Reverting the 2026-06-10 swap as such. Defaults land on the pre-swap tiering because that is
  the correct Fable-free tiering, not because the swap is being undone. Fable remains fully
  supported as a configured value.
- Exposing every hardcoded constant. Explicitly rejected: the reviewer/fixer crash retry-once
  count, the high-escalation-rate threshold ("more than half of findings" at round 1), the
  4-item decision-question cap at the advisor gate, the number of SDD reviewers per task, and
  the advisor's de-dup normalization rules.
- Any change to agent frontmatter. All four agents keep `model: inherit`; the model always
  arrives via the Task tool's `model` parameter, which overrides frontmatter.
- Any change to historical specs. They record what was true when written.

## The configuration surface

### File format

A markdown file with two `##` sections and one table each. Markdown (not JSON/TOML) because
every consumer of this file is an LLM reading it as text, and because it is the format the rest
of this repo's configuration-shaped content already uses.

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

Evaluated **once per orchestration** and cached for the run — not once per dispatch:

1. `~/.claude/spandapowers.md` — user override, optional, **partial**: it need only contain the
   rows it changes, and may omit either section entirely.
2. `<plugin-root>/config/spandapowers.md` — shipped defaults.
3. The inline default named at the dispatch site — last resort, used only if both files are
   missing or unreadable. Warn once per run, then proceed.

Plugin root is derivable without an environment variable: skills are handed their base directory
at invocation (`.../skills/<skill-name>`), so plugin root is that path's grandparent.

The user-level file is the load-bearing half. Skills execute from a **versioned snapshot** under
`~/.claude/plugins/cache/spandapowers/spandapowers/<version>/`, so a change to the in-plugin file
requires editing this repo and re-snapshotting via `scripts/bump-version.sh`. The user file is
read live and survives version bumps.

### Fallback granularity

Fallback is **per row**, not per file. A malformed or missing row falls back to the next layer
for that row alone; the rest of the file is still honored. A row whose value is unparseable is
treated as absent.

### Validation

Values are not validated against an enum. An unknown model slug surfaces as a loud Task-tool
`InputValidationError` **before any agent spawns** — the same fail-loudly behavior the 2026-06-10
spec verified for `fable` on Claude Code 2.1.153. No defensive machinery; this is documented in
`config/spandapowers.md` itself.

`burndown.rounds` is the one exception, because a bad value there is silently destructive rather
than loud: it must be an integer ≥ 1. A non-integer or ≤ 0 value falls back to the shipped
default with a one-line warning.

## Section 1 — Models

### Role table

Seven roles, one per distinct dispatch kind. The granularity is chosen so the **high-volume**
roles can be turned down independently of the **high-judgment** ones — `reviewer-a`,
`reviewer-b`, and `fixer` fire once per burndown round at each of three stages, while
`research-delegate` fires rarely.

| role | default | dispatch sites | volume |
|---|---|---|---|
| `reviewer-a` | `opus` | burndown reviewer #1 (step A, and the inventory pass); escalation-panel slot A in `code-reviewer.md` and SDD final review | 1/round × stages |
| `reviewer-b` | `sonnet` | burndown reviewer #2 (same sites); escalation-panel slot B | 1/round × stages |
| `fixer` | `opus` | burndown step F | 1/round × stages |
| `implementer` | `opus` | SDD implementer | 1/task |
| `task-reviewer` | `opus` | SDD spec-compliance reviewer, code-quality reviewer, final whole-implementation reviewer | 2/task + 1/run |
| `research-delegate` | `opus` | `delegating-research-spikes` delegate | rare |
| `advisor` | `opus` | `product-advisor` agent, both depths | 3/run |

Defaults are the pre-swap tiering — `opus` where the best model is wanted, `sonnet` as the
diversity second. No default uses Fable.

### Two deliberate consequences

**`advisor` collapses to a single role.** Today the mapping is `fable` at light (spec/plan) and
`opus` at deep (impl/standalone) — the *better* model on the *lighter* pass. That inversion is
deliberate in the 2026-07-24 advisor spec on a cost rationale ("redirect is cheap" / "paid once
per run"), but it does not survive a tier shift coherently: shifting down would put the deep
whole-codebase synthesis pass on `sonnet`, contradicting that same spec's "the model best suited
to high-judgment synthesis". One role, defaulting to `opus`, resolves this. **Depth is
unchanged** — it remains stage-driven exactly as specified today (`light` at spec/plan, `deep` at
impl/standalone), and `skills/product-advisor/SKILL.md` remains the single source of truth for
depth. Only the model becomes configurable.

**`fixer` becomes tunable.** It is currently hard-locked: "not a tunable parameter — no code path
may set it to anything other than `fable`". The stated justification for that lock was "call-site
traceability and minimal diff" — not a behavioral guarantee — so config-tunability breaks nothing
it was protecting. Consequently the `fixer_model` **input parameter is removed entirely** from
`burndown-reviews` and from all three call sites. The fixer model comes from config; two channels
for one value is how they drift.

## Section 2 — Limits

### `burndown.rounds` (default `7`)

Replaces the inline round cap in `skills/burndown-reviews/SKILL.md`. Everything currently written
in terms of the literals `7` and `8` generalizes to `rounds` and `rounds + 1`.

This extends a discipline the skill already half-enforces — it explicitly warns "Do NOT hardcode
`r8` for post-extension inventory passes" and "Do NOT hardcode '7 rounds' — the message must match
the run's actual round count". The remaining literals are the ones that escaped that rule.

The existing **"run more rounds"** voice tunable is unaffected: it still restarts the inner loop
for a user-specified count with sequential numbering. It overrides `burndown.rounds` for that
extension, as explicit user intent always does.

### `burndown.stages` and `advisor.stages` (default `spec,plan,impl`)

Comma-separated subset of `spec,plan,impl`. An empty value disables that pass entirely. A stage
not listed means the parent skill skips that pass with a one-line notice, exactly as it does today
under `burndown_skip` / `advisor_skip`.

**Interaction rule with the existing per-run skip flags — explicit user intent wins in both
directions:**

| | config lists the stage | config omits the stage |
|---|---|---|
| user says nothing | pass runs | pass skipped |
| user says "skip the burndown" | pass skipped | pass skipped |
| user says "run the burndown on this" | pass runs | **pass runs** |

Config is the persistent default; a conversational instruction overrides it either way. This is
the repo's own stated instruction priority (`using-superpowers` § "Instruction Priority": user
instructions outrank skill content) applied to configuration. The existing conservative-default
detection discipline for the skip flags is unchanged — ambiguous intent is not a skip.

**Where the gate lives.** Responsibility splits cleanly and identically for both passes:

- The **parent skill** owns *user intent*, exactly as it does today. Its existing skip detection
  is widened from a boolean to a three-valued `user_intent` — `skip` | `force` | `none` — and
  passed to the invoked skill. `force` is set only on an explicit affirmative instruction; the
  conservative default for ambiguous intent remains `none`.
- The **invoked skill** (`burndown-reviews`, `product-advisor`) owns the *config gate*. It
  receives `stage` and `user_intent` and resolves the table above: `skip` → return immediately;
  `force` → run; `none` → run iff `stage` is listed in its `*.stages` value.

This puts the gate at one site per pass rather than three, and keeps each skill's stage policy in
the file that already owns it. A config-gated no-op returns a one-line "skipped by config"
notice so the parent's reporting contract is still satisfied.

**Carve-out:** the `standalone` stage — the `/product-advisor` slash command and direct user
invocation — **ignores `advisor.stages` entirely**. Invoking it *is* the explicit request, and by
the rule above explicit intent wins. `advisor.stages` only governs the three checkpoint-driven
passes.

### `workflow_escalation` (default `enabled`)

When `disabled`, escalation sites never take the dynamic-Workflow branch. They fall through to the
remedies already documented alongside each one — provide more context and re-dispatch, break the
task into smaller pieces, or escalate to the human. **No new fallback logic is introduced**; every
one of those paths exists today as the pre-escalation default. `escalating-to-workflows` gains one
line stating that the whole skill is inert when this is `disabled`.

## Invariants that must be re-expressed

Four invariants are currently phrased in terms of Fable specifically and stop being well-formed
once the model is configurable.

### I1 — Reviewer diversity

`reviewer-a` and `reviewer-b` MUST resolve to different models. Cross-model review diversity is
the entire reason the pair exists.

The existing carve-out prose in step A ("**Deliberate carve-out — do not 'consistency-fix'**") is
rewritten from model names to role names: the pairing is intentional cross-*model* diversity
between two distinct roles; do not collapse it to one.

**If a user override collapses them,** the orchestrator emits a one-line warning at dispatch and
**proceeds as configured**. It does not silently substitute a different model — the user is in
control, and a silent override would be a worse failure than a degraded pair.

The parenthetical about the escalated review panels being a separate gated carve-out is
load-bearing and is preserved, restated in role terms.

### I2 — The "no more capable model" claim

`skills/subagent-driven-development/SKILL.md` currently asserts:

- "there is no more capable model than Fable, so the lever is multi-agent decomposition"
- "the lever is not a bigger model (there isn't one)"

Both claims stop being true by construction once the model is configurable. They are rewritten to
preserve the behavioral push without the factual dependency:

- "the lever is not swapping in a bigger model — it is escalating that leaf to a dynamic Workflow"
- the "(there isn't one)" parenthetical is dropped

This is tuned behavior-shaping content, so the edit is deliberately minimal: **the imperative
survives verbatim; only its justification clause changes.** The § "Model Selection" heading and
its "no per-task model selection" claim are also rewritten — per-task selection remains
unsupported, but the models now come from config roles rather than a hardcoded name.

### I3 — The Claude Code ≥ 2.1.170 floor

Currently stated unconditionally in burndown step A, because `fable` was hardcoded there. It is
no longer a property of the burndown skill — it is a property of the *value* `fable`. It moves
into `config/spandapowers.md`, next to the model table, restated conditionally: configuring
`fable` for any role requires Claude Code ≥ 2.1.170 (verified floor); on builds without `fable`
support the dispatch fails loudly at validation rather than silently downgrading.

### I4 — Unknown slugs

Covered in § "Validation" above. Documented in the config file; no defensive code path.

## Changes (live content only)

Line numbers are pre-edit and will shift during implementation.

### New: `config/spandapowers.md`

The two tables from § "The configuration surface", plus: the resolution order, the per-row
fallback rule, the `burndown.rounds` ≥ 1 constraint, the I1 diversity invariant, the I3 Fable
version floor, and the I4 no-validation note. This file is the single source of truth for
operational policy and is written to be read directly by a user.

### `skills/burndown-reviews/SKILL.md`

The bulk of the change.

- **Frontmatter description:** "Drives Fable + Opus reviewers concurrently" → role-based wording
  that names no model.
- **§ Inputs:** delete the `fixer_model` bullet entirely (line 21); add a `user_intent` input
  (`skip` | `force` | `none`) per § "Where the gate lives". Add a short § "Configuration" noting
  that `reviewer-a`, `reviewer-b`, `fixer`, `burndown.rounds`, and `burndown.stages` resolve from
  `config/spandapowers.md` per the resolution order, once per run.
- **§ Loop execution, before the loop:** resolve the `burndown.stages` gate against `stage` and
  `user_intent`; on a config-gated skip, return the one-line notice without dispatching.
- **§ Spec, authority paragraph** (line 28): repoint from the 2026-06-10 Fable-swap spec to this
  spec. The paragraph's function is unchanged — this skill file remains authoritative for model
  selection over the 2026-05-04 burndown spec's pseudocode, dispatch table, and its user-voice
  fixer-override feature.
- **Loop initialization** (line 39): `fixer_model_for_stage = fable   # fixed for all stages; not
  tunable` → resolve from config, with the comment updated to match.
- **Loop bound** (line 42): "For each round 1 through 7" → `1 through burndown.rounds`.
- **Step A** (line 46): `model="fable"` / `model="opus"` → the resolved `reviewer-a` /
  `reviewer-b` models. Finding-ID stamps `fable-r{round}-{n}` / `opus-r{round}-{n}` →
  `a-r{round}-{n}` / `b-r{round}-{n}`. Carve-out prose rewritten per I1.
- **Step A version-floor note** (line 48): removed here; relocated to `config/spandapowers.md`
  per I3.
- **Step F** (line 64): "`model=fixer_model_for_stage` (always `fable`)" → "(resolved from
  config)".
- **Round-number generalization** — seven sites where the literals `7` / `8` are inline:
  line 42 (loop bound, above), line 71 ("round 8 still runs" on fatal abort), line 75
  (non-progress short-circuit, "round 8 still runs"), line 77 ("After the loop (round 8 —
  inventory pass)"), line 79 (`fable-r8-{n}` / `opus-r8-{n}` initial-inventory stamps), line 84
  ("8 for the initial inventory"), line 104 (trajectory report: "Round-8 inventory rows",
  "round 8 doesn't judge or fix"). All become `burndown.rounds + 1`. The adjacent
  "Do NOT hardcode" warnings at lines 79 and 84 are retained and extended to cover the configured
  cap.
- **Round-8 merge variables** (line 80): `final_fable + final_opus` → `final_reviewer_a +
  final_reviewer_b`. This removes the same-name/different-referent collision the Fable swap
  introduced against the 2026-05-04 spec's pseudocode (where `final_opus` denotes the *first*
  reviewer), which that spec had to paper over with a correspondence map. New map, spec-side
  only: 2026-05-04 `final_opus` → `final_reviewer_a`; 2026-05-04 `final_sonnet` →
  `final_reviewer_b`.

### Burndown call sites (three files)

`skills/brainstorming/SKILL.md` (checklist step 8.3, line 53),
`skills/writing-plans/SKILL.md` (line 153),
`skills/subagent-driven-development/SKILL.md` (line 290):

- Drop the `fixer_model=fable` argument from the invocation.
- Widen the existing skip detection from a boolean `burndown_skip` / `advisor_skip` to the
  three-valued `user_intent` (`skip` | `force` | `none`) and pass it to the invoked skill. The
  conservative default is unchanged: ambiguous intent resolves to `none`, not `skip`. The stage
  gate itself is **not** added here — it lives in the invoked skill per § "Where the gate lives".

### `skills/subagent-driven-development/SKILL.md`

- **§ Model Selection** (line 109): "All SDD subagents run **Fable**" → the implementer resolves
  `implementer`; the spec-compliance, code-quality, and final reviewers resolve `task-reviewer`.
  "There is no cheaper/faster tier and no per-task model selection" → per-task selection remains
  unsupported; wording updated to reference config roles.
- **Line 105:** drop the "(there isn't one)" parenthetical per I2.
- **BLOCKED handling** (lines 124–125): "re-dispatch (still Fable)" → "(same model)";
  "there is no more capable model than Fable" → rewritten per I2.
- **Final-review escalation panel** (line 278): "**Fable + Opus** — review-diversity carve-out"
  → the `reviewer-a` + `reviewer-b` roles. Gated on `workflow_escalation`.

### `skills/requesting-code-review/code-reviewer.md`

- **Escalation panel** (line 114): "**Fable + Opus** — a deliberate review-diversity carve-out,
  the only non-Fable model permitted here" → the `reviewer-a` + `reviewer-b` roles, with the
  carve-out restated in role terms. Gated on `workflow_escalation`.

### `skills/delegating-research-spikes/`

- `SKILL.md` (line 54): "Dispatch the delegate on model **fable**" → the resolved
  `research-delegate` model.
- `delegate-prompt.md` (line 27): "**You run on model `fable`.**" → a model-agnostic statement of
  the delegate's runtime. The adjacent Dynamic-Workflow opt-in bullet gains the
  `workflow_escalation` gate.

### `skills/product-advisor/SKILL.md`

- **Frontmatter description:** drop "(Fable+light at spec/plan, Opus+deep at impl)" and the
  standalone "(Opus)"; describe depth only.
- **Dispatch mapping** (lines 98–100): both branches resolve the `advisor` role for the model;
  the stage → **depth** mapping is unchanged and remains the single source of truth.
- **Before step 1 (Announce):** resolve the `advisor.stages` gate against `stage` and
  `user_intent` per § "Where the gate lives", with the `standalone` carve-out — `stage=standalone`
  bypasses the gate unconditionally. On a config-gated skip, return the one-line notice without
  reading the backlog or dispatching.

### `skills/escalating-to-workflows/SKILL.md`

- One line: the skill is inert when `workflow_escalation` is `disabled`; escalation sites fall
  through to their documented non-Workflow remedies.

### `agents/` (three descriptions)

`burndown-reviewer.md`, `burndown-fixer.md`, `product-advisor.md`: rewrite the `description`
frontmatter to name roles rather than models. `model: inherit` is unchanged in all three (and in
`code-reviewer.md`, which needs no edit).

### `tests/burndown-reviews/MANUAL-VERIFICATION.md`

- Test prompt (line 14): drop `fixer_model=fable` from the invocation.
- Add a config-resolution verification case: set a user-level `~/.claude/spandapowers.md`
  overriding `burndown.rounds`, confirm the loop honors it and the trajectory report's round
  count matches.

### `RELEASE-NOTES.md` and version

Add an entry describing the configuration surface and the Fable-free defaults, and note the
breaking change: the `fixer_model` parameter no longer exists. Bump the version so the plugin
snapshot cache picks up `config/spandapowers.md`.

## Out of scope

- **Historical specs stay unmodified.** `2026-06-10-fable-model-swap-design.md`,
  `2026-07-24-product-advisor-design.md`, and `2026-05-04-burndown-reviews-design.md` record what
  was true when written. Where the burndown skill's authority note must trump the 2026-05-04
  spec, it is repointed at this spec instead of the Fable-swap spec.
- **No `model: inherit` changes.** See § Non-goals.
- **No new harness support and no third-party dependencies.** The config file is plain markdown
  read by the agent; nothing is added to `package.json`.

## Verification

- `grep -rni fable skills/ agents/ commands/ tests/` returns **nothing**. The only surviving live
  mention of Fable in the repo is the I3 version-floor note in `config/spandapowers.md`; all
  others are historical `docs/`.
- `grep -rn 'fixer_model' skills/ tests/` returns nothing.
- No live skill file names a concrete model slug outside `config/spandapowers.md`.
- The `burndown-reviews` manual verification passes, including the new round-count override case.
- Round-count generalization: no literal `7`-round or `8`-round reference survives in
  `skills/burndown-reviews/SKILL.md` outside the shipped default in `config/spandapowers.md`.
