---
name: requesting-code-review
description: Use when completing tasks, implementing major features, or before merging to verify work meets requirements
---

# Requesting Code Review

Dispatch spandapowers:code-reviewer subagent to catch issues before they cascade. The reviewer gets precisely crafted context for evaluation — never your session's history. This keeps the reviewer focused on the work product, not your thought process, and preserves your own context for continued work.

**Core principle:** Review early, review often.

**Run-start config resolution (precondition) — only when this is a top-level entry.** A **direct** code-review request is the common case, and it owns *resolution*. **If a parent already resolved and passed `resolved_config`, consume that value and do NOT run this block.** Re-resolving there would create the second resolution point this design exists to remove, and would fire a duplicate run-close spend report.

**SDD is not such a parent.** `subagent-driven-development` does **not** invoke this skill per task — it dispatches its own spec-compliance and code-quality reviewers directly from `subagent-driven-development/spec-reviewer-prompt.md` and `code-quality-reviewer-prompt.md` on the `task-reviewer` role, and passes them no `resolved_config` (they consume no config key). The parent-passed branch is for any other parent that does invoke this skill.

Otherwise, before any dispatch:

1. Resolve both config sections across all three layers in precedence order **user > project > shipped** — `~/.claude/spandapowers.md`, then `<repo>/.spandapowers/config.md`, then `<plugin-root>/config/spandapowers.md`. Locate `<plugin-root>` in this order: **(a)** the **grandparent of this skill's own base directory**, when the harness states that directory at invocation (the Claude Code mechanism, confirmed in `docs/superpowers/plans/2026-07-27-environment-findings.md`); **(b)** when the harness states no base directory, resolve **`../../config/spandapowers.md` relative to the skill file's own directory** — a skill lives at `<plugin-root>/skills/<name>/SKILL.md`, so the plugin root is exactly two directories above it, and the config file is `config/spandapowers.md` beneath that root — because this plugin ships to harnesses that do not announce one, and config is a hard dependency on all of them; **(c)** only when both fail, apply the failure rule that follows. There is no environment variable to read for it, and a **guessed absolute path** is never an acceptable substitute — (b) is a relative resolution from a known anchor, not a guess. Fallback is per row. If the **shipped** file cannot be read by either (a) or (b), fail loudly naming the expected path and dispatch nothing. **A row that is present but unparseable in the *shipped* file is equally fatal — fail loudly naming the key and the file, and dispatch nothing.** It is not a fallback: there is no layer beneath it to fall back to.
2. **Warn on every fallback, in the optional layers.** A row that is present but unparseable in the user or project file emits one line naming the key and its originating file — `<file>: <key> = "<value>" is unparseable, falling back` — and then falls back to the next layer. A *missing* row does **not** warn: absence from a partial file is normal. This is the same warning `/spandapowers-config` replays, and its text must match that command's.
3. Hold the result as `resolved_config` for the whole run. Nothing re-reads the files mid-run.
4. **Compare the resolved `reviewer-a` and `reviewer-b`. If they are equal, emit one warning:** `reviewer-a and reviewer-b both resolve to <model> — cross-model review diversity is disabled. Proceeding as configured.` This step is the **only** site that check lives at.
5. **Forward `resolved_config` to nothing.** This skill dispatches no config-consuming skill. It *consumes* `reviewer-a` and `reviewer-b` itself, interpolating both into `code-reviewer.md` when it escalates to the multi-model panel. The single-reviewer default dispatch consumes no config key and gets nothing.

## When to Request Review

**Mandatory:**
- After each task in subagent-driven development
- After completing major feature
- Before merge to main

**Optional but valuable:**
- When stuck (fresh perspective)
- Before refactoring (baseline check)
- After fixing complex bug

## How to Request

**1. Get git SHAs:**
```bash
BASE_SHA=$(git rev-parse HEAD~1)  # or origin/main
HEAD_SHA=$(git rev-parse HEAD)
```

**2. Dispatch code-reviewer subagent:**

Use Task tool with spandapowers:code-reviewer type, fill template at `code-reviewer.md`

