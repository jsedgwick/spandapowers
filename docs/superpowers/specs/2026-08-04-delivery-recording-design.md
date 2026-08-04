# Delivery Recording — Design

Date: 2026-08-04
Promoted-from: PB-0023 (parts 1 and 2 of its suggestion only)
Predecessor: `docs/ideas/pb-0023-delivery-recording.md` (mid-brainstorm handoff; its
"Established evidence" section is verified ground truth for this design)

## Problem

The system produces a rich paper trail of *intent* and almost none of *delivery*. 12 of 13
plans under `docs/superpowers/plans/` carry zero ticked checkboxes while being demonstrably
live in the codebase; `finishing-a-development-branch` writes nothing durable in any of its
four options; the doc index cannot distinguish "designed" from "delivered". A user asking
"what's left in this plan?" or "did that idea ship?" gets a confidently wrong answer, always
erring toward believing more is finished than is.

## Scope

Two changes only:

1. **Checkbox ticking.** SDD and `executing-plans` tick the plan's checkbox as each task's
   review loop closes, committed alongside that task's work.
2. **Finishing-time delivery stamp.** `finishing-a-development-branch` records delivery on
   merge: plan and spec index rows → `done`, plus a `Delivered:` line in the spec.

Part 3 of PB-0023 — a backlog lifecycle state between `done` and nothing — is **excluded**
(fixed at the 2026-08-03 sweep; see Non-goals).

## Decisions fixed in this brainstorm — do not relitigate

- **Q1, tick commit mechanics — hybrid.** In SDD the orchestrator makes a separate one-line
  commit per task (`docs(plan): tick Task N`) after the review loop closes: the implementer's
  commits pre-date approval, amending them would rewrite what the reviewer signed off on, and
  a pre-approval tick records a claim the loop hasn't agreed to. In `executing-plans` the tick
  rides the task's final work commit, because the session owns its commits.
- **Q2, spec stamp — both writes.** The spec file gets a human-readable `Delivered:` line
  *and* its index row flips to `done`. The index flip is the load-bearing write (machinery
  reads it; it silences orphan nagging); the in-file line lets the spec answer "did this
  ship?" without opening the index.
- **Q3, which finishing options write — merge only.** PR, keep, and discard are no-ops.
  Recorded consequence, accepted deliberately: a cycle ending at "open a PR" never
  self-records (no skill runs after the PR lands); PR-flow work falls back to the browse
  conversation's manual mark-done action.
- **Q4, back-registration — yes.** When the plan or spec has no index row (the common case
  for a while: every pre-feature doc is unregistered), finishing creates the row via the
  existing `register` machinery, born as `done`. Metadata is deliberately cheap:
  title-derived keywords, first-line hook. A row born as history is not worth rich metadata.
- **Q5, partial delivery — warn and proceed.** Merging a branch whose plan is not fully
  ticked: finishing reports one line ("plan shows 9 of 12 tasks ticked") and marks `done`
  regardless. Index `done` means "this document's work is over," which merging makes true;
  the plan file permanently preserves the honest partial state because nothing backfills
  ticks the review loop never granted.

## Part 1 — checkbox ticking in the executors

### SDD (`skills/subagent-driven-development/SKILL.md`)

At the existing completion node in the flow graph — "Mark task complete in TodoWrite", which
fires when the code-quality reviewer approves the task — the orchestrator additionally:

1. Edits the plan file, flipping that task's `- [ ]` to `- [x]`.
2. Commits that edit alone, immediately: `docs(plan): tick Task N`.

The edit to the skill is surgical: one added node in the flow graph plus a short prose block
beside the existing TodoWrite instruction. No restructuring of surrounding tuned prose.

### `executing-plans` (`skills/executing-plans/SKILL.md`)

Same trigger semantics — the task's review checkpoint passes — but the tick rides the task's
final work commit: tick the box before making that commit. Fallback for a task that produces
no commit of its own: a tiny separate tick commit, same message shape as SDD's. Small prose
addition to a 72-line skill.

### Shared tick semantics (both skills)

- The tick means exactly "this task's review loop closed." Nothing more.
- **Never block execution on bookkeeping.** If the plan has no findable checkbox for the
  current task (headings drifted from the plan as written), warn in one line and continue.
- If the box is already ticked, no-op — no commit.
- Nothing ever backfills ticks in bulk. A tick is only written by the loop that earned it;
  that is what makes the plan file trustworthy ground truth (and what Q5's warn-and-proceed
  relies on).

## Part 2 — finishing-time delivery stamp

