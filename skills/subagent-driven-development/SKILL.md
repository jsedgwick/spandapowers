---
name: subagent-driven-development
description: Use when executing implementation plans with independent tasks in the current session
---

# Subagent-Driven Development

Execute plan by dispatching fresh subagent per task, with two-stage review after each: spec compliance review first, then code quality review.

**Why subagents:** You delegate tasks to specialized agents with isolated context. By precisely crafting their instructions and context, you ensure they stay focused and succeed at their task. They should never inherit your session's context or history — you construct exactly what they need. This also preserves your own context for coordination work.

**Core principle:** Fresh subagent per task + two-stage review (spec then quality) = high quality, fast iteration

## When to Use

```dot
digraph when_to_use {
    "Have implementation plan?" [shape=diamond];
    "Tasks mostly independent?" [shape=diamond];
    "Stay in this session?" [shape=diamond];
    "subagent-driven-development" [shape=box];
    "executing-plans" [shape=box];
    "Manual execution or brainstorm first" [shape=box];

    "Have implementation plan?" -> "Tasks mostly independent?" [label="yes"];
    "Have implementation plan?" -> "Manual execution or brainstorm first" [label="no"];
    "Tasks mostly independent?" -> "Stay in this session?" [label="yes"];
    "Tasks mostly independent?" -> "Manual execution or brainstorm first" [label="no - tightly coupled"];
    "Stay in this session?" -> "subagent-driven-development" [label="yes"];
    "Stay in this session?" -> "executing-plans" [label="no - parallel session"];
}
```

**vs. Executing Plans (parallel session):**
- Same session (no context switch)
- Fresh subagent per task (no context pollution)
- Two-stage review after each task: spec compliance first, then code quality
- Faster iteration (no human-in-loop between tasks)

## Pre-flight

Five things must happen before any Task call is issued (i.e., before "The Process" begins):

1. **Promoted-now launch check (run start, precondition).** At the start of this run, before the other Pre-flight steps, read `docs/superpowers/product-backlog.md` for `promoted-now` items (not relevance-filtered). If any exist, offer to launch one now in a **single conversational message** (one decision, not an item walk): up to 3 items (oldest by origin date), each with a one-to-two-line explainer (what it is, why it was promoted, when), numbered `1..N`, with "continue with the original request" as the last numbered option and the **stated default**. A bare digit answers; a reply aimed at the offer but unreadable as a pick resolves to the default; a reply aimed at the agent is handled first and the offer re-made. On a pick, invoke `brainstorming` for that item as the top-level cycle, passing its `PB-NNNN` **and** capturing *this* run's own original invocation (skill + one-line topic — subagent-driven-development plus the plan the user asked to execute) to pass as the `deferred-request` — so launching a promoted item never silently drops the user's original execution request. On the continue option, proceed with the rest of the Pre-flight. This check is INDEPENDENT of `advisor_intent` — it is user-invited follow-through on a prior "brainstorm now" decision, not an advisory prompt. SDD hosts this launch check ONLY — no decision-gate runs here (impl-stage advisor items are logged `undecided` and decided at a later spec/plan run or the standalone sweep).

   **Top-level detection.** The check fires ONLY on a user-initiated top-level run. SKIP it entirely when any of the three suppression signals (passed as invocation parameters) is present: (a) this skill was invoked as a downstream transition/sub-step of another Superpowers skill (the common case: writing-plans→SDD at the Execution Handoff); (b) the run carries a `Promoted-from: PB-NNNN` (recursion carve-out — effectively inert here, since the launch offer always invokes `brainstorming` and SDD is never promoted-launched; honor it defensively); (c) the run carries a one-shot `resume-skip` marker (set when the resume path re-invokes subagent-driven-development as the captured original skill — skip the check once). The operative guards for SDD are (a) and (c). See the self-actuating-backlog spec § "When the launch check runs (top-level detection)" in `docs/superpowers/specs/2026-07-24-self-actuating-backlog-design.md`.