Fill `{REVIEWER_A_MODEL}` and `{REVIEWER_B_MODEL}` from the `reviewer-a` and `reviewer-b` values in the `resolved_config` you resolved at run start. A prompt template cannot own config, so the dispatching orchestrator resolves and substitutes. Substitute them on **every** dispatch, not only escalated ones — the reviewer never reads them on a single-reviewer run, but a template dispatched with an unsubstituted placeholder is one escalation away from failing.

**Placeholders:**
- `{WHAT_WAS_IMPLEMENTED}` - What you just built
- `{PLAN_OR_REQUIREMENTS}` - What it should do
- `{BASE_SHA}` - Starting commit
- `{HEAD_SHA}` - Ending commit
- `{DESCRIPTION}` - Brief summary
- `{REVIEWER_A_MODEL}` - Model resolved from the `reviewer-a` config role; used only by the escalated multi-model panel
- `{REVIEWER_B_MODEL}` - Model resolved from the `reviewer-b` config role; used only by the escalated multi-model panel

**Complex diffs:** this single-reviewer dispatch is a Family II leaf. For a high-blast-radius / large diff, or when a single reviewer returns low confidence, escalate it to a multi-model review Workflow instead — see spandapowers:escalating-to-workflows and the "Escalating a Complex Review" section of `code-reviewer.md`. Single-reviewer is the default.

**3. Act on feedback:**
- Fix Critical issues immediately
- Fix Important issues before proceeding
- Note Minor issues for later
- Push back if reviewer is wrong (with reasoning)

## Run-Close Spend Report — direct top-level invocation only

**Run-close spend report — only when this skill was the top-level entry**, i.e. it ran the
resolution precondition above. **When a parent passed `resolved_config`, emit nothing here:** the
parent's own run-close report already covers this dispatch, and a second report would double-count
it. Skip this whole section in that case.

On a direct invocation, emit dispatch count, wall-clock and tokens **by role and by pass only**.
This skill runs no burndown and no advisor, so it holds no `burndown_intent`, no
`advisor_intent` and no round cap: the rounds-versus-cap line and the skip accounting are
**omitted, not emitted empty**.

Take the figures from each dispatch's usage block (`subagent_tokens`, `duration_ms`). No currency
figure is reported; if a cost figure is ever shown it must be **visibly labelled an estimate**. If
a build stops returning the usage block, say token figures are unavailable rather than silently
omitting them.

## Example

```
[Just completed Task 2: Add verification function]

You: Let me request code review before proceeding.

BASE_SHA=$(git log --oneline | grep "Task 1" | head -1 | awk '{print $1}')
HEAD_SHA=$(git rev-parse HEAD)

[Dispatch spandapowers:code-reviewer subagent]
  WHAT_WAS_IMPLEMENTED: Verification and repair functions for conversation index
  PLAN_OR_REQUIREMENTS: Task 2 from docs/superpowers/plans/deployment-plan.md
  BASE_SHA: a7981ec
  HEAD_SHA: 3df7661
  DESCRIPTION: Added verifyIndex() and repairIndex() with 4 issue types

[Subagent returns]:
  Strengths: Clean architecture, real tests
  Issues:
    Important: Missing progress indicators
    Minor: Magic number (100) for reporting interval
  Assessment: Ready to proceed

You: [Fix progress indicators]
[Continue to Task 3]
```

## Integration with Workflows

**Subagent-Driven Development:**
- Review after EACH task
- Catch issues before they compound
- Fix before moving to next task
- SDD implements this itself, from its own `spec-reviewer-prompt.md` / `code-quality-reviewer-prompt.md` on the `task-reviewer` role — it does **not** invoke this skill per task, so no per-task run-close spend report is emitted here

**Executing Plans:**
- Review after each batch (3 tasks)
- Get feedback, apply, continue

**Ad-Hoc Development:**
- Review before merge
- Review when stuck

## Red Flags

**Never:**
- Skip review because "it's simple"
- Ignore Critical issues
- Proceed with unfixed Important issues
- Argue with valid technical feedback

**If reviewer wrong:**
- Push back with technical reasoning
- Show code/tests that prove it works
- Request clarification

See template at: requesting-code-review/code-reviewer.md
