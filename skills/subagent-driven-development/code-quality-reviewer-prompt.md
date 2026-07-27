# Code Quality Reviewer Prompt Template

Use this template when dispatching a code quality reviewer subagent.

**Purpose:** Verify implementation is well-built (clean, tested, maintainable)

**Only dispatch after spec compliance review passes.**

```
Task tool (spandapowers:code-reviewer):
  Use template at requesting-code-review/code-reviewer.md

  WHAT_WAS_IMPLEMENTED: [from implementer's report]
  PLAN_OR_REQUIREMENTS: Task N from [plan-file]
  BASE_SHA: [commit before task]
  HEAD_SHA: [current commit]
  DESCRIPTION: [task summary]
  REVIEWER_A_MODEL: [resolved_config.models.reviewer-a]
  REVIEWER_B_MODEL: [resolved_config.models.reviewer-b]
```

**In addition to standard code quality concerns, the reviewer should check:**
- Does each file have one clear responsibility with a well-defined interface?
- Are units decomposed so they can be understood and tested independently?
- Is the implementation following the file structure from the plan?
- Did this implementation create new files that are already large, or significantly grow existing files? (Don't flag pre-existing file sizes — focus on what this change contributed.)

**Escalation:** this is a Family II review leaf that reuses `requesting-code-review/code-reviewer.md`, so it inherits that template's "Escalating a Complex Review" guidance automatically. Escalate to a multi-model review Workflow only on a high-blast-radius / large diff or a reviewer low-confidence signal — never on a `BLOCKED` return (reviewers don't emit one), and not by default. See spandapowers:escalating-to-workflows.

**Before dispatching, resolve `reviewer-a` and `reviewer-b` from `resolved_config` and substitute them into `REVIEWER_A_MODEL` / `REVIEWER_B_MODEL` above**, exactly as `requesting-code-review/SKILL.md` does. This is an instruction to *you*, the dispatching orchestrator — it must stay outside the Task-tool block, which is delivered verbatim to the reviewer. Otherwise an escalated code-quality review reaches `code-reviewer.md`'s escalation block with unsubstituted placeholders instead of models.

**Code reviewer returns:** Strengths, Issues (Critical/Important/Minor), Assessment