2. **Burndown intent detection (precondition).** Determine the user's intent for the burndown review this run: `skip` on a clear skip intent (e.g. "skip the burndown for this one"); `force` **only** on an explicit affirmative instruction (e.g. "run the burndown on this"); otherwise `unset`. Treat ambiguous intent ("maybe skip it") as `unset` — the conservative default is not a skip. Pass the value as `burndown_intent`. (Same wording is used in brainstorming and writing-plans to keep the contract consistent across all three parent skills.)
3. **Product-advisor intent detection (precondition).** Independently of `burndown_intent`, determine the user's intent for the product advisor this run: `skip` on a clear skip intent (e.g. "skip the product advisor", "no product ideas this run"); `force` **only** on an explicit affirmative instruction (e.g. "run the product advisor on this"); otherwise `unset`. Same detection discipline as `burndown_intent` (ambiguous = `unset`, never a skip). Pass the value as `advisor_intent`; the two flags are independent.
4. **Capture `diff_base` (must occur before any Task tool call is issued — including parallel-dispatch messages).** Verify the working tree is clean (`git status --porcelain` returns empty). If it is not clean:
   - Surface the issue to the user with a brief summary of what's uncommitted (`git status --short`) and prompt: "Working tree is not clean. Commit or stash before continuing? (commit / stash / abort)"
   - If the user chooses commit or stash, wait for them to do so and re-check.
   - If the user chooses abort (or declines both options), **stop SDD execution by surfacing the precondition failure to the user and exiting the skill without dispatching any tasks**. Do not silently proceed.

   Once the tree is clean, record the current `HEAD` SHA: `diff_base = $(git rev-parse HEAD)`. This SHA is passed verbatim to burndown-reviews later — by the time burndown runs, the tree will have advanced, but `diff_base` stays anchored to the pre-impl state.
5. **Run-start config resolution (precondition).** This skill is the top-level entry for its stage, so it owns *resolution*; it also reads the `implementer` and `task-reviewer` roles — and `reviewer-a`/`reviewer-b` at panel dispatch — from the value it resolves. Before any dispatch:

   1. Resolve both config sections across all three layers in precedence order **user > project > shipped** — `~/.claude/spandapowers.md`, then `<repo>/.spandapowers/config.md`, then `<plugin-root>/config/spandapowers.md`. Locate `<plugin-root>` in this order: **(a)** the **grandparent of this skill's own base directory**, when the harness states that directory at invocation (the Claude Code mechanism, confirmed in `docs/superpowers/plans/2026-07-27-environment-findings.md`); **(b)** when the harness states no base directory, resolve **`../../config/spandapowers.md` relative to the skill file's own directory** — a skill lives at `<plugin-root>/skills/<name>/SKILL.md`, so the plugin root is exactly two directories above it, and the config file is `config/spandapowers.md` beneath that root — because this plugin ships to harnesses that do not announce one, and config is a hard dependency on all of them; **(c)** only when both fail, apply the failure rule that follows. There is no environment variable to read for it, and a **guessed absolute path** is never an acceptable substitute — (b) is a relative resolution from a known anchor, not a guess. Fallback is per row. If the **shipped** file cannot be read by either (a) or (b), fail loudly naming the expected path and dispatch nothing. **A row that is present but unparseable in the *shipped* file is equally fatal — fail loudly naming the key and the file, and dispatch nothing.** It is not a fallback: there is no layer beneath it to fall back to.
   2. **Warn on every fallback, in the optional layers.** A row that is present but unparseable in the user or project file emits one line naming the key and its originating file — `<file>: <key> = "<value>" is unparseable, falling back` — and then falls back to the next layer. A *missing* row does **not** warn: absence from a partial file is normal. This is the same warning `/spandapowers:config` replays, and its text must match that command's.
   3. Hold the result as `resolved_config` for the whole run. Nothing re-reads the files mid-run.
   4. **Compare the resolved `reviewer-a` and `reviewer-b`. If they are equal, emit one warning:** `reviewer-a and reviewer-b both resolve to <model> — cross-model review diversity is disabled. Proceeding as configured.` This step is the **only** site that check lives at.
   5. Forward `resolved_config` to every skill you dispatch that consumes a config key — `burndown-reviews`, `product-advisor`, `delegating-research-spikes`. Dispatches that consume no key (the implementer, per-task reviewers) get nothing.

