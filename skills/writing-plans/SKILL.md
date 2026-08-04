---
name: writing-plans
description: Use when you have a spec or requirements for a multi-step task, before touching code
---

# Writing Plans

## Overview

Write comprehensive implementation plans assuming the engineer has zero context for our codebase and questionable taste. Document everything they need to know: which files to touch for each task, code, testing, docs they might need to check, how to test it. Give them the whole plan as bite-sized tasks. DRY. YAGNI. TDD. Frequent commits.

Assume they are a skilled developer, but know almost nothing about our toolset or problem domain. Assume they don't know good test design very well.

**Announce at start:** "I'm using the writing-plans skill to create the implementation plan."

**Context:** This should be run in a dedicated worktree (created by brainstorming skill).

**Save plans to:** `docs/superpowers/plans/YYYY-MM-DD-<feature-name>.md`
- (User preferences for plan location override this default)
- After saving, invoke the `backlog` skill in `register` mode for that path, passing **the spec you wrote this plan from** as `predecessor path` and **`resolved_config`** (the same value you already forward to every config-consuming dispatch; `register` reads `backlog_registration` from it and must never re-resolve it). The predecessor input is what stops the supersession prompt misfiring on the spec → plan chain, which is a continuation and not a replacement. The index line is committed at the Execution Handoff (below) — writing-plans creates no plan-save commit. Zero dispatch: `register` is host file editing, not a `Task` call.

**Run-start config resolution (precondition).** This skill is the top-level entry for its stage, so it owns *resolution*. Before any dispatch:

1. Resolve both config sections across all three layers in precedence order **user > project > shipped** — `~/.claude/spandapowers.md`, then `<repo>/.spandapowers/config.md`, then `<plugin-root>/config/spandapowers.md`. Locate `<plugin-root>` in this order: **(a)** the **grandparent of this skill's own base directory**, when the harness states that directory at invocation (the Claude Code mechanism, confirmed in `docs/superpowers/plans/2026-07-27-environment-findings.md`); **(b)** when the harness states no base directory, resolve **`../../config/spandapowers.md` relative to the skill file's own directory** — a skill lives at `<plugin-root>/skills/<name>/SKILL.md`, so the plugin root is exactly two directories above it, and the config file is `config/spandapowers.md` beneath that root — because this plugin ships to harnesses that do not announce one, and config is a hard dependency on all of them; **(c)** only when both fail, apply the failure rule that follows. There is no environment variable to read for it, and a **guessed absolute path** is never an acceptable substitute — (b) is a relative resolution from a known anchor, not a guess. Fallback is per row. If the **shipped** file cannot be read by either (a) or (b), fail loudly naming the expected path and dispatch nothing. **A row that is present but unparseable in the *shipped* file is equally fatal — fail loudly naming the key and the file, and dispatch nothing.** It is not a fallback: there is no layer beneath it to fall back to.
2. **Warn on every fallback, in the optional layers.** A row that is present but unparseable in the user or project file emits one line naming the key and its originating file — `<file>: <key> = "<value>" is unparseable, falling back` — and then falls back to the next layer. A *missing* row does **not** warn: absence from a partial file is normal. This is the same warning `/spandapowers:config` replays, and its text must match that command's.
3. Hold the result as `resolved_config` for the whole run. Nothing re-reads the files mid-run.
4. **Compare the resolved `reviewer-a` and `reviewer-b`. If they are equal, emit one warning:** `reviewer-a and reviewer-b both resolve to <model> — cross-model review diversity is disabled. Proceeding as configured.` This step is the **only** site that check lives at.
5. Forward `resolved_config` to every skill you dispatch that consumes a config key — `burndown-reviews`, `product-advisor`, `delegating-research-spikes`, `backlog`. Dispatches that consume no key get nothing.

**Burndown intent detection (precondition).** Before starting plan-writing, determine the user's intent for the burndown review this run: `skip` on a clear skip intent (e.g. "skip the burndown for this one"); `force` **only** on an explicit affirmative instruction (e.g. "run the burndown on this"); otherwise `unset`. Treat ambiguous intent ("maybe skip it") as `unset` — the conservative default is not a skip. Pass the value as `burndown_intent`. (Same wording is used in brainstorming and subagent-driven-development to keep the contract consistent across all three parent skills.)

