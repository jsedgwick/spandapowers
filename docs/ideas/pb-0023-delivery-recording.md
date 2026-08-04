# Handoff: PB-0023 — record what actually shipped (delivery recording)

Written 2026-08-04, mid-brainstorm, to transfer this run to a fresh session with zero re-derivation.

**To resume:** invoke `spandapowers:brainstorming` for PB-0023 carrying `Promoted-from: PB-0023`
(this suppresses the promoted-now launch check via the recursion carve-out, and at spec convergence
the entry flips `open → done` with `resolution: promoted → spec at <path>`). Context exploration
(checklist step 1) is **done** — its findings are the "Established evidence" below. Resume at
§ "The question in flight". Read the PB-0023 entry in `docs/superpowers/product-backlog.md` for the
full value/suggestion prose; treat this document as the run state.

## Scope — fixed at the 2026-08-03 sweep. Do not relitigate.

Parts 1 and 2 of PB-0023's suggestion ONLY:

1. **Checkbox ticking.** SDD and `executing-plans` tick the plan's checkbox as each task's review
   loop closes, committed alongside that task's work.
2. **Finishing-time index write.** `finishing-a-development-branch` marks the plan `done` in the
   doc index on merge or PR, and stamps the spec.

Part 3 — a backlog lifecycle state between `done` and nothing — is **excluded**; it stays a later
question. The blocker that made this item "later" is gone: the backlog-browsing plan merged to
`main` at `d402972` on 2026-08-04.

## Established evidence — treat as verified, do not re-derive

- 12 of 13 plans under `docs/superpowers/plans/` carry **zero ticked checkboxes** while being
  demonstrably live in the codebase (per-plan counts are in the PB-0023 entry). The one exception,
  `2026-07-27-backlog-browsing-and-doc-index.md`, was ticked by hand.
- SDD records completion only in ephemeral TodoWrite. The tick's natural hook is the moment the
  code-quality reviewer approves — the "Mark task complete in TodoWrite" node in
  `skills/subagent-driven-development/SKILL.md`'s flow graph (~line 104). The implementer
  subagent's commits for the task already exist by that moment.
- `executing-plans` (72 lines) keeps no per-task record either; there the session makes its own
  commits, so a tick can ride the task's final work commit naturally.
- `finishing-a-development-branch` (202 lines; options merge / PR / keep / discard) writes nothing
  durable in any option.
- `docs/superpowers/doc-index.md` **exists as of this handoff's commit** — created to register this
  document, holding exactly one row. Index schema:
  `| path | status | keywords | hook | checked |`; status ∈ `live` / `done` /
  `superseded-by <path>`; `done` means finished-and-history and is what silences orphan nagging.
- **Deliberate contradiction to design around:** `skills/backlog/SKILL.md` (§ "The index file")
  states `done` "is set **only by hand** … nothing sets it automatically, because nothing can tell
  from the filesystem that a document's work is over." Part 2 changes exactly this — finishing
  *does* know — so the design must amend that sentence, not silently violate it.
- `writing-plans` registers plans at plan-save (commit `fa692b8`); `brainstorming` registers specs
  (commit `800d842`). Registration is gated by `backlog_registration`
  (`enabled`/`quiet`/`disabled`), read from the `resolved_config` the caller forwards. `register`
  creates the index file when absent (header + first real row — this is specified, reuse it).
- Every date this machinery writes is obtained by running `date +%Y-%m-%d`, never recalled.
- All pre-feature specs and plans are **unregistered** — finishing must handle "no row for this
  plan" and "no index at all" as the common case for a while.

## What already exists — do not re-propose

- `register`'s create-if-absent behavior and its supersession-prompt rules.
- The browse conversation's manual mark-done action (stays; part 2 adds an automatic writer).
- The backlog transition table (part 3 territory — excluded).
- PB-0002's resume story is a *consumer* of part 1's ground truth, not part of this design.

## Repo decisions that bound the design

- **Claude Code is the only supported harness** (PB-0025 → `wontfix`, 2026-08-03, author's call:
  "forget non CC"). No portability considerations.
- **Conversational decision prompts:** walk decisions one at a time in chat prose with real
  explainers; never batch into AskUserQuestion widgets (user preference, on record).
- Both executor skills are heavily tuned prose; edits must be surgical — a whole-section clobber
  already happened once on the predecessor branch (see PB-0027's note).

## Run state to carry

- `resolved_config` (entirely from the shipped layer; both optional layers absent — re-resolve at
  run start anyway): reviewer-a=opus, reviewer-b=sonnet (distinct — no collapsed-pair warning);
  fixer/implementer/task-reviewer/research-delegate/advisor=opus; burndown.rounds=7;
  burndown.stages = advisor.stages = spec,plan,impl; workflow_escalation=enabled.
- `burndown_intent = unset`, `advisor_intent = unset`.
- No `deferred-request` is attached to this run.

## The question in flight (asked 2026-08-04, unanswered)

**Q1 — tick commit mechanics.** "Committed alongside that task's work" is ambiguous:

- **(a) Separate tiny orchestrator commit per task** (`docs(plan): tick Task N`) after the review
  loop closes — **recommended for SDD**: the implementer's commits pre-date approval, amending
  them rewrites what the reviewer signed off on, and a pre-approval tick records a claim the loop
  hasn't agreed to yet. Cost: one extra one-line commit per task.
- **(b) Fold the tick into the task's final work commit** — natural in `executing-plans` (the
  session owns its commits), wrong-shaped in SDD for the reasons above.
- **Hybrid on the table:** (a) for SDD, (b) for executing-plans.

## Remaining open questions (not yet asked — one at a time, in roughly this order)

1. **"Stamp the spec" semantics.** What exactly does finishing write on the spec — a
   `Delivered: <date> · <commit>` line in the spec file, the spec's index row → `done`, or both?
2. **Which finishing options write.** Merge (1) clearly; PR (2) records delivery before the PR
   lands — right claim, or weaker stamp? Keep (3) writes nothing. Discard (4): does the plan's
   index row change at all? (YAGNI applies.)
3. **Back-registration.** When the plan/spec has no index row (all pre-feature docs), does
   finishing create rows (with what keywords/hook), or only update rows that exist?
4. **Partial delivery.** Merging a branch whose plan is not fully ticked — does finishing still
   mark `done`, warn, or ask?

## Next actions for the fresh session

Answer Q1 in conversation, walk the remaining questions one at a time, then approaches → design
sections → spec at `docs/superpowers/specs/<date>-delivery-recording-design.md` → burndown
(stage=spec) → advisor (stage=spec) → gate (drive advisor decisions conversationally) → flip
PB-0023 → spend report → writing-plans (downstream transition, launch check suppressed).