## The Process

```dot
digraph process {
    rankdir=TB;

    subgraph cluster_per_task {
        label="Per Task";
        "Dispatch implementer subagent (./implementer-prompt.md)" [shape=box];
        "Implementer subagent asks questions?" [shape=diamond];
        "Answer questions, provide context" [shape=box];
        "Implementer subagent implements, tests, commits, self-reviews" [shape=box];
        "Dispatch spec reviewer subagent (./spec-reviewer-prompt.md)" [shape=box];
        "Spec reviewer subagent confirms code matches spec?" [shape=diamond];
        "Implementer subagent fixes spec gaps" [shape=box];
        "Dispatch code quality reviewer subagent (./code-quality-reviewer-prompt.md)" [shape=box];
        "Code quality reviewer subagent approves?" [shape=diamond];
        "Implementer subagent fixes quality issues" [shape=box];
        "Mark task complete in TodoWrite" [shape=box];
    }

    "Read plan, extract all tasks with full text, note context, create TodoWrite" [shape=box];
    "More tasks remain?" [shape=diamond];
    "Dispatch final code reviewer subagent for entire implementation" [shape=box];
    "Burndown review pass" [shape=box];
    "Product advisory pass" [shape=box];
    "Use spandapowers:finishing-a-development-branch" [shape=box style=filled fillcolor=lightgreen];

    "Read plan, extract all tasks with full text, note context, create TodoWrite" -> "Dispatch implementer subagent (./implementer-prompt.md)";
    "Dispatch implementer subagent (./implementer-prompt.md)" -> "Implementer subagent asks questions?";
    "Implementer subagent asks questions?" -> "Answer questions, provide context" [label="yes"];
    "Answer questions, provide context" -> "Dispatch implementer subagent (./implementer-prompt.md)";
    "Implementer subagent asks questions?" -> "Implementer subagent implements, tests, commits, self-reviews" [label="no"];
    "Implementer subagent implements, tests, commits, self-reviews" -> "Dispatch spec reviewer subagent (./spec-reviewer-prompt.md)";
    "Dispatch spec reviewer subagent (./spec-reviewer-prompt.md)" -> "Spec reviewer subagent confirms code matches spec?";
    "Spec reviewer subagent confirms code matches spec?" -> "Implementer subagent fixes spec gaps" [label="no"];
    "Implementer subagent fixes spec gaps" -> "Dispatch spec reviewer subagent (./spec-reviewer-prompt.md)" [label="re-review"];
    "Spec reviewer subagent confirms code matches spec?" -> "Dispatch code quality reviewer subagent (./code-quality-reviewer-prompt.md)" [label="yes"];
    "Dispatch code quality reviewer subagent (./code-quality-reviewer-prompt.md)" -> "Code quality reviewer subagent approves?";
    "Code quality reviewer subagent approves?" -> "Implementer subagent fixes quality issues" [label="no"];
    "Implementer subagent fixes quality issues" -> "Dispatch code quality reviewer subagent (./code-quality-reviewer-prompt.md)" [label="re-review"];
    "Code quality reviewer subagent approves?" -> "Mark task complete in TodoWrite" [label="yes"];
    "Mark task complete in TodoWrite" -> "More tasks remain?";
    "More tasks remain?" -> "Dispatch implementer subagent (./implementer-prompt.md)" [label="yes"];
    "More tasks remain?" -> "Dispatch final code reviewer subagent for entire implementation" [label="no"];
    "Dispatch final code reviewer subagent for entire implementation" -> "Burndown review pass";
    "Burndown review pass" -> "Product advisory pass";
    "Product advisory pass" -> "Use spandapowers:finishing-a-development-branch";
}
```

## Model Selection