**Product-advisor intent detection (precondition).** Independently of `burndown_intent`, determine the user's intent for the product advisor this run: `skip` on a clear skip intent (e.g. "skip the product advisor", "no product ideas this run"); `force` **only** on an explicit affirmative instruction (e.g. "run the product advisor on this"); otherwise `unset`. Same detection discipline as `burndown_intent` (ambiguous = `unset`, never a skip). Pass the value as `advisor_intent`; the two flags are independent.

**Promoted-now launch check (run start, precondition).** At the start of this run, read `docs/superpowers/product-backlog.md` for `promoted-now` items (not relevance-filtered). If any exist, offer to launch one now in a **single conversational message** (one decision, not an item walk): up to 3 items (oldest by origin date), each with a one-to-two-line explainer (what it is, why it was promoted, when), numbered `1..N`, with "continue with the original request" as the last numbered option and the **stated default**. A bare digit answers; a reply aimed at the offer but unreadable as a pick resolves to the default; a reply aimed at the agent is handled first and the offer re-made. On a pick, invoke `brainstorming` for that item as the top-level cycle, passing its `PB-NNNN` **and** capturing *this* run's own original invocation (skill + one-line topic — writing-plans plus the plan request) to pass as the `deferred-request` — so launching a promoted item never silently drops the user's original planning request. On the continue option, proceed with plan-writing. This check is INDEPENDENT of `advisor_intent` — it is user-invited follow-through on a prior "brainstorm now" decision, not an advisory prompt.

**Top-level detection.** The check fires ONLY on a user-initiated top-level run. SKIP it entirely when any of the three suppression signals (passed as invocation parameters) is present: (a) this skill was invoked as a downstream transition/sub-step of another Superpowers skill (the common case: brainstorming→writing-plans at its terminal step); (b) the run carries a `Promoted-from: PB-NNNN` (recursion carve-out — effectively inert here, since the launch offer always invokes `brainstorming` and writing-plans is never promoted-launched; honor it defensively); (c) the run carries a one-shot `resume-skip` marker (set when the resume path re-invokes writing-plans as the captured original skill — skip the check once). The operative guards for writing-plans are (a) and (c). See the self-actuating-backlog spec § "When the launch check runs (top-level detection)" in `docs/superpowers/specs/2026-07-24-self-actuating-backlog-design.md`.

## Scope Check

If the spec covers multiple independent subsystems, it should have been broken into sub-project specs during brainstorming. If it wasn't, suggest breaking this into separate plans — one per subsystem. Each plan should produce working, testable software on its own.

## File Structure

Before defining tasks, map out which files will be created or modified and what each one is responsible for. This is where decomposition decisions get locked in.

- Design units with clear boundaries and well-defined interfaces. Each file should have one clear responsibility.
- You reason best about code you can hold in context at once, and your edits are more reliable when files are focused. Prefer smaller, focused files over large ones that do too much.
- Files that change together should live together. Split by responsibility, not by technical layer.
- In existing codebases, follow established patterns. If the codebase uses large files, don't unilaterally restructure - but if a file you're modifying has grown unwieldy, including a split in the plan is reasonable.

This structure informs the task decomposition. Each task should produce self-contained changes that make sense independently.

## Bite-Sized Task Granularity

**Each step is one action (2-5 minutes):**
- "Write the failing test" - step
- "Run it to make sure it fails" - step
- "Implement the minimal code to make the test pass" - step
- "Run the tests and make sure they pass" - step
- "Commit" - step

## Plan Document Header

**Every plan MUST start with this header:**

```markdown
# [Feature Name] Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use spandapowers:subagent-driven-development (recommended) or spandapowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** [One sentence describing what this builds]

**Architecture:** [2-3 sentences about approach]

**Tech Stack:** [Key technologies/libraries]

---
```

**Branch names:** never write a concrete branch name into this document
unless its ref already exists. Claim it now (create the ref via the
environment's branch-naming convention, or `git branch <name>` — never
`-f`, never a checkout), or refer to "the work branch" without naming it.

## Task Structure

````markdown
### Task N: [Component Name]

**Files:**
- Create: `exact/path/to/file.py`
- Modify: `exact/path/to/existing.py:123-145`
- Test: `tests/exact/path/to/test.py`

- [ ] **Step 1: Write the failing test**

```python
def test_specific_behavior():
    result = function(input)
    assert result == expected
```