Trigger: `finishing-a-development-branch`, **merge option only**. After the merge completes,
on `main`, finishing performs one delivery-recording step and commits it as a single
follow-up commit (`docs(delivery): record <plan-name> delivered`):

- **Plan index row → `done`.** Back-register via `register` if no row exists (born `done`,
  cheap metadata). If the index file itself is absent, `register`'s specified
  create-if-absent behavior applies — reused, not respecified.
- **Spec:** index row → `done` (same back-registration rule), and a
  `Delivered: <date> · <commit>` line appended to the spec file. The date is obtained by
  running `date +%Y-%m-%d` (never recalled). The commit is the merge commit's hash, read
  with `git rev-parse HEAD` after the merge (covers fast-forward merges too).
- **Partial-tick warning (Q5):** before writing, count the plan's checkboxes and report one
  line — "plan shows N of M tasks ticked" — then proceed identically.

### Spec discovery

Finishing identifies the spec the plan delivers by, in order: (1) the plan's own reference
to its spec, when present; (2) a same-topic filename match under `docs/superpowers/specs/`.
If neither identifies exactly one spec, stamp the plan only and say so in one line. Never
guess a spec.

### Config gating

The index writes are registration-shaped and honor the existing `backlog_registration` key
exactly as plan-save registration does: `disabled` skips all index writes including
back-registration; `quiet` performs them without narration. The `Delivered:` line on the
spec is *not* registration — it is the spec describing itself — and is written regardless.
A `disabled` user still gets an honest spec file, just no index machinery.

## The backlog-skill amendment

`skills/backlog/SKILL.md` § "The index file" currently reads:

> It is set **only by hand**, from the browse conversation's mark-done action; nothing sets
> it automatically, because nothing can tell from the filesystem that a document's work is
> over.

Part 2 falsifies the stated reason — finishing *does* know — so the sentence is rewritten
(surgically, in place) to name the second writer: `done` is set by hand from the browse
conversation's mark-done action, or automatically by `finishing-a-development-branch` at
merge — the one moment the system knows a document's work is over. The browse conversation's
manual mark-done action is untouched and remains the fallback path (including for PR-flow
cycles, which never self-record).

## Edit surface

Four files, all surgical; no new files, no new schema, no new lifecycle states; `register`
is called, not modified:

| file | edit |
|---|---|
| `skills/subagent-driven-development/SKILL.md` | one flow-graph node + short prose block |
| `skills/executing-plans/SKILL.md` | short prose addition |
| `skills/finishing-a-development-branch/SKILL.md` | the merge-option delivery step |
| `skills/backlog/SKILL.md` | one-sentence amendment |

Both executor skills are heavily tuned prose; a whole-section clobber already happened once
on a predecessor branch. Edits must add, not restructure.

## Error handling (consolidated)

- Missing checkbox for the current task → one-line warn, continue. Never block a task loop.
- Already-ticked box → no-op, no commit.
- No identifiable spec at finishing → stamp plan only, one-line notice.
- No index row → back-register; no index file → `register` creates it.
- `backlog_registration: disabled` → skip index writes; the spec `Delivered:` line still
  lands.

## Testing

Each executor edit gets a live-session test under `tests/` per the repo's harness
convention: tick-on-approve for SDD and `executing-plans`, and the finishing stamp exercised
against a scratch plan/spec pair, covering the no-row and no-index back-registration paths
and the partial-tick warning. Exact test tasks are plan territory; this spec states the
coverage expectation.

## Coexistence note

A separate spec landed 2026-08-04 (`2026-08-04-file-per-issue-backlog-design.md`) redesigning
*backlog* storage as one file per PB entry. This design writes to the doc index and to
plan/spec files, not to backlog storage, so the two are orthogonal; if the file-per-issue
migration lands first, only backlog-entry flips (e.g. PB-0023's own close-out) follow the new
storage, and nothing in this design changes.

## Non-goals

- **Part 3 of PB-0023** — a backlog lifecycle state between `done` and nothing — stays a
  later question, deliberately excluded at the 2026-08-03 sweep.
- **No backfilling** of ticks on legacy plans.
- **No PR/keep/discard writes** (Q3, consequence accepted above).
- **The tracker-drift test**, recorded for future additions: machinery here exists so the
  agent grounds itself at pipeline moments it already passes through — never so a human can
  manage work. New lifecycle states, cross-item dependency links, priority fields, or
  query/filter features are the drift signals that reopen the "are we building an issue
  tracker?" question. Anyone proposing one should have to answer it.