SDD subagents take their model from config roles, resolved once at run start (see the run-start resolution Pre-flight step): the implementer dispatches on the `implementer` role; the spec-compliance reviewer, the code-quality reviewer and the **routine** final whole-implementation reviewer all dispatch on `task-reviewer`. There is **no per-task model selection** — the role is fixed per dispatch kind, and only the role's configured model varies.

When a leaf is genuinely complex, the lever is not a bigger model — it is escalating that leaf to a dynamic Workflow. See spandapowers:escalating-to-workflows.

## Handling Implementer Status

Implementer subagents report one of four statuses. Handle each appropriately:

**DONE:** Proceed to spec compliance review.

**DONE_WITH_CONCERNS:** The implementer completed the work but flagged doubts. Read the concerns before proceeding. If the concerns are about correctness or scope, address them before review. If they're observations (e.g., "this file is getting large"), note them and proceed to review. If the doubts are substantive — or the implementer signalled it couldn't decide among multiple viable approaches — that is an empirical escalation entry point for the #1 implementer leaf: re-dispatch the **same** task as a dynamic Workflow (see spandapowers:escalating-to-workflows). DONE_WITH_CONCERNS and can't-decide are additional empirical entry points wired here at the implementer leaf — distinct from the BLOCKED rung above; do not fold them into BLOCKED handling.

**NEEDS_CONTEXT:** The implementer needs information that wasn't provided. Provide the missing context and re-dispatch.