- [ ] **Step 2: Run test to verify it fails**

Run: `pytest tests/path/test.py::test_name -v`
Expected: FAIL with "function not defined"

- [ ] **Step 3: Write minimal implementation**

```python
def function(input):
    return expected
```

- [ ] **Step 4: Run test to verify it passes**

Run: `pytest tests/path/test.py::test_name -v`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add tests/path/test.py src/path/file.py
git commit -m "feat: add specific feature"
```
````

## No Placeholders

Every step must contain the actual content an engineer needs. These are **plan failures** — never write them:
- "TBD", "TODO", "implement later", "fill in details"
- "Add appropriate error handling" / "add validation" / "handle edge cases"
- "Write tests for the above" (without actual test code)
- "Similar to Task N" (repeat the code — the engineer may be reading tasks out of order)
- Steps that describe what to do without showing how (code blocks required for code steps)
- References to types, functions, or methods not defined in any task

## Remember
- Exact file paths always
- Complete code in every step — if a step changes code, show the code
- Exact commands with expected output
- DRY, YAGNI, TDD, frequent commits

## Self-Review

After writing the complete plan, look at the spec with fresh eyes and check the plan against it. This is a checklist you run yourself — not a subagent dispatch.

**1. Spec coverage:** Skim each section/requirement in the spec. Can you point to a task that implements it? List any gaps.

**2. Placeholder scan:** Search your plan for red flags — any of the patterns from the "No Placeholders" section above. Fix them.

**3. Type consistency:** Do the types, method signatures, and property names you used in later tasks match what you defined in earlier tasks? A function called `clearLayers()` in Task 3 but `clearFullLayers()` in Task 7 is a bug.

If you find issues, fix them inline. No need to re-review — just fix and move on. If you find a spec requirement with no task, add the task.

## Burndown Review Pass

After the inline self-review passes, and before the Execution Handoff:

If `burndown_intent == skip` (re-check intent here; last-write wins): skip this section.

Otherwise: invoke the `burndown-reviews` skill with `stage=plan`, `artifact_path=<plan file path>`, `predecessor=<spec file path>`, `burndown_intent=<the detected intent>`, and `resolved_config`. Wait for the loop to terminate. The trajectory report is shown to the user as part of its return.

## Product Advisory Pass

After the Burndown Review Pass and before the Execution Handoff:

If `advisor_intent == skip` (re-check intent here; last-write wins): skip this section.

Otherwise: invoke the `product-advisor` skill with `stage=plan`, `artifact_path=<plan file path>`, `backlog_path=docs/superpowers/product-backlog.md`, `origin_ref=<plan name>`, `advisor_intent=<the detected intent>`, and `resolved_config`. It returns product suggestions (or "no suggestions") plus an eligibility list (prompt bucket + mention bucket). writing-plans has **no separate plan-review gate** — its natural pre-execution pause is the Execution Handoff ("Which approach?"). Hold the eligibility list for that Handoff: it drives one decision question per eligible (prompt-bucket) item per the self-actuating-backlog spec § "The decision question sets", and mentions the mention-bucket items without prompting. This exchange *is* the plan's advisory gate — do not add a second pause.

Each eligible item's choice is applied **immediately, as the walk reaches it** — the transition and any fold-in edit land before the next item is presented (per the conversational decision contract in the Execution Handoff section below). The FULL decision-outcome set (authoritative table: the self-actuating-backlog spec § "The decision question sets"): fold-in → `status → done` (`resolution: folded into <plan>`) and apply the fold-in edit to the plan; keep-open → `decision → kept-open · <date>` (stays `open`); own-brainstorm → `decision → promoted-now · <date>` ("now") or `promoted · <date>` ("later"), stays `open`; dismiss → `status → wontfix` (`resolution:` the user's reason); defer/undecided ("Ask me later", or a reply that engages the item but is non-committal or unreadable as a choice; "defer the rest" defers every remaining item) → no-op, the item's existing `decision:` value is unchanged. Then, only if `docs/superpowers/product-backlog.md` exists and is dirty — whether from an advisor append *or* from your own status transitions just above (a `wontfix`/`done` change on a resurfaced idea dirties the file even when nothing new was appended) — stage and commit it, with any accepted fold-in plan edits, or on its own. On any of **three** cases nothing was written to the backlog, so skip the **backlog** commit: a `No suggestions.` run; an intent skip (`advisor_intent == skip`); or a **config-gated skip**, where the invoked skill returned its "skipped by config" notice because the stage is not in `advisor.stages`. All of this happens before dispatching the execution skill. **The plan file and its `doc-index.md` line are committed here too, and that commit is unconditional with respect to the three omit conditions above.** `writing-plans` has no other commit site — its "Step 5: Commit" is part of the plan *template*, an instruction to whoever later executes the plan — so an index line appended at plan-save would otherwise sit uncommitted with no named owner, on the commonest path of all (a `No suggestions.` advisor run). Stage and commit whenever **any** of the plan file, `docs/superpowers/doc-index.md`, or `docs/superpowers/product-backlog.md` is dirty, folding the backlog in only if it too is dirty. Finally, report the advisor's result line to the user with the fold-in count filled in — `product-advisor: plan, {n} new, {m} resurfaced, {k} folded in` — using the `{n}`/`{m}` the skill returned and the `{k}` you resolved at the Handoff (this completes the skill's step-7 reporting contract, which leaves `{k}` to the parent). On a config-gated skip, report the invoked skill's "skipped by config" notice **verbatim, in place of the counted result line** — invent no counts, drive no gate questions, attempt no backlog commit.

## Execution Handoff

After saving the plan, offer execution choice. Report the plan path as a real absolute path so the user can open it directly: take the plan's repo-relative path and prefix it with the repository root, evaluating `git rev-parse --show-toplevel` and inserting its resolved output (e.g. `/Users/you/src/project/docs/superpowers/plans/2026-01-01-feature.md`). The displayed message must contain the fully-expanded path — never an unexpanded `$(...)`.

If the Product Advisory Pass returned an eligibility list, drive the decisions as part of *this* Handoff — before the execution-choice question — rather than adding a separate prompt: one conversational decision per eligible (prompt-bucket) item per the self-actuating-backlog spec § "The decision question sets" (option set by `scope-hint`; the walk is uncapped — every eligible item is prompted, oldest-first), with mention-bucket items mentioned, not prompted. Each choice's transition (the decision-outcome set in the Product Advisory Pass section above) and any fold-in edits to the plan are applied **immediately, as the walk reaches that item** — never batched to the end — all before dispatching the execution skill. The walk follows the contract below. This exchange is the plan-stage advisory gate. **Omit the decision questions, the transitions and the fold-in edits** on any of three: a `No suggestions.` run, an intent skip (`advisor_intent == skip`), or a config-gated skip where the invoked skill returned its "skipped by config" notice. **The commit is not one of the things omitted.** Whatever the advisor did or did not return, stage and commit here whenever **any** of the plan file, `docs/superpowers/doc-index.md`, or `docs/superpowers/product-backlog.md` is dirty — folding the backlog in only if it too is dirty — before dispatching the execution skill.

**The conversational decision contract** (verbatim copy; canonical source:
`docs/superpowers/specs/2026-08-03-conversational-decision-prompts-design.md`
§ The contract — keep every copy of this block identical):

Decisions are chat prose, one item per message — never a picker widget. Each
decision message contains, in order:

1. **Explainer** — what the item is, in enough prose to decide from cold (a
   backlog item: its `value` case in brief and its `suggestion`; an
   escalation: the evidence and the relevant positions or constraints). Never
   just the summary line.
2. **What changed since filing** (resurfaced items only) — age, derived from
   the entry's `origin:` date plus any later observation dates it carries,
   and anything in the current artifact that bears on it. No resurface count
   — none is persisted.
3. **Numbered options** — every choice numbered `1.`, `2.`, …; a bare digit
   is a complete answer; numbering restarts at 1 in each message. Each option
   carries its pro AND its con — the trade-off stays visible, not
   pre-resolved.
4. **Deferral as a numbered option** — where deferral is a legitimate
   outcome it is an option in its own right with a stated rationale, never
   the residual. The `fold-in` set is five options: `1.` fold in now, `2.`
   give it its own brainstorm, `3.` keep open, `4.` dismiss, `5.` ask me
   later.
5. **Recommendation with reasoning** — the reasoning is mandatory; a bare
   "I recommend 2" is non-compliant.
6. **Fold-in caution** — whenever a fold-in is on the table, flag that
   fold-in is the only outcome that edits the artifact mid-run, so a hasty
   yes is the expensive mistake.

At a spec/plan gate, mention-bucket items (resurfaced
`kept-open`/`promoted`/`promoted-now`) get one non-decision line — naturally
in the walk opener, or as a standalone message when the prompt bucket is
empty — and never a walk slot. (The standalone sweep's pass-2 revisit is the
deliberate exception: there these same statuses are re-prompted as ordinary
walk items.)

Answer semantics: a bare digit or clear paraphrase selects. On an item walk,
a reply that engages the item but is non-committal or unreadable as a choice
= defer — the item's existing `decision:` value is untouched; say so in one
line, state-neutrally ("ambiguous — leaving PB-NNNN's decision unchanged"),
and move on. On a blocking question (a clarifying question, a spike
escalation), re-ask — never silently defer. At a promoted-now launch offer,
a reply aimed at the offer but unreadable as a pick resolves to the offer's
stated default ("continue with the original request"). "Defer the rest" /
"skip the rest" defers all remaining items and ends the walk (at the
standalone sweep: the current pass only — the pass-2 revisit offer is still
made; escalation batches have no exit ramp). A reply that is not an answer
at all — a new request or a question aimed at the agent — takes precedence
over both defer and any stated default: handle it, then offer to resume;
unreached items keep their existing `decision:` value.

Walk mechanics: walks are uncapped — all eligible items, oldest-first at
gates (origin-date order, `confidence` high → med → low as the same-date
tiebreak), backlog order at the sweep. Open with the count and the exit ramp
("6 items eligible — say 'defer the rest' at any point"), restated roughly
every 3 items. Apply each answer immediately — the status/decision
transition and any fold-in edit land before the next item is presented; the
backlog commit still happens once, after the walk. If a fold-in edit
conflicts or cannot be applied, report it and leave the item `open` with its
existing `decision:` value untouched (writing no `decision:` line onto a
legacy entry that has none) — status must never claim an edit that didn't
land.

**"Plan complete and saved to `<absolute-path>`. Two execution options:**

**1. Subagent-Driven (recommended)** - I dispatch a fresh subagent per task, review between tasks, fast iteration

**2. Inline Execution** - Execute tasks in this session using executing-plans, batch execution with checkpoints

**Which approach?"**

**Before dispatching either execution skill, emit the run-close spend report** — § "Run-Close
Spend Report" below. It closes *this* run, and the dispatch below begins the next one: hand off
first and this run's figures are gone. Do not treat the Handoff as complete until the report is
out.

**If Subagent-Driven chosen:**
- **First, if you have not already: emit the run-close spend report (§ below).** Then dispatch.
- **REQUIRED SUB-SKILL:** Use spandapowers:subagent-driven-development
- Mark the invocation as a **downstream pipeline transition** (suppression signal (a), passed as an invocation parameter) so SDD's run-start `promoted-now` launch check is suppressed — per the self-actuating-backlog spec § "When the launch check runs (top-level detection)". (Dispatching executing-plans needs no marker — it has no launch check.)
- Fresh subagent per task + two-stage review

**If Inline Execution chosen:**
- **First, if you have not already: emit the run-close spend report (§ below).** Then dispatch.
- **REQUIRED SUB-SKILL:** Use spandapowers:executing-plans
- Batch execution with checkpoints for review

## Run-Close Spend Report

Emit this at the close of *this* run — after the Execution Handoff exchange resolves, and before
dispatching the chosen execution skill, which begins its own run.

**Run-close spend report.** At the end of the run, emit:

1. **By pass/stage** — dispatch count, wall-clock and tokens for each pass this run actually ran
   (burndown, advisor) and stage. Take the figures from each dispatch's usage block
   (`subagent_tokens`, `duration_ms`).
2. **Per-role table for the roles this skill dispatched** — `advisor`, and only that: writing-plans
   dispatches no `implementer`, no `task-reviewer` and no `research-delegate`, so those rows have
   no source here and are **omitted, not emitted empty**. The burndown's own three roles are
   **not** repeated either: they appear as a single burndown pass total pointing at the trajectory
   report's per-role table. Between them the two tables cover every role this run dispatched; no
   figure appears on both.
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
three separate runs. The cycle-level figure is available from `/spandapowers:config`, which
predicts it before the cycle starts.
