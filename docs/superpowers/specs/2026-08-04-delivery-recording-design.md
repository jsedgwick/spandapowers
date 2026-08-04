# Delivery Recording — Design

Date: 2026-08-04
Promoted-from: PB-0023 (parts 1 and 2 of its suggestion only)
Predecessor: `docs/ideas/pb-0023-delivery-recording.md` (mid-brainstorm handoff; its
"Established evidence" section is verified ground truth for this design)

## Problem

The system produces a rich paper trail of *intent* and almost none of *delivery*. 15 of the 16
plans under `docs/superpowers/plans/` carry zero ticked checkboxes while being demonstrably
live in the codebase (one of those 15, `2026-07-27-environment-findings.md`, carries no
checkboxes at all; the single ticked plan was ticked by hand). **Every plan-corpus figure in
this spec is a point-in-time snapshot, recounted 2026-08-04 against the current tree** — the
corpus grew twice during this spec's own review loop, so a reader reconciling these numbers
against a later tree should expect drift in the counts, not in the rules they motivate.
`finishing-a-development-branch` writes nothing durable in any of its
four options; the doc index cannot distinguish "designed" from "delivered". A user asking
"what's left in this plan?" or "did that idea ship?" gets a confidently wrong answer, always
erring toward believing more is finished than is.

## Scope

Two changes only:

1. **Checkbox ticking.** SDD and `executing-plans` tick the plan's checkboxes as each task
   closes, recorded per the Q1 mechanics — a separate post-approval commit in SDD, riding the
   task's final work commit in `executing-plans`.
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
  conversation's manual mark-done action. Second consequence, equally deliberate: a document
  marked `done` by hand through that fallback permanently lacks a `Delivered:` line, because
  nothing backfills one — readers of those specs fall back to git history for the delivery
  date and commit. An explicit, acknowledged gap, not an oversight.