**BLOCKED:** The implementer cannot complete the task. Assess the blocker:
1. If it's a context problem, provide more context and re-dispatch (same model)
2. If the task requires more reasoning, escalate the **same leaf** to a dynamic Workflow — the lever is not swapping in a bigger model, it is multi-agent decomposition. See spandapowers:escalating-to-workflows. **If `workflow_escalation` is `disabled`, this case has no Workflow branch: escalate to the human instead** (case 4's remedy). This is the one genuinely new fallback the escalation switch introduces — every other site already documents a non-Workflow path.
3. If the task is too large, break it into smaller pieces (a pipeline-shaped Workflow over the pieces is also an option — see spandapowers:escalating-to-workflows)
4. If the plan itself is wrong, escalate to the human

**Never** ignore an escalation or force a retry without changes. If the implementer said it's stuck, something needs to change.

## Prompt Templates

- `./implementer-prompt.md` - Dispatch implementer subagent
- `./spec-reviewer-prompt.md` - Dispatch spec compliance reviewer subagent
- `./code-quality-reviewer-prompt.md` - Dispatch code quality reviewer subagent

## Example Workflow

```
You: I'm using Subagent-Driven Development to execute this plan.

[Read plan file once: docs/superpowers/plans/feature-plan.md]
[Extract all 5 tasks with full text and context]
[Create TodoWrite with all tasks]

Task 1: Hook installation script

[Get Task 1 text and context (already extracted)]
[Dispatch implementation subagent with full task text + context]

Implementer: "Before I begin - should the hook be installed at user or system level?"

You: "User level (~/.config/superpowers/hooks/)"

Implementer: "Got it. Implementing now..."
[Later] Implementer:
  - Implemented install-hook command
  - Added tests, 5/5 passing
  - Self-review: Found I missed --force flag, added it
  - Committed

[Dispatch spec compliance reviewer]
Spec reviewer: ✅ Spec compliant - all requirements met, nothing extra

[Get git SHAs, dispatch code quality reviewer]
Code reviewer: Strengths: Good test coverage, clean. Issues: None. Approved.

[Mark Task 1 complete]

Task 2: Recovery modes

[Get Task 2 text and context (already extracted)]
[Dispatch implementation subagent with full task text + context]

Implementer: [No questions, proceeds]
Implementer:
  - Added verify/repair modes
  - 8/8 tests passing
  - Self-review: All good
  - Committed

[Dispatch spec compliance reviewer]
Spec reviewer: ❌ Issues:
  - Missing: Progress reporting (spec says "report every 100 items")
  - Extra: Added --json flag (not requested)

[Implementer fixes issues]
Implementer: Removed --json flag, added progress reporting

[Spec reviewer reviews again]
Spec reviewer: ✅ Spec compliant now

[Dispatch code quality reviewer]
Code reviewer: Strengths: Solid. Issues (Important): Magic number (100)

[Implementer fixes]
Implementer: Extracted PROGRESS_INTERVAL constant

[Code reviewer reviews again]
Code reviewer: ✅ Approved

[Mark Task 2 complete]

...

[After all tasks]
[Dispatch final code-reviewer]
Final reviewer: All requirements met, ready to merge

Done!
```

## Advantages

**vs. Manual execution:**
- Subagents follow TDD naturally
- Fresh context per task (no confusion)
- Parallel-safe (subagents don't interfere)
- Subagent can ask questions (before AND during work)

**vs. Executing Plans:**
- Same session (no handoff)
- Continuous progress (no waiting)
- Review checkpoints automatic

**Efficiency gains:**
- No file reading overhead (controller provides full text)
- Controller curates exactly what context is needed
- Subagent gets complete information upfront
- Questions surfaced before work begins (not after)

**Quality gates:**
- Self-review catches issues before handoff
- Two-stage review: spec compliance, then code quality
- Review loops ensure fixes actually work
- Spec compliance prevents over/under-building
- Code quality ensures implementation is well-built

**Cost:**
- More subagent invocations (implementer + 2 reviewers per task)
- Controller does more prep work (extracting all tasks upfront)
- Review loops add iterations
- But catches issues early (cheaper than debugging later)

## Red Flags

**Never:**
- Start implementation on main/master branch without explicit user consent
- Skip reviews (spec compliance OR code quality)
- Proceed with unfixed issues
- Dispatch multiple implementation subagents in parallel (conflicts)
- Make subagent read plan file (provide full text instead)
- Skip scene-setting context (subagent needs to understand where task fits)
- Ignore subagent questions (answer before letting them proceed)
- Accept "close enough" on spec compliance (spec reviewer found issues = not done)
- Skip review loops (reviewer found issues = implementer fixes = review again)
- Let implementer self-review replace actual review (both are needed)
- **Start code quality review before spec compliance is ✅** (wrong order)
- Move to next task while either review has open issues

**If subagent asks questions:**
- Answer clearly and completely
- Provide additional context if needed
- Don't rush them into implementation

**If reviewer finds issues:**
- Implementer (same subagent) fixes them
- Reviewer reviews again
- Repeat until approved
- Don't skip the re-review

**If subagent fails task:**
- Dispatch fix subagent with specific instructions
- Don't try to fix manually (context pollution)

## Final Review Escalation

The final whole-implementation code review (dispatched once after all per-task loops) is the highest-blast-radius review point in SDD. It is a Family II review leaf: escalate it to a dynamic Workflow on a large whole-branch diff (orchestrator complexity judgment) or a reviewer low-confidence / can't-reconcile signal — not a `BLOCKED` return, and not by default. On escalation: a multi-model panel (the **`reviewer-a` + `reviewer-b`** roles — review-diversity carve-out, resolved by this skill from `resolved_config` at panel dispatch) plus a loop-until-dry enumeration sweep over the whole-branch diff → judge → one consolidated Strengths / Issues / Assessment report (the single-agent shape). See spandapowers:escalating-to-workflows.

**Substitute the panel placeholders on EVERY dispatch of `code-reviewer.md`, not only escalated ones** — including the routine final review, which uses that same template. Resolve `reviewer-a` / `reviewer-b` from `resolved_config` and fill `{REVIEWER_A_MODEL}` / `{REVIEWER_B_MODEL}`. Omit this and the reviewer receives the literal placeholder text.

The final whole-implementation review is **one dispatch with one role**: normally a single `task-reviewer` dispatch; only when *escalated* does it become a `reviewer-a` + `reviewer-b` pair, and then it is no longer a `task-reviewer` dispatch.

## Burndown Review Pass

After all per-task implementer/reviewer loops complete and tests pass, and before invoking `finishing-a-development-branch`:

If `burndown_intent == skip` (re-check intent here; last-write wins): skip this section.

Otherwise: collect the list of files touched during this SDD run via `git diff --name-only $diff_base HEAD`. Treat the output as a list of paths (one per line; convert to a structured list before passing to burndown-reviews — the orchestrator should not pass a newline-delimited blob).

**If `diff_paths` is empty** (no files changed since `diff_base`): the impl run produced no work. Skip the burndown-reviews invocation entirely and proceed directly to `finishing-a-development-branch` with a brief note to the user that nothing was changed.

Otherwise invoke the `burndown-reviews` skill with `stage=impl`, `artifact_path=<repo root>`, `predecessor={ plan_path, diff_base, diff_paths }`, `burndown_intent=<the detected intent>`, and `resolved_config`. Wait for the loop to terminate. The trajectory report is shown to the user as part of its return.

## Product Advisory Pass

After the Burndown Review Pass and before invoking `finishing-a-development-branch`:

If `advisor_intent == skip` (re-check intent here; last-write wins): skip this section.

**Derive `diff_paths` here:** run `git diff --name-only $diff_base HEAD` and turn the output into a list. Do not assume the Burndown Review Pass already computed it — that pass is skipped when `burndown_intent == skip`, or when the burndown was skipped by config, and the two intents are independent. (`diff_base` is captured unconditionally in Pre-flight, so it is always available.)

**If the freshly-derived `diff_paths` is empty** (no files changed this run): skip the product advisor entirely — nothing was built, nothing to advise on.

Otherwise invoke the `product-advisor` skill with `stage=impl`, `artifact_path=<repo root>` (always the repo root at impl), `diff_scope={ diff_base, diff_paths }` (as derived above), `backlog_path=docs/superpowers/product-backlog.md`, `origin_ref=<the run's plan name>`, `advisor_intent=<the detected intent>`, and `resolved_config`. Depth comes from the skill's stage mapping and the model from the `advisor` config role — never pass either. The skill emits an **end-of-run digest** (print-only — no gate, no file written) and appends any new ideas to the backlog as `open`.

**Commit the backlog append before invoking `finishing-a-development-branch`** so the tree is clean entering finishing:

```bash
git add docs/superpowers/product-backlog.md
git commit -m "docs(product-backlog): capture impl-stage product ideas"
```

(Only commit if `docs/superpowers/product-backlog.md` is dirty — a `No suggestions.` run, a resurface-only run, an intent skip (`advisor_intent == skip`), or a config-gated skip all append nothing, so there is nothing to commit.)

## Run-Close Spend Report

Emit this after the Product Advisory Pass and before invoking `finishing-a-development-branch`.

**Run-close spend report.** At the end of the run, emit:

1. **By pass/stage** — dispatch count, wall-clock and tokens for each pass (burndown, advisor,
   SDD implementation, research spike) and stage. Take the figures from each dispatch's usage
   block (`subagent_tokens`, `duration_ms`).
2. **Per-role table for the roles this skill dispatched** — `implementer`, `task-reviewer`, and
   `advisor`. **A row with no source here is omitted, not emitted empty.** The burndown's own
   three roles are **not** repeated here: they appear as a single burndown pass total pointing at
   the trajectory report's per-role table. Between them the two tables cover every role this run
   dispatched, and no figure appears on both.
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

## Integration

**Required workflow skills:**
- **spandapowers:using-git-worktrees** - REQUIRED: Set up isolated workspace before starting
- **spandapowers:writing-plans** - Creates the plan this skill executes
- **spandapowers:requesting-code-review** - Code review template for reviewer subagents
- **spandapowers:finishing-a-development-branch** - Complete development after all tasks

**Subagents should use:**
- **spandapowers:test-driven-development** - Subagents follow TDD for each task

**Alternative workflow:**
- **spandapowers:executing-plans** - Use for parallel session instead of same-session execution