- **Q4, back-registration — yes.** When the plan or spec has no index row (the common case
  for a while: every pre-feature doc is unregistered), finishing creates the row via the
  existing `register` machinery and immediately flips it to `done`. `register` gains no status
  parameter and its write behavior is unchanged: it writes the row `live` as it always does,
  and finishing — in the same edit, before anything is committed — sets that row's status to
  `done`, so the only state ever committed is `done`. Its *documented* caller list and
  supersession carve-outs are extended (see § "The backlog-skill amendment" and § "Edit
  surface"), but no behavior of the mode itself changes. The `live` state exists in-session
  only. Metadata is deliberately cheap: title-derived keywords, first-line hook. A row born
  as history is not worth rich metadata.
- **Q5, partial delivery — warn and proceed.** Merging a branch whose plan is not fully
  ticked: finishing reports one line in step units ("plan shows 34 of 51 steps ticked") and
  marks `done` regardless. The warning fires **only when the plan is genuinely partial** —
  ticked count N strictly less than total step count M. A fully ticked plan (N == M) emits
  nothing, and a plan carrying no step checkboxes at all (M == 0) emits nothing either: there
  is no partial state to report. Steps, not tasks, because steps are what carry checkboxes (see
  "What a tick is" below). Index `done` means "this document's work is over," which merging
  makes true; the plan file permanently preserves the honest partial state because nothing
  backfills ticks the review loop never granted.

## Part 1 — checkbox ticking in the executors

### What a tick is

Plans as `writing-plans` emits them put **no checkbox on the task heading**. Tasks are bare
`### Task N: [Component Name]` headings (that is the *template's* level — real plans vary, see
below); the checkboxes live on the step lines beneath them,
`- [ ] **Step 1: Write the failing test**` and so on. There is no per-task checkbox to flip,
and this design does not add one — the `writing-plans` template is untouched.

So throughout this spec, **"tick Task N" means: flip every step checkbox in that task's
region from `- [ ]` to `- [x]`** — all of them, in one edit. Three rules pin what "that
task's region" and "step checkbox" mean, and all three are load-bearing against real plans in
the repo:

- **The task heading matcher is level-agnostic.** A task heading is **a heading at any level
  matching `^#{2,4} Task N:`** — not a literal `### Task N:`. 2 of the 16 plans in the repo
  write their tasks at H2 (`## Task N:`), so a hard-coded `###` matcher would silently record
  nothing on those plans while reporting success. Implementers must not hard-code `###`.
- **The region ends at the next task heading, not at the next heading — and also at a trailing
  non-task section.** It runs from the matched heading to **whichever of these comes first**:
  the **next task heading of any number** (any line matching `^#{2,4} Task \d+:` — *not*
  specifically `Task <N+1>`, because task numbering may have gaps or restarts and a literal
  `N+1` matcher would run straight past them); the **first heading at or above the matched
  task heading's own level that is not a task heading**; or end of file. Task bodies embed
  their own headings, so a bare "next `###`" boundary would cut the region short and leave
  later steps unticked — but everything a task body embeds sits *below* the task heading's
  level, so bounding on same-or-shallower non-task headings never truncates a task while it
  does stop the last task from swallowing what follows it. That second clause is load-bearing:
  4 of the repo's plans close with a checkbox-bearing "Final verification" section after their
  last task (one at H2 against H2 tasks — the "at" case; three at H2 against H3 tasks — the
  "above" case, including `2026-07-27-backlog-browsing-and-doc-index.md`), and without it the
  last task's region would absorb whole-feature verification boxes and tick them as if they
  were that task's steps.
- **Fenced blocks are skipped, for both boundary detection and checkbox matching.** A fence is
  a line of three or more backticks (both three- and four-backtick fences occur in the repo's
  plans); every line between an opening fence and its matching close is invisible to this
  design. Plan task bodies routinely embed headings and example checkboxes inside fences, and
  neither may be read as structure.

**What counts as a step.** A step checkbox is a **line-anchored** `^\s*- \[[ x]\]` occurrence
inside a task region and outside every fenced block. An occurrence inside inline code — such
as the `- [ ]` in the plan header template's boilerplate — or inside a fenced example is not a
step: it is never ticked and never counted.

Counting for the Q5 warning is likewise in step units, under exactly these rules: total step
checkboxes in the plan, and how many are ticked. **The count is plan-wide but region-scoped:**
M is every step checkbox inside a task region, summed across all of the plan's task regions,
and N is how many of those M are ticked. M is not attributed per task — it is one plan-wide
total — but a checkbox that falls **outside every task region is excluded from M and from N**.
That exclusion is exactly what the boundary rule above produces, and it is the intended
result: the whole-feature "Final verification" boxes 4 of the repo's plans carry after their
last task are nobody's steps, no tick ever writes them, and counting them in M would leave
those plans reporting partial delivery forever.

### SDD (`skills/subagent-driven-development/SKILL.md`)

At the existing completion node in the flow graph — "Mark task complete in TodoWrite", which
fires when the code-quality reviewer approves the task — the orchestrator additionally:

1. Edits the plan file, flipping every step checkbox in that task's region to `- [x]` — the
   region opened by the heading matching `^#{2,4} Task N:` **at any level**, bounded by the
   next task heading of any number, by the first non-task heading at or above that task
   heading's level, or by end of file — whichever comes first — with fenced-block lines
   skipped for both the boundary and the checkboxes (see § "What a tick is").
2. Commits that edit alone, immediately: `docs(plan): tick Task N`.

The edit to the skill is surgical: one added node in the flow graph plus a short new
subsection carrying the tick prose. **The prose anchor is a new subsection placed immediately
after SDD § "Handling Implementer Status."** SDD has no prose TodoWrite instruction to sit
beside — TodoWrite appears only in the flow graph — so the prose needs a real anchor of its
own rather than a companion sentence that does not exist. No restructuring of surrounding
tuned prose.

**Plan document excluded from `diff_paths`.** SDD derives `diff_paths` from
`git diff --name-only $diff_base HEAD` at two sites — the Burndown Review Pass and the
Product Advisory Pass. Per-task tick commits would otherwise drag the plan document into
impl review scope, where reviewers would be asked to critique the plan they are implementing.
At both derivation sites the plan document is filtered out of `diff_paths` before dispatch.
(The existing empty-`diff_paths` guards at both sites are unaffected: if filtering the plan
out leaves the list empty, that pass skips exactly as it already does.)

There is a third site that sees the tick commits: SDD's final whole-implementation code
review, which diffs `BASE_SHA..HEAD_SHA` with no path filtering at all. That dispatch takes
no `diff_paths` list to filter, so the exclusion is stated in prose instead — at that
dispatch SDD tells the reviewer in its instructions that the plan document is out of review
scope, because tick commits are bookkeeping rather than implementation. **The anchor is
SDD § "Final Review Escalation"**, where the out-of-scope sentence is added beside the
existing "substitute the panel placeholders on EVERY dispatch of `code-reviewer.md`"
instruction — the one place that already speaks to what every final-review dispatch must
carry, escalated or routine. The `requesting-code-review` template itself is not edited; only
SDD's dispatch instructions carry the carve-out.

### `executing-plans` (`skills/executing-plans/SKILL.md`)

`executing-plans` has no per-task reviewer, so the trigger anchors to its real structure. Its
§ "Step 2: Execute Tasks" runs four numbered items per task — (1) mark as in_progress,
(2) follow each step exactly, (3) run verifications as specified, (4) mark as completed.

The plan's own final Commit step, where the task has one, executes *inside* item 2 — so a
tick fired after item 3 could never be staged into that commit. The trigger is therefore
stated against the task's steps, not only against the four items: **the tick fires once the
task's verifications pass and immediately before the plan's own final Commit step executes**,
so that commit naturally carries the tick edit.

**Which verifications.** Plans interleave verify and commit steps *inside* item 2, while
item 3 ("run verifications as specified") is a later aggregate over the same task. Only one
reading is operative here: **"verifications pass" means the task's own plan-specified
verification steps, the ones written into item 2** — the tick fires after that task's last
plan-specified verification step and immediately before its Commit step, not after item 3 —
except when the task has no Commit step, where item 3 serves as the coarser, safe anchor (see
the fallback below). Concretely, the anchor is: within item 2 execution, immediately before
the task's own Commit step where one exists; where the task has no Commit step, after item 3
and before item 4.

**Staging.** The plan's Commit steps are written as `git add <explicit paths>`, so an
unstaged tick edit would never enter them. The tick step therefore **stages the plan file
itself — `git add <plan path>` — immediately before the task's Commit step runs**, so the
edit is already in the index whatever paths that step names. If the commit nonetheless lands
without the plan file (the step used `git commit <paths>`, or reset the index), fall back to
the separate `docs(plan): tick Task N` commit, same message shape as SDD's.

**How that fallback is detected.** Immediately after the task's Commit step runs, check
whether the plan path appears in the commit it made — `git show --stat HEAD` filtered for the
plan path. If the path is present, the tick rode the commit and nothing further happens; if it
is absent, make the separate tick commit. The check is a positive test on the landed commit,
never an assumption about which paths the step named.

**If the task's own Commit step fails**, the staged tick edit is **unstaged and discarded**
(`git restore --staged <plan path>` and revert the tick edit) *before* the stop-and-ask is
raised. The execution failure still stops the run — nothing here downgrades it — but the plan
file must never be left staged or written asserting a commit that never landed.

The tick rides the task's commit rather than getting its own, because the session owns its
commits. Where the task has no Commit step at all — or where ordering has already carried
execution past it — the tick likewise gets that tiny separate tick commit.
**An existing commit is never amended**, in either skill: the tick is either staged into a
commit that has not been made yet, or it gets its own. Small prose addition to a 72-line
skill.

### Shared tick semantics (both skills)

- The tick means exactly "this task's review loop closed" (SDD) / "this task's
  plan-specified verifications passed" (`executing-plans`). Nothing more.
- **Never block execution on bookkeeping.** If the plan has no findable task heading for the
  current task — no line matching `^#{2,4} Task N:` at any level, outside fenced blocks — or
  no step checkboxes in its region (headings drifted from the plan as written), warn in one
  line and continue.
- If the task's region carries **at least one** step checkbox and every one of them is already
  `- [x]`, no-op — no tick commit; in `executing-plans` the task's own Commit step is
  unaffected and still runs. **Zero checkboxes never reaches this case:** a region with no
  step checkboxes at all is *always* the "no step checkboxes → warn" case in the bullet above,
  never a silent already-ticked no-op. "All boxes ticked" is vacuously true of an empty set,
  and reading it that way would turn a drifted plan into a reported success — the precedence
  is fixed so it cannot.
- Nothing ever backfills ticks in bulk. A tick is only written by the loop that earned it;
  that is what makes the plan file trustworthy ground truth (and what Q5's warn-and-proceed
  relies on).

## Part 2 — finishing-time delivery stamp

Trigger: `finishing-a-development-branch`, **merge option only**. The step is pinned to a
precise point inside that skill's Option 1: after the merge is made *and* the test run on the
merged result passes, and **before `git branch -d <feature-branch>`**. A failing post-merge
test suite records nothing. Option 1 as written does not enforce that on its own — all it has
is a `# If tests pass` comment gating `git branch -d` — so **this edit imposes the same gate on
the delivery step**: the delivery step is conditional on that post-merge run passing, exactly
as that comment conditions `git branch -d`, and on a failing run it records nothing. This is a
requirement of the edit, not a property the skill already has; delivery must never be stamped
on a merge the tests reject.

The work happens on the **resolved base branch**. Option 1 already operates on a
`<base-branch>` name — it checks that branch out and merges the feature into it — and this
design reuses exactly that value rather than assuming `main`. (It is not Step 2's
`merge-base` snippet that supplies this: that yields a commit SHA, not a branch name.)

Finishing performs one delivery-recording step there and, **only if the step actually changed
a file**, commits the result as a single follow-up commit
(`docs(delivery): record <plan-name> delivered`), where **`<plan-name>` is the plan file's
basename with the `.md` extension stripped** — e.g. the plan
`docs/superpowers/plans/2026-08-04-delivery-recording.md` yields
`docs(delivery): record 2026-08-04-delivery-recording delivered`:

- **Plan index row → `done`.** Back-register via `register` if no row exists (row born
  `live`, flipped to `done` in the same edit per Q4; cheap metadata). If the index file
  itself is absent, `register`'s specified create-if-absent behavior applies — reused, not
  respecified.
- **Spec:** index row → `done` (same back-registration rule), and a
  `Delivered: <date> · <commit>` line written into the spec file. The date is obtained by
  running `date +%Y-%m-%d` (never recalled). The commit is the merge commit's hash, read
  with `git rev-parse HEAD` after the merge (covers fast-forward merges too).
- **Partial-tick warning (Q5):** before writing, count the plan's step checkboxes — M total,
  N ticked — **by exactly the rules in § "What a tick is"**: line-anchored `^\s*- \[[ x]\]`
  occurrences inside task regions (a region opened by a heading matching `^#{2,4} Task N:` at
  any level and bounded by the next task heading of any number, by the first non-task heading
  at or above that heading's level, or by end of file — whichever comes first), with
  fenced-block lines skipped for both the boundaries and the checkboxes. Inline-code
  occurrences, fenced examples, and checkboxes outside every task region — including a
  trailing whole-feature "Final verification" section — are not steps and do not enter M or N.
  **The line "plan shows N of M steps ticked" is emitted only when N < M.** When the
  plan is fully ticked (N == M) nothing is emitted, and when the plan carries no step
  checkboxes at all (M == 0) nothing is emitted — there is nothing partial to report, and a
  "0 of 0" line would be noise. Either way the step proceeds identically.

### Plan identification

Nothing in finishing's existing inputs tells it which plan the branch delivers, so this
design supplies that identity, in order:

1. **Handed in by the executor.** SDD and `executing-plans` pass the plan path when they
   invoke `finishing-a-development-branch` at their existing hand-off sites (SDD at its
   existing `finishing-a-development-branch` invocation, after the Run-Close Spend Report —
   **the parameter-passing sentence is added at the end of SDD § "Run-Close Spend Report"**,
   the last prose block before the flow graph's finishing node; the flow-graph node label
   itself is not edited; `executing-plans` at its Step 3). This is the normal path, and it extends both executor
   edits slightly beyond tick-only. The handed-in path is **normalized to repo-relative
   form** — an absolute path is converted against the repo root — before any index row is
   written or read, so a row is never keyed by a machine-specific absolute path. **A
   handed-in path that does not exist in the repo is treated as if none was passed** and
   falls through to rule 2 — the same existence check spec discovery's rule 1 makes, for the
   same reason: a dead path must never become a stamp target or an index key.
2. **Fallback for standalone invocations.** When finishing is invoked directly — no executor
   in the loop — it diffs the branch against the base tip *as it stood before the merge*.
   Because the delivery step runs post-merge, the resolved base branch already contains the
   feature work, and `git diff --name-only <resolved base>...HEAD` would be empty. The
   pre-merge base tip is therefore captured earlier, **inside Option 1's own bash block, on a
   line between `git pull` and `git merge`** — `base_pre=$(git rev-parse HEAD)`, taken while
   the checkout is on the base branch and the merge has not yet run. It cannot be captured in
   the delivery step itself, which is pinned after the merge and so runs too late.

   **The SHA is carried as agent run state, not as a shell variable.** Each Bash invocation
   the agent makes is a fresh shell, so `$base_pre` is empty by the time the delivery step
   runs — the capture line therefore **echoes the SHA** (`base_pre=$(git rev-parse HEAD); echo
   "$base_pre"`), the agent records that value in the session's own notes, and the delivery
   step **substitutes the recorded literal SHA** into
   `git diff --name-only <recorded-sha>...<feature-branch>`. A live shell variable is never
   referenced across invocations. The feature ref is still alive at the delivery step, which
   is pinned before `git branch -d <feature-branch>`. If **exactly one** file under
   `docs/superpowers/plans/` was touched on the branch, that file is the plan.
3. **Otherwise, no plan.** Zero or several candidates means the identity is genuinely
   ambiguous; finishing skips delivery recording entirely and says so in one line. It never
   guesses a plan, for the same reason it never guesses a spec.

### Spec discovery

With a plan in hand, finishing identifies the spec that plan delivers by, in order:

1. **The plan's `**Spec:**` line.** Plans *conventionally* carry a `**Spec:**` line near the
   top — it is an emergent convention, not a guaranteed field: it is absent from the
   `writing-plans` header template and missing from 5 of the 16 plans in the repo. **When it
   is absent, fall through to rule 2.** No template change is made here. **Only the first
   `**Spec:**` line in the plan's header region — the lines before the first task heading
   (the first line matching `^#{2,4} Task \d+:`, outside fenced blocks) — is read, and
   occurrences inside fenced blocks are ignored**: one real
   plan carries a second `**Spec:**` inside an embedded content block, and reading it would
   point the stamp at the wrong document. Where the line is
   present, the path is read from it and resolved repo-relative (stripping surrounding
   backticks and any trailing commentary on the line). **A path that does not exist in the
   repo is likewise treated as absent** and falls through to rule 2 — one legacy plan carries
   a stale absolute path from another machine, and a dead path must not become a stamp target.

   **When the plan has no task heading at all**, the header region is otherwise undefined —
   and one such plan exists in the repo (`docs/superpowers/plans/2026-07-27-environment-findings.md`,
   whose sections are `## Question N` rather than tasks). For that case the header region is
   **the lines before the first heading of any kind after the title line** (i.e. the title
   plus whatever front matter precedes the first subsequent heading), fenced blocks skipped as
   above. This is a definition of the search window only: **a plan with no task headings still
   stamps normally**, and it simply carries M == 0, which under Q5 emits no partial-tick
   warning. A missing task structure is not a reason to skip delivery recording.
2. **Filename-stem match.** Take the plan's filename, strip its `YYYY-MM-DD-` date prefix
   **and its `.md` extension** to get the stem, then look for `<stem>-design.md` under
   `docs/superpowers/specs/` **ignoring the spec's own date prefix** (plan and spec are
   frequently dated days apart). E.g.
   `2026-08-04-delivery-recording.md` → match any `*-delivery-recording-design.md`. The match
   is on the **exact filename form `<stem>-design.md`**: a `*.context.md` sibling is never a
   candidate, so `…-delivery-recording-design.context.md` is not matched and cannot inflate
   the candidate count.

If neither rule yields **exactly one** spec, stamp the plan only and say so in one line.
Never guess a spec.

### Where the `Delivered:` line goes

Inserted **immediately after the spec file's first heading line** (the `# Title` line). The
resulting layout is pinned exactly, in this order:

1. the heading line,
2. a blank line,
3. the `Delivered: <date> · <commit>` line,
4. a blank line,
5. the line that previously followed the heading, unchanged.

**The insertion is idempotent about blank lines.** Every real spec in the repo already has a
blank line after its heading, so inserting the block verbatim would double it. What is
inserted is the `Delivered:` line plus *one* blank line after the heading: **if the line that
previously followed the heading was itself blank, no second blank is inserted** — that
existing blank becomes item 4 of the layout above. Only when the heading was immediately
followed by non-blank content are both blanks written.

Not appended at the end, and not merged into any metadata block: legacy specs have no
metadata block at all, and anchoring to the first heading is the one rule that works for every
spec in the repo, old and new.

### The outcome notice

The delivery step **always emits an outcome notice: at least one line, never zero**, saying
what was written or skipped and why — including when nothing was written. The notice is
mandatory; it is not a cap on output. The partial-tick warning (Q5) and the per-case error
notices in § "Error handling" are *additional* lines that may accompany it, and any of them
may co-occur with it in a single run. Without the mandatory notice the combination
`backlog_registration: disabled` **and** no identifiable spec is a completely silent no-op,
indistinguishable from an ordinary merge, and the user has no way to learn that delivery went
unrecorded. Under `quiet` this line is the outcome notice, not narration of the index writes.

### Config gating

The index writes are registration-shaped and honor the existing `backlog_registration` key
exactly as plan-save registration does: `disabled` skips all index writes including
back-registration; `quiet` registers and never prompts. The `Delivered:` line on the spec is
*not* registration — it is the spec describing itself — and is written regardless. A
`disabled` user still gets an honest spec file, just no index machinery.

**Where finishing's `resolved_config` comes from.** `register` reads `backlog_registration`
from the `resolved_config` its caller passes in, so finishing must hold one. It gets it by
the same two routes `skills/backlog/SKILL.md` § "register mode" already documents for its
existing callers:

- **Invoked by SDD** — SDD **forwards its `resolved_config` alongside the plan path** at the
  hand-off site. SDD already holds one: **Pre-flight step 5 resolves the layers once for the
  whole run (sub-item 1) and holds the result (sub-item 3); sub-item 5 is the forwarding list
  this design appends `finishing-a-development-branch` to.** The parent's
  resolution is authoritative; finishing never re-derives it by reading a config file when a
  caller supplied one. **`executing-plans` is not on this route** — it holds no
  `resolved_config` at all, because there is zero config machinery in that skill, so it cannot
  forward one and passes only the plan path.
- **Invoked with no `resolved_config` from a caller** — standalone, or by `executing-plans`,
  which holds none — finishing **resolves the three layers itself**, exactly as the manual
  `/backlog index <path>` caller does. If resolution fails, the shipped defaults apply per
  that skill's existing rule; it never blocks the run.

Two further points on the `register` calls:

- **Predecessor path.** Back-registration passes `register`'s existing `predecessor path`
  input: the discovered spec path when registering the plan — **or `none` when no spec was
  discovered** — and `none` when registering the spec. Nothing new is invented for it. The value is passed for **contract completeness** —
  `register`'s signature is honored as specified — and is **inert for prompting** here, since
  the next bullet's carve-out means the predecessor never drives a supersession question at
  delivery time. The two bullets are not in tension: one says what is passed, the other says
  what is suppressed.
- **No supersession prompt, ever.** Delivery-time back-registration never fires the
  supersession prompt at any value of `backlog_registration`, mirroring the carve-out
  `skills/backlog/SKILL.md` already makes for `reconcile`. The reasoning transfers exactly:
  these rows are created as history, at a moment the user is finishing a branch, and stopping
  a merge cleanup to ask a supersession question is the wrong interruption. Supersession on a
  delivery-created row is marked by hand while browsing.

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

**The same sentence lives in three operational/authoritative places — two are amended and the
third is deliberately left stale — plus a quotation in the predecessor handoff
`docs/ideas/pb-0023-delivery-recording.md`, likewise left untouched as frozen history.**
`skills/backlog/SKILL.md` declares
`docs/superpowers/specs/2026-07-27-backlog-browsing-and-doc-index-design.md` authoritative,
and that spec's § "Field semantics" carries the near-identical claim under `status` — "It is
set only by hand, from the browse conversation's mark-done action …; nothing sets it
automatically, because nothing can tell from the filesystem that a document's work is over."
Amending only the operational skill would leave the authoritative document asserting the
opposite of what the system does. It gets the same one-sentence amendment, naming finishing
as the second writer; nothing else in that spec is touched.

The third copy is in `docs/superpowers/plans/2026-07-27-backlog-browsing-and-doc-index.md`
(the field-semantics text quoted inside that plan's step body). **It is deliberately not
amended, and gets no edit-surface row.** Plan documents are frozen history: a plan records
what was instructed at the time it was written, and the instruction at that time genuinely
was "only by hand". Editing it would falsify the record of what was asked for, which is the
one thing a delivered plan is good for. Staleness relative to today's behavior is the correct
state for a historical document; the authoritative pair above is where a reader is sent for
current truth.

**A second claim is falsified in that same authoritative pair: the two-caller enumeration and
the "no new commit" sentence.** `skills/backlog/SKILL.md` § "Commit site differs by caller"
opens "**No new commit is created at either caller**" and enumerates exactly two —
`brainstorming` and `writing-plans` — and the 2026-07-27 spec carries both claims in
§ "Write paths" 1 ("Callers: `brainstorming` step 6 … and `writing-plans` at its save step",
plus **the no-new-commit claim stated twice in that one subsection**: once as the bolded
paragraph lead "**No new commit, but the commit site differs by caller.**" and again as that
paragraph's closing sentence "No new commit is created at either caller."). **Both occurrences
are amended, and identically** — qualifying one and leaving the other would simply relocate the
falsehood. Finishing is a third `register` caller,
and it is **the one caller that creates its own commit**: the
`docs(delivery): record <plan-name> delivered` follow-up, made only when the delivery step
actually changed a file. Both places get the same surgical amendment: the caller enumeration
gains finishing, and **every no-new-commit sentence — the skill's one, and the spec's two —
is qualified rather than deleted**, all with the same qualification: no new commit at the two
document-write callers, whose index lines ride a commit that already exists, while finishing
creates its own because at merge time there is no commit of its own to ride.

**The enumeration's follow-on clause is amended with it.** In both files the caller list is
immediately followed by "Both already hold the path, the topic and a one-line hook, so the
append costs nothing extra" — a sentence that becomes false about a three-caller list, and
doubly false about finishing, whose metadata is deliberately title-derived rather than held
(Q4). The clause is rescoped to the two document-write callers in the same edit, with a note
that finishing derives cheap title-based metadata instead. The adjacent "Status is `live`"
sentence is **left unqualified**: it remains true — `register` still writes `live`, and
finishing's flip to `done` is finishing's own edit, exactly as Q4 specifies.

**One more falsified row, in the skill's error table.** `skills/backlog/SKILL.md`
§ "Error handling" has a row reading "`register` fails mid-run → One-line note; the spec or
plan commit proceeds without the index line." At the finishing caller there is no spec-or-plan
commit to proceed — the row is qualified in the same edit: at `finishing-a-development-branch`,
the delivery step reports in one line and proceeds to branch cleanup (per this spec's
never-block rule). Nothing else in either section is touched. (The frozen plan copy above is
likewise untouched here, for the same reason.)

**A third copy of the same falsified claim sits in both files' mode tables.** The `register`
row's "Writes?" cell reads "**yes, ridden on the caller's commit**" in
`skills/backlog/SKILL.md` § "Modes" and again in the 2026-07-27 spec § "Mode boundaries" —
a flat statement that finishing falsifies exactly as it falsifies the prose. Both cells are
amended, and **worded identically to each other and consistently with the prose above**:
"yes, ridden on the caller's commit, except at `finishing-a-development-branch`, which creates
its own". A table cell is what a reader skims first; leaving it asserting the unqualified form
while the prose two sections down says otherwise is the same defect the prose amendment
fixes.

## Edit surface

Five existing files edited, plus new live-session tests under `tests/` (§ Testing); no new
runtime files, no new schema, no new lifecycle states; `register` is called, not modified.
Every edit below is surgical — additive, never a restructure (one sanctioned fence split in
finishing, see its row); several files carry more than one edit point, enumerated per row:

| file | edit |
|---|---|
| `skills/subagent-driven-development/SKILL.md` | one flow-graph node + a short **new subsection immediately after § "Handling Implementer Status"** carrying the tick prose (including its `git add <plan path>` staging) — SDD has no prose TodoWrite instruction to sit beside, TodoWrite appears only in the flow graph; pass the plan path **and the run's `resolved_config`** at the existing `finishing-a-development-branch` hand-off — **the passing sentence is added at the end of § "Run-Close Spend Report"** (the last prose block before the flow graph's finishing node; the node label is not edited) — and add `finishing-a-development-branch` to **Pre-flight step 5, sub-item 5 (the `resolved_config` forwarding list)**; exclude the plan document from `diff_paths` at both derivation sites (burndown, product advisor), and state the same exclusion in the final whole-implementation reviewer's dispatch instructions — **added in § "Final Review Escalation", beside the existing panel-placeholder substitution instruction** |
| `skills/executing-plans/SKILL.md` | short prose addition for the tick in § "Step 2: Execute Tasks", including its staging and commit-fallback rule; pass **the plan path** at the existing Step 3 hand-off (no `resolved_config` — this skill holds none) |
| `skills/finishing-a-development-branch/SKILL.md` | **two edit points.** (1) One added line inside Option 1's bash block, between `git pull` and `git merge`, capturing **and echoing** `base_pre=$(git rev-parse HEAD)` — needed by Plan identification rule 2 when no plan path was handed in, and unobtainable later because the delivery step runs after the merge. The echoed SHA is recorded by the agent as run state and the delivery step substitutes that **literal SHA** into its diff; shell state does not survive between the agent's separate Bash invocations, so `$base_pre` is never referenced later. (2) The merge-option delivery step itself, after the post-merge tests pass and before `git branch -d` — including resolving `resolved_config` itself whenever no caller supplied one. **Mechanically, the pinned position falls inside Option 1's single fenced bash block, so that fence is split:** the block is cut after the `<test command>` line, and the `# If tests pass` / `git branch -d <feature-branch>` tail becomes a second fenced block, with the delivery step written as prose between the two fences (and gated on the same "if tests pass" condition the tail comment carries). **This fence split is the one structural change sanctioned under the "add, don't restructure" rule below** — no line of the existing bash is reworded or reordered, only the fence boundary is introduced |
| `skills/backlog/SKILL.md` | the `done`-sentence amendment; § "`register` mode" caller list gains finishing — **with its "Both already hold the path, the topic and a one-line hook" follow-on clause rescoped to the two document-write callers** ("Status is `live`" stays as-is) — and the supersession section gains the delivery-time carve-out; § "Commit site differs by caller" gains finishing, with its "No new commit is created at either caller" sentence qualified — finishing is the one caller that creates its own commit; § "Modes" table, `register` row, "Writes?" cell → "yes, ridden on the caller's commit, except at `finishing-a-development-branch`, which creates its own"; and § "Error handling", "`register` fails mid-run" row qualified — at finishing there is no spec-or-plan commit to proceed; the delivery step reports and proceeds to branch cleanup |
| `docs/superpowers/specs/2026-07-27-backlog-browsing-and-doc-index-design.md` | the same one-sentence amendment in § "Field semantics" under `status`; § "Write paths" 1: its two-caller enumeration gains finishing — **with its own "Both already hold the path, the topic, and a one-line hook" clause rescoped identically** — and **both** of that subsection's no-new-commit statements — the bolded paragraph lead "No new commit, but the commit site differs by caller." and the closing "No new commit is created at either caller." — are qualified the same way; and § "Mode boundaries" table, `register` row, "Writes?" cell → the same amended cell text as the skill's |

Both executor skills are heavily tuned prose; a whole-section clobber already happened once
on a predecessor branch. Edits must add, not restructure.

## Error handling (consolidated)

- Missing task heading (no line matching `^#{2,4} Task N:` at any level, outside fenced
  blocks) or no step checkboxes in its region → one-line warn, continue. Never block a task
  loop. **The zero-checkbox region always lands here**, never on the next bullet.
- Already-ticked task (its region carries **≥1** step checkbox and all of them are `- [x]`) →
  no-op — no tick commit; in `executing-plans` the task's own Commit step is unaffected and
  still runs. This case **requires at least one checkbox**: an empty region is the warn case
  above, because "all ticked" over zero boxes is vacuously true and would otherwise report a
  drifted plan as a clean success.
- **Tick write fails** — Part 1's counterpart to Part 2's dirty-tree rule below. Any failure
  of the tick edit, of the `git add <plan path>` staging, or of the separate
  `docs(plan): tick Task N` commit is reported in one line, any **uncommitted tick edits are
  discarded**, and the task loop continues to the next task. A tick that cannot be recorded is
  a missing tick, never a stalled or dirtied run. **This bullet covers bookkeeping only, and
  never swallows an execution failure:** in `executing-plans` a failure of the task's own
  plan-specified Commit step is an execution failure, not a bookkeeping failure —
  `executing-plans`' existing stop-and-ask rule governs it, and nothing here downgrades it to
  warn-and-continue. The one bookkeeping obligation on that path is the discard: the staged
  tick edit is unstaged and reverted before the stop-and-ask is raised (see the Staging rule
  under § "`executing-plans`"), so the halted run never leaves a plan file asserting a commit
  that never landed.
- **No identifiable plan at finishing** (executor passed none and the branch touched zero or
  several plan files) → skip delivery recording entirely, one-line notice.
- No identifiable spec at finishing → stamp plan only, one-line notice.
- **Spec already carries a `Delivered:` line** → leave the existing line untouched, note it
  in one line. Never a second line, never an overwrite; the first delivery is the true one.
  **The check is pinned to position, not to content anywhere in the file:** it matches a line
  whose *first non-whitespace content begins* `Delivered:` **at the pinned insertion position**
  — the line immediately following the `# ` heading block (i.e. the heading line, then at most
  one blank line). It is explicitly **not** a substring match anywhere in the file, which would
  false-positive on any spec that merely discusses this feature and quotes the word.
- **Discovered spec has no leading `# ` heading line** → skip the in-file `Delivered:` line
  (there is no anchor to insert after, and this design never appends at the end or invents a
  heading), note it in one line, and **still flip the index row**. The load-bearing write does
  not depend on the spec's shape.
- **Index row already `done`** → no-op on that row, no error.
- **Existing row carries a `checked` date** → that cell is **cleared** as the row flips to
  `done`. The index schema specifies `checked` as meaningful only on `live` rows — it records
  that a zero-inbound live document was confirmed still live — and is left empty on every
  non-`live` row. Carrying a stale date across the flip would contradict the schema and put a
  value in a column that no longer means anything.
- **Index row already `superseded-by <path>`** → **leave it untouched**, note it in one line.
  Flipping it to `done` would destroy the supersession pointer, which is curated information
  and strictly more valuable than the delivery flag; a superseded document is already out of
  the bare view, which is what `done` was for.
- No index row → back-register; no index file → `register` creates it.
- `backlog_registration: disabled` → skip index writes; the spec `Delivered:` line still
  lands.
- **Nothing to write** (every target already in its final state, or all writes skipped by
  config) → **no commit is created**; the outcome notice still fires, saying so. An empty
  `docs(delivery):` commit is never made.
- **Partial failure leaves no dirty tree.** If the delivery commit fails, or a later edit in
  the step fails after earlier edits have already landed in the working tree, any
  **uncommitted delivery-recording edits are discarded** before finishing proceeds to
  cleanup. The base branch is never left dirty and never carries a half-written delivery
  record; the delivery simply goes unrecorded, which stays recoverable by hand.
- **Never block the merge on bookkeeping** — Part 2's counterpart to Part 1's never-block
  rule. Any failure in the delivery-recording step (index write, `register` call, spec edit,
  the delivery commit itself) is reported in one line and finishing proceeds to branch
  cleanup regardless — after the discard above. The merge is never blocked, never rolled
  back, and never re-attempted because of bookkeeping; unrecorded delivery is recoverable by
  hand, an aborted merge is a much worse failure.

## Testing

Each executor edit gets a live-session test under `tests/` per the repo's harness
convention: tick-on-approve for SDD and `executing-plans`, and the finishing stamp exercised
against a scratch plan/spec pair, covering

- **the normal case**: spec discovery succeeding via the plan's `**Spec:**` line (rule 1),
  with plan and spec both stamped;
- the no-row and no-index back-registration paths;
- the partial-tick warning;
- the `backlog_registration: disabled` path (index writes skipped, the spec `Delivered:` line
  still lands, outcome notice still emitted);
- the already-recorded no-op (a plan whose steps are already ticked and a spec that already
  carries a `Delivered:` line both leave the artifacts unchanged);
- **no identifiable plan** (executor passed none, branch touched zero or several plan files)
  → delivery recording skipped entirely, one-line notice emitted;
- **no identifiable spec** (rule 1 absent or dead, rule 2 yielding zero or several
  candidates) → plan stamped only, one-line notice emitted;
- **plan document excluded from impl review scope**: an SDD run whose per-task tick commits
  touch the plan document, asserting the plan path is **absent from `diff_paths`** at both the
  burndown dispatch and the product-advisor dispatch, and that the final whole-implementation
  review dispatch **carries the out-of-scope instruction** in its prose;
- **the `executing-plans` fallback commit**: a task whose Commit step names explicit paths
  excluding the plan file, asserting the `git show --stat HEAD` check detects the miss and the
  tick lands as its own `docs(plan): tick Task N` commit — and the discard path: a failing
  Commit step leaves the plan file unstaged and unmodified when the stop-and-ask is raised;
- **standalone finishing** (no executor in the loop): plan identified via the recorded
  pre-merge SHA diff (`base_pre` captured between `git pull` and `git merge`, substituted as a
  literal into the delivery step's diff), exactly one plan file touched → stamped normally.

Exact test tasks are plan territory; this spec states the coverage expectation.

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
