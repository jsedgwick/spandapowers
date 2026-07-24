# Self-Actuating Product Backlog Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use spandapowers:subagent-driven-development (recommended) or spandapowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make the `product-advisor` backlog self-actuating — every idea gets an explicit decision (fold-in / own-brainstorm / keep-open / dismiss / defer) via interactive question sets at natural pauses, with a `promoted-now` launch offer at run start and a standalone triage sweep, so `open → done`/`wontfix`/stay-open transitions happen automatically and nothing depends on manual file editing.

**Architecture:** Behavior-shaping markdown, no executable code (matching the shipped product-advisor feature). A new `decision:` backlog field and the decision-question-set logic are added to `skills/product-advisor/SKILL.md`; the three parent skills (`brainstorming`, `writing-plans`, `subagent-driven-development`) gain a run-start `promoted-now` launch check and drive the decision question sets at their existing gates; the standalone sweep lives in the skill. The `product-advisor` **agent is unchanged**. The self-actuating-backlog spec is the authoritative behavioral reference; the skill sections are operational checklists that point to it (mirroring the existing `## Spec` convention).

**Tech Stack:** Markdown skills (no code), bash-driven verification greps, fixture + manual-verification test convention matching `tests/product-advisor/`.

**Spec:** `docs/superpowers/specs/2026-07-24-self-actuating-backlog-design.md` (authoritative — the skill edits are operational summaries that must not contradict it).

**Branch:** the work branch `feat/self-actuating-backlog` (already created; the spec landed there). All tasks commit to it.

**Fence note:** file-body snippets that contain nested triple-backtick blocks are shown in a **4-backtick** outer fence; write only the inner content.

**Reference-not-duplicate rule:** the spec is long and authoritative. Skill edits should be **concise operational checklists** that state the rule and point to the spec section for the full nuance (e.g., "drive the decision question sets per spec § 'The decision question sets'"), NOT verbatim copies of the whole spec. Duplicating the spec into the skills invites drift. Keep each skill addition tight.

---

## File Map

**Modify:**
- `skills/product-advisor/SKILL.md` — (a) document the `decision:` backlog field + backward-compat default; (b) uniform-persist new items `decision: undecided`; (c) build the **eligibility list** returned to parents (new + `undecided`-resurfaced → prompt; `kept-open`/`promoted`/`promoted-now` resurfaced → mention); (d) the **standalone two-pass sweep** self-driven + self-committed; (e) a "Decision question sets" reference section (option sets by `scope-hint`, the choice→transition table, the defer no-op, the 4-option-cap handling) that parents invoke; (f) reconcile the now-superseded shipped statements per the spec's amendments list.
- `skills/brainstorming/SKILL.md` — run-start `promoted-now` launch check + original-invocation capture; drive the decision question sets at the User Review Gate; promotion close-out flip + `deferred-request:` write + resume offer at spec convergence.
- `skills/writing-plans/SKILL.md` — run-start launch check + capture; drive the decision question sets at the Execution Handoff.
- `skills/subagent-driven-development/SKILL.md` — run-start launch check + capture.
- `RELEASE-NOTES.md` — add an entry describing the self-actuating backlog.
- `docs/superpowers/specs/2026-07-24-product-advisor-design.md` — intentionally left as a point-in-time historical record; the only edit is a one-line pointer at its top to the self-actuating-backlog spec (Task 4 Step 1b). No body rewrites.
- `commands/product-advisor.md` — add the **triage-only** entry (a `triage` argument that skips the deep pass and runs only the standalone sweep — spec § "At the standalone sweep" / "Triage-only entry"). Task 3 Step 1c.

**Create:**
- `tests/product-advisor/fixtures/decision-states-backlog.md` — a backlog with entries in each `decision:` state (`undecided`, `kept-open`, `promoted`, `promoted-now`) plus a legacy entry with no `decision:` field.
- Additions to `tests/product-advisor/MANUAL-VERIFICATION.md` — new procedures for the decision flows (not a new file; extend the existing one).

**Unchanged (by design):**
- `agents/product-advisor.md` — the agent does not change (spec § "Locked-in decisions" #6). Do not touch it.
- `docs/superpowers/product-backlog.md` — no migration; existing entries (missing `decision:`) are read as `undecided` per backward-compat. Do not bulk-edit them.

---

## Chunk 1: The backlog field + skill decision logic

### Task 1: Add the `decision:` field and uniform-persist to the product-advisor skill

**Files:**
- Modify: `skills/product-advisor/SKILL.md`

- [ ] **Step 1: Find anchors**

Run: `grep -n "^## \|The backlog file\|^5\. \*\*Persist\|status: open" skills/product-advisor/SKILL.md`
Expected: locate "## The backlog file", the entry-format example, and Loop step 5 (Persist). Read those sections.

- [ ] **Step 2: Document the `decision:` field in the backlog-format section**

In the "## The backlog file" section, add the `decision:` field to the entry-format example (a `- decision: undecided` line after `- status: open`) and add a rules paragraph. Keep it a concise pointer to the spec:

```markdown
- **`decision:` field** (self-actuating backlog) — every `open` entry carries a
  `decision:` line: `undecided` | `kept-open · <date>` | `promoted · <date>` |
  `promoted-now · <date>`. A **missing** `decision:` on an `open` entry is read
  as `undecided` (backward-compatible with pre-feature entries). Full semantics:
  see `docs/superpowers/specs/2026-07-24-self-actuating-backlog-design.md`
  § "Decision state in the backlog".
```

- [ ] **Step 3: Uniform-persist new items as `undecided`**

In Loop step 5 (Persist), add that every newly-appended entry is written with `decision: undecided`. One sentence, e.g.: "Each new entry is written `decision: undecided` (the spec/plan gate decides it in the same run, subject to the 4-item cap; impl leaves it `undecided`; standalone may decide it via the sweep)."

- [ ] **Step 4: Verify**

Run: `grep -c "decision: undecided\|decision:.*kept-open\|decision:" skills/product-advisor/SKILL.md`
Expected: ≥3 (field in example, rules paragraph, persist step).

Run: `grep -n "2026-07-24-self-actuating-backlog-design.md" skills/product-advisor/SKILL.md`
Expected: at least one pointer to the spec.

- [ ] **Step 5: Commit**

```bash
git add skills/product-advisor/SKILL.md
git commit -m "feat(self-actuating-backlog): add decision field + uniform-persist to advisor skill"
```

---

### Task 2: Add the "Decision question sets" reference section to the skill

**Files:**
- Modify: `skills/product-advisor/SKILL.md`

- [ ] **Step 1: Add a `## Decision question sets` section**

After the "## The backlog file" section, add a concise operational section the parents invoke. Content (pointer-style — the spec holds the full detail):

```markdown
## Decision question sets

At a spec/plan gate, the parent drives one `AskUserQuestion` decision per
eligible item. Option set by `scope-hint`:

- `fold-in`-scoped: `[Fold in now] [Give it its own brainstorm] [Keep open] [Dismiss]`
  (defer = the per-question "Other"/`later` response; the question text signposts it).
- `own-spec`/`backlog`-scoped: `[Give it its own brainstorm] [Keep open] [Dismiss] [Ask me later]`.

Choice → effect (authoritative table: spec § "The decision question sets"):
`Fold in now` → `status: done` + apply fold-in edit; `Own brainstorm` → ask
"now/later" → `promoted-now`/`promoted`; `Keep open` → `kept-open` (mute, goes
quiet); `Dismiss` → `wontfix` + reason; **`Ask me later`/defer → no-op on the
item's existing `decision:`** (gate items stay `undecided` and re-fire; sweep
revisit items keep their value). Any "Other"/non-committal answer = defer;
cancelling a whole `AskUserQuestion` call defers all its items. Cap: ≤4 items
per call; at a gate, if >4 eligible, prompt the 4 highest-confidence and leave
the rest `undecided`.

**Eligibility** (which items get a decision prompt): new-after-de-dup items, and
`undecided` items the agent resurfaced this run. `kept-open`/`promoted`/
`promoted-now` resurfaced items are **mentioned, not prompted**. See spec
§ "The prompt-eligibility rule".
```

- [ ] **Step 2: Update the skill's Surface step to return the eligibility list**

In Loop step 6 (Surface), state that the skill returns to the parent an
**eligibility list** partitioned into *prompt* (new + `undecided`-resurfaced) and
*mention* (`kept-open`/`promoted`/`promoted-now` resurfaced) buckets, and that the
parent drives the decision question sets (§ "Decision question sets") at its gate.
The Surface step's spec/plan row currently says "own-spec/backlog ideas are
mentioned, not folded" (~line 81) — that wording is superseded: replace it with
the eligibility-list + decision-prompt behavior above.

- [ ] **Step 3: Verify**

Run: `grep -n "## Decision question sets\|eligibility list\|Ask me later\|no-op" skills/product-advisor/SKILL.md`
Expected: all present.

- [ ] **Step 4: Commit**

```bash
git add skills/product-advisor/SKILL.md
git commit -m "feat(self-actuating-backlog): add decision-question-sets reference section"
```

---

### Task 3: Add the standalone two-pass sweep to the skill

**Files:**
- Modify: `skills/product-advisor/SKILL.md`

- [ ] **Step 1: Extend the standalone surfacing to include the sweep**

Add a `### Standalone sweep (self-driven)` H3 subsection with the two-pass sweep the skill self-drives after the deep-pass digest. Placement: the standalone row is item 6 of the "## Loop / sequence" **ordered list**, and an H3 cannot nest inside a list item without splitting the list before step 7 ("Return") — so place the H3 **after** the "## Loop / sequence" list (e.g., immediately before "## Parent commit ownership"), and add a one-line pointer to it in Loop step 6's standalone row (e.g., "standalone additionally self-drives the sweep — see § 'Standalone sweep (self-driven)'") rather than embedding the heading in the list:

```markdown
### Standalone sweep (self-driven)

After the standalone digest, the skill self-drives a two-pass triage (no parent):

1. **Always-offered triage of `undecided`** — if any `undecided` open items
   exist, offer "N open ideas have never been decided — triage them now?"; if
   yes, run the decision flow (§ "Decision question sets", no-fold-in set) over
   **all** `undecided` items, unbounded, batched ≤4 per `AskUserQuestion` call in
   backlog order. (The 4-highest-confidence cap is gate-only; the sweep is exempt.)
2. **Optional revisit of decided-but-open** — then, if any `kept-open` /
   still-`open` `promoted`/`promoted-now` items exist, offer "also revisit N
   kept-open / still-open promoted items?"; if yes, run the same flow over them.
   Defer here is a **no-op** (preserves each item's existing `decision:`, e.g. a
   `promoted-now` launch intent).

The skill commits the backlog itself after the sweep, only if the file changed
(`git add docs/superpowers/product-backlog.md && git commit -m "docs(product-backlog): standalone sweep decisions"`).
Full detail: spec § "The decision question sets" / "At the standalone sweep".
```

- [ ] **Step 1b: Amend the Loop step-3 "No suggestions." early return so it doesn't bypass the sweep at standalone**

The skill's Loop step 3 currently ends (`skills/product-advisor/SKILL.md` ~"If the agent returns exactly `No suggestions.` → note … and return (no gate, no write)") — this early return fires at **every** stage, so at `standalone` a run whose deep pass yields nothing new would return before the sweep and never triage stale `undecided` items (defeating the catch-all exactly when the backlog has rotted). The spec requires the pass-1 triage offer to be "made at **every** standalone run" (§ "At the standalone sweep"). Amend that early return: at `stage=standalone`, "No suggestions." skips the digest but still **falls through to the Standalone sweep** (and its self-commit) before returning; the early "return (no gate, no write)" applies only to the spec/plan/impl stages.

- [ ] **Step 1c: Add the triage-only entry (skill + command)**

Fold-in (advisor idea #3, spec § "At the standalone sweep" / "Triage-only entry"): a **triage-only** entry that skips the expensive deep pass and runs only the sweep.

1. In `skills/product-advisor/SKILL.md`, in the `### Standalone sweep (self-driven)` subsection, add a note: when invoked in **triage-only** mode (`stage=standalone`, `triage_only=true`), the skill skips the deep-pass dispatch (Loop step 3) and the digest, and enters directly at the two-pass sweep (then self-commits). All sweep rules (passes, eligibility, batching, self-commit) are identical — only the deep-pass/digest is skipped. A full standalone run still ends with the sweep as before.
2. In `commands/product-advisor.md`, add a `triage` argument: document that `/product-advisor triage` (or a plain request like "triage the backlog") invokes the skill with `stage=standalone`, `triage_only=true` — straight to the sweep, no deep pass. Keep the existing full-pass invocation as the default (no argument). Do NOT rewrite the existing command body; append the triage option.

- [ ] **Step 2: Verify**

Run: `grep -n "Standalone sweep\|Always-offered triage\|Optional revisit\|sweep is exempt\|self-commit\|commits the backlog itself" skills/product-advisor/SKILL.md`
Expected: sweep passes present.

Run: `grep -n "No suggestions.*standalone\|standalone.*sweep\|falls through to the" skills/product-advisor/SKILL.md`
Expected: the step-3 early return is qualified so standalone falls through to the sweep even on "No suggestions."

Run: `grep -c "triage_only\|triage-only" skills/product-advisor/SKILL.md && grep -c "triage" commands/product-advisor.md`
Expected: both ≥1 (triage-only in the skill; `triage` argument in the command).

- [ ] **Step 3: Commit**

```bash
git add skills/product-advisor/SKILL.md commands/product-advisor.md
git commit -m "feat(self-actuating-backlog): add standalone two-pass triage sweep + triage-only entry"
```

---

### Task 4: Reconcile the superseded shipped statements in the skill

**Files:**
- Modify: `skills/product-advisor/SKILL.md`
- Modify: `docs/superpowers/specs/2026-07-24-product-advisor-design.md` (one-line supersession pointer only — see Step 1b)

- [ ] **Step 1: Amend the statements the spec supersedes**

Per spec § "Surfaces that change" / "Relationship to the product-advisor spec", update the shipped SKILL.md statements the self-actuating design supersedes:
1. Standalone is no longer "print-only digest, no gate" — it now additionally self-drives the sweep. Update the standalone surfacing line to reference the sweep.
2. The gate treatment of `own-spec`/`backlog` items ("logged open and mentioned — not folded, not auto-dismissed") is superseded by the four-option decision prompt.
3. The "non-response leaves an item silently `open`" lifecycle wording is superseded by the explicit decision prompt (an item stays `undecided`, decided later).
4. The transition-ownership split: the skill currently claims transitions are "performed by the **parent skill** (which owns the gate), never by this skill or the agent" (~line 55) and "the parent applies post-gate status transitions" (Guarantees, ~line 100). After Task 3's self-driven standalone sweep these contradict the skill's own new behavior. Update both lines to: transitions are **parent-owned at spec/plan gates and self-driven by the skill at standalone** (the agent still never writes the backlog).
Keep edits surgical; do not rewrite unrelated tuned prose.

- [ ] **Step 1b: Old product-advisor spec — historical-record pointer**

The older `docs/superpowers/specs/2026-07-24-product-advisor-design.md` is intentionally left as a point-in-time historical record — do NOT rewrite its body. Add a single one-line pointer at its top: superseded-in-part by `docs/superpowers/specs/2026-07-24-self-actuating-backlog-design.md` (decision lifecycle / standalone sweep / transition ownership).

- [ ] **Step 2: Verify**

Run: `grep -c "not folded, not auto-dismissed" skills/product-advisor/SKILL.md`
Expected: `0` (the superseded gate-treatment phrasing is gone).

Run: `grep -c "mentioned, not folded" skills/product-advisor/SKILL.md`
Expected: `0` (the Surface-step spec/plan-row occurrence, ~line 81, was replaced in Task 2 Step 2).

Run: `grep -c "no gate" skills/product-advisor/SKILL.md`
Expected: `0`, or a stated residual you have read and confirmed does not claim standalone has no interaction (the sweep exists now).

Run: `grep -c "print-only" skills/product-advisor/SKILL.md`
Expected: any remaining "print-only" refers to the digest content, not "print-only, no gate/no sweep" — confirm by reading the matches.

Run: `grep -n "never by this skill" skills/product-advisor/SKILL.md`
Expected: no remaining **unqualified** claim that transitions are never performed by this skill — any match must carry the spec/plan-vs-standalone qualification from Step 1 item 4.

Run: `grep -n "superseded-in-part\|self-actuating-backlog-design" docs/superpowers/specs/2026-07-24-product-advisor-design.md`
Expected: the one-line pointer from Step 1b is present at the top.

- [ ] **Step 3: Commit**

```bash
git add skills/product-advisor/SKILL.md docs/superpowers/specs/2026-07-24-product-advisor-design.md
git commit -m "feat(self-actuating-backlog): reconcile superseded standalone/gate statements"
```

---

## Chunk 2: Parent-skill wiring

### Task 5: Wire brainstorming (run-start launch check, gate decisions, close-out, resume)

**Files:**
- Modify: `skills/brainstorming/SKILL.md`

- [ ] **Step 1: Find anchors**

Run: `grep -n "^## \|Product advisory pass\|User reviews written spec\|Transition to implementation\|Explore project context" skills/brainstorming/SKILL.md`
Expected: locate the Checklist (step 1 "Explore project context", the product-advisory step, the user-review step, the transition step). Read them.

- [ ] **Step 2: Add the run-start `promoted-now` launch check**

Before checklist step 1 (or as a new precondition alongside the skip-detection preconditions), add a run-start launch check:

```markdown
**Promoted-now launch check (run start).** At the start of this run, read
`docs/superpowers/product-backlog.md` for `promoted-now` items (not
relevance-filtered). If any exist, offer to launch one now: list up to 3 (oldest
by origin date) plus a "Continue" option in one `AskUserQuestion` call. On a
pick, invoke `brainstorming` for that item as the top-level cycle, passing its
`PB-NNNN` **and** capturing *this* run's own original invocation (skill +
one-line topic) to pass as the `deferred-request` — so launching a promoted item
never silently drops the user's original request. On "Continue," proceed.

**Top-level detection.** The check fires ONLY on a user-initiated top-level run.
SKIP it entirely when any of the three suppression signals (passed as invocation
parameters) is present: (a) this skill was invoked as a downstream
transition/sub-step of another Superpowers skill (e.g. brainstorming→writing-plans,
writing-plans→SDD); (b) the run carries a `Promoted-from: PB-NNNN` (recursion
carve-out); (c) the run carries a one-shot `resume-skip` marker. See spec
§ "When the launch check runs (top-level detection)".

This check is INDEPENDENT of `advisor_skip` — it is user-invited follow-through
on an earlier "brainstorm now" choice, not an advisory prompt, so `advisor_skip`
does not suppress it. Full detail: spec § "Own-brainstorm → now" mechanics.
```

- [ ] **Step 3: Drive the decision question sets at the User Review Gate**

The ad-hoc fold-in/lifecycle treatment lives in **three** places — amend all three:

1. **The "User Review Gate" prose section**: replace the current ad-hoc fold-in presentation with driving the decision question sets over the advisor's eligibility list (per product-advisor § "Decision question sets"), applying each choice's transition, performing fold-in edits, and committing the backlog. Keep it a pointer: "drive one decision question per eligible item per spec § 'The decision question sets'; apply transitions; then commit the backlog if dirty."
2. **Checklist step 9** (the product-advisory step, ~line 48: "present the `fold-in` ones there as 'want to fold any of these into the spec before we plan?', and mention `own-spec`/`backlog` ones"): replace that presentation wording too — step 9 now **holds the eligibility list for the gate**; the gate (next step) drives the decision question sets. Keep the "do NOT add a second pause" sentence.
3. **Checklist step 10's post-gate lifecycle-application paragraph** (~line 51): it still encodes the superseded three-outcome model ("accepted fold-ins `open → done` … dismissed `open → wontfix` … **everything else stays `open`**"). Rewrite it to apply the FULL decision-outcome set per the decision table (spec § "The decision question sets"): fold-in → `done` + apply the fold-in edit; keep-open → `kept-open · <date>`; own-brainstorm → `promoted`/`promoted-now · <date>`; dismiss → `wontfix` + reason; defer/undecided → leave `undecided`. Remove the "everything else stays `open`" wording. Preserve the `{k} folded in` reporting-contract line.

- [ ] **Step 4: Add the promotion close-out + deferred-request write + resume offer**

Add: when this brainstorm was launched carrying `Promoted-from: PB-NNNN`, write that line into the spec's context file; on this spec's convergence (written + committed), flip `PB-NNNN` `open → done` (`resolution: promoted → spec at <path>`). When a `deferred-request` was passed in, write it as a `deferred-request:` line in the context file and, at the same convergence hook, offer "Resume what you originally started: '<request>'?" — on yes re-invoke the captured skill+topic as the next top-level cycle, **passing the one-shot `resume-skip` marker** on the re-invocation so the resumed run skips its own launch check once (the captured skill may be `brainstorming`, `writing-plans`, or SDD — all three honor the marker; spec § "Resuming the deferred request"); on no, drop the line.

**Context-file existence guard:** the context file is normally created by the burndown pass (checklist step 8), which is skipped when `burndown_skip` is set — so on a promoted launch with `burndown_skip` it may not exist. When the run carries `Promoted-from:` or a `deferred-request` and the context file does not exist, first create `<artifact_basename>.context.md` minimally to hold those lines, before convergence — otherwise the close-out flip and resume offer silently never fire.

- [ ] **Step 4b (optional): Process Flow graph**

Either add a run-start launch-check node to brainstorming's "## Process Flow" dot graph, or leave the graph as-is with a one-line note that it intentionally shows only the core flow. Pick one; do not leave the mismatch unacknowledged.

- [ ] **Step 5: Verify**

Run: `grep -n "Promoted-now launch check\|deferred-request\|Promoted-from\|resume-skip\|Resume what you originally" skills/brainstorming/SKILL.md`
Expected: all present.

Run: `grep -c "everything else stays" skills/brainstorming/SKILL.md skills/writing-plans/SKILL.md`
Expected: `0` for brainstorming (Step 3 item 3 rewrote it; writing-plans' occurrence goes to 0 in Task 6).

- [ ] **Step 6: Commit**

```bash
git add skills/brainstorming/SKILL.md
git commit -m "feat(self-actuating-backlog): wire brainstorming (launch check, gate decisions, close-out, resume)"
```

---

### Task 6: Wire writing-plans (run-start launch check, Execution-Handoff decisions)

**Files:**
- Modify: `skills/writing-plans/SKILL.md`

- [ ] **Step 1: Find anchors**

Run: `grep -n "^## \|Product Advisory Pass\|Execution Handoff\|Burndown skip detection" skills/writing-plans/SKILL.md`
Expected: locate the preconditions, "## Product Advisory Pass", "## Execution Handoff". Read them.

- [ ] **Step 2: Add the run-start launch check**

Add the same run-start `promoted-now` launch-check precondition as brainstorming (Task 5 Step 2), adapted: on "brainstorm now," capture writing-plans' own original invocation (skill + topic) and pass it with `PB-NNNN` into the launched brainstorm.

**Top-level detection (spec § "When the launch check runs (top-level detection)").** The check fires ONLY on a user-initiated top-level run. Writing-plans' two operative suppression signals are: (a) invocation as a downstream transition of another Superpowers skill (the common case: brainstorming→writing-plans) and (b) the one-shot `resume-skip` marker — when the resume path re-invokes writing-plans as the captured original skill, the marker is set and the skill skips the launch check once. Note the `Promoted-from` carve-out is effectively inert here (the launch offer always invokes `brainstorming`, so writing-plans is never promoted-launched); honor it defensively but the real guards are (a) and (b). The check is INDEPENDENT of `advisor_skip` (user-invited follow-through, not an advisory prompt).

- [ ] **Step 3: Drive the decision question sets at the Execution Handoff**

In the "## Product Advisory Pass" / "## Execution Handoff" flow, replace the ad-hoc fold-in presentation with driving the decision question sets over the eligibility list (pointer to spec § "The decision question sets"), applying transitions before dispatching the execution skill, then committing the backlog if dirty.

Also rewrite the **post-Handoff lifecycle-application paragraph** (~line 159): it still encodes the superseded three-outcome model ("accepted fold-ins `open → done` … dismissed `open → wontfix` … **everything else stays `open`**"). Apply the same rewrite as brainstorming (Task 5 Step 3 item 3): the FULL decision-outcome set per the decision table — fold-in → `done` + edit; keep-open → `kept-open · <date>`; own-brainstorm → `promoted`/`promoted-now · <date>`; dismiss → `wontfix` + reason; defer/undecided → leave `undecided`. Remove "everything else stays `open`"; preserve the `{k} folded in` reporting-contract line.

- [ ] **Step 4: Verify**

Run: `grep -n "Promoted-now launch check\|decision question\|resume-skip\|stage=plan" skills/writing-plans/SKILL.md`
Expected: present (including the `resume-skip` marker handling).

Run: `grep -c "everything else stays" skills/brainstorming/SKILL.md skills/writing-plans/SKILL.md`
Expected: `0` for both files (the superseded three-outcome lifecycle wording is gone).

- [ ] **Step 5: Commit**

```bash
git add skills/writing-plans/SKILL.md
git commit -m "feat(self-actuating-backlog): wire writing-plans (launch check, handoff decisions)"
```

---

### Task 7: Wire subagent-driven-development (run-start launch check)

**Files:**
- Modify: `skills/subagent-driven-development/SKILL.md`

- [ ] **Step 1: Find anchors**

Run: `grep -n "^## \|Pre-flight\|Product Advisory Pass\|finishing-a-development-branch" skills/subagent-driven-development/SKILL.md`
Expected: locate Pre-flight and the advisory/finishing sections. Read them.

- [ ] **Step 2: Add the run-start launch check**

Add the run-start `promoted-now` launch check to the Pre-flight (as a new numbered item, keeping the ordered list well-formed — mirror how the burndown/advisor skip items were inserted). On "brainstorm now," capture SDD's own original invocation and pass it with `PB-NNNN` into the launched brainstorm. SDD hosts the launch check only (no decision-gate — impl items are logged `undecided` and decided at a later spec/plan run or the sweep).

**Top-level detection (spec § "When the launch check runs (top-level detection)").** The check fires ONLY on a user-initiated top-level run. SDD's two operative suppression signals are: (a) invocation as a downstream transition of another Superpowers skill (the common case: writing-plans→SDD) and (b) the one-shot `resume-skip` marker — when the resume path re-invokes SDD as the captured original skill, the marker is set and SDD skips the launch check once. Note the `Promoted-from` carve-out is effectively inert here (the launch offer always invokes `brainstorming`, so SDD is never promoted-launched); honor it defensively but the real guards are (a) and (b). The check is INDEPENDENT of `advisor_skip` (user-invited follow-through, not an advisory prompt).

- [ ] **Step 3: Verify**

Run: `grep -n "Promoted-now launch check\|promoted-now\|resume-skip" skills/subagent-driven-development/SKILL.md`
Expected: present (including the `resume-skip` marker handling).

Run: `grep -cE "^[0-9]+\. " skills/subagent-driven-development/SKILL.md`
Expected: record; confirm the Pre-flight ordered list is still sequential after insertion (read it).

- [ ] **Step 4: Commit**

```bash
git add skills/subagent-driven-development/SKILL.md
git commit -m "feat(self-actuating-backlog): wire SDD run-start launch check"
```

---

## Chunk 3: Tests & docs

### Task 8: Add decision-state fixtures and manual-verification procedures

**Files:**
- Create: `tests/product-advisor/fixtures/decision-states-backlog.md`
- Modify: `tests/product-advisor/MANUAL-VERIFICATION.md`

- [ ] **Step 1: Write the decision-states fixture**

Write `tests/product-advisor/fixtures/decision-states-backlog.md` with one entry per decision state plus a legacy entry:

````markdown
# Product Backlog

Product-side ideas surfaced by the product-advisor across runs.
Status: open | done | wontfix. Do not delete entries — set status instead.

## PB-0001 — Undecided idea (fresh, never prompted)
- status: open
- decision: undecided
- summary: Undecided idea (fresh, never prompted)
- origin: impl · 2026-07-20 · plan "demo"
- value: A user who wants X can't currently do X.
- suggestion: Consider adding X.

## PB-0002 — Kept-open idea (deliberately muted)
- status: open
- decision: kept-open · 2026-07-21
- summary: Kept-open idea (deliberately muted)
- origin: spec · 2026-07-20 · spec "demo"
- value: A user who wants Y can't currently do Y.
- suggestion: Consider adding Y.

## PB-0003 — Promoted-later idea
- status: open
- decision: promoted · 2026-07-21
- summary: Promoted-later idea
- origin: spec · 2026-07-20 · spec "demo"
- value: A user who wants Z can't currently do Z.
- suggestion: Consider adding Z, as its own brainstorm.

## PB-0004 — Promoted-now idea (launch pending)
- status: open
- decision: promoted-now · 2026-07-21
- summary: Promoted-now idea (launch pending)
- origin: standalone · 2026-07-20 · manual
- value: A user who wants W can't currently do W.
- suggestion: Consider adding W, as its own brainstorm, soon.

## PB-0005 — Legacy entry (no decision field)
- status: open
- summary: Legacy entry (no decision field)
- origin: standalone · 2026-07-19 · manual
- value: A user who wants V can't currently do V.
- suggestion: Consider adding V.
````

- [ ] **Step 2: Verify the fixture**

Run: `grep -c "^## PB-" tests/product-advisor/fixtures/decision-states-backlog.md`
Expected: `5`.

Run: `grep -c "decision:" tests/product-advisor/fixtures/decision-states-backlog.md`
Expected: `4` (PB-0005 legacy has none).

- [ ] **Step 3: Add manual-verification procedures**

Append procedures to `tests/product-advisor/MANUAL-VERIFICATION.md` (renumber the `grep -cE "^## Procedure "` count check if present). Add procedures for: (a) each gate decision choice → correct transition; (b) defer/"Ask me later" leaves `undecided` (gate) or is a no-op (sweep revisit of PB-0004 preserves `promoted-now`); (c) `kept-open` (PB-0002) mention-only, no re-prompt; (d) legacy PB-0005 treated as `undecided`; (e) the standalone two-pass sweep (pass 1 all undecided, pass 2 optional revisit); (f) run-start `promoted-now` launch offer + recursion carve-out; (g) promotion close-out flip on spec convergence; (h) deferred-request resume offer at convergence; (i) gate cap: with 5+ eligible items at one gate, exactly the 4 highest-confidence are prompted and the rest stay `undecided`; (j) an `undecided` impl-origin item (PB-0001) DOES prompt when relevant at a later spec run; (k) an abandoned promotion (a `promoted`/`promoted-now` item never launched, or launched outside the offer) stays `open` under its `promoted`/`promoted-now` decision and resurfaces in the sweep's optional revisit pass; (l) **triage-only entry:** `/product-advisor triage` (or `stage=standalone, triage_only=true`) skips the deep pass and enters directly at the two-pass sweep, self-committing — no digest, no codebase deep-read.

Note: the `decision-states-backlog.md` fixture has only one `undecided`+legacy pair — procedure (i) may need a 5+-eligible fixture variant (e.g. `decision-states-backlog-cap.md` with 5 `undecided` entries) to exercise the cap; create it if so and include it in the commit.

- [ ] **Step 4: Verify**

Run: `grep -c "^## Procedure " tests/product-advisor/MANUAL-VERIFICATION.md`
Expected: the prior count + the number of procedures you added.

- [ ] **Step 5: Commit**

```bash
git add tests/product-advisor/fixtures/decision-states-backlog.md tests/product-advisor/MANUAL-VERIFICATION.md
git commit -m "test(self-actuating-backlog): decision-state fixtures + manual procedures"
```

---

### Task 9: Add the RELEASE-NOTES entry

**Files:**
- Modify: `RELEASE-NOTES.md`

- [ ] **Step 1: Read the top of the file**

Run: `head -20 RELEASE-NOTES.md`
Expected: confirm the top version entry format.

- [ ] **Step 2: Add an `## Unreleased` entry (or a `### ` subsection under the current top `## Unreleased` if one exists)**

Add a feature entry. If the top entry is already `## v5.0.8-btc.3 (…)` (released), add a new `## Unreleased — Self-Actuating Backlog` heading above it with a `### ` subsection:

```markdown
## Unreleased — Self-Actuating Backlog

### self-actuating-backlog — decisions come to the user

The product-advisor backlog is now self-actuating. At spec/plan gates the advisor
presents a decision question per relevant idea (fold-in / own-brainstorm / keep-open
/ dismiss / **ask-me-later**), driving the `open → done`/`wontfix`/stay-open
transition automatically — no hand-editing.

- New `decision:` backlog field (`undecided`/`kept-open`/`promoted`/`promoted-now`);
  missing = `undecided` (backward compatible).
- "Own brainstorm → now" surfaces a persisted, cross-session launch offer at the
  start of the next top-level run; "later" waits for the standalone sweep.
- The `/product-advisor` standalone run gains a two-pass triage sweep (the
  clear-house catch-all), so nothing rots.
- "Ask me later" defers without muting; a promoted item's launch preserves and
  offers to resume the user's original request.
```

- [ ] **Step 3: Verify**

Run: `grep -n "self-actuating-backlog\|Self-Actuating Backlog" RELEASE-NOTES.md`
Expected: at least one match near the top.

- [ ] **Step 4: Commit**

```bash
git add RELEASE-NOTES.md
git commit -m "docs(self-actuating-backlog): add RELEASE-NOTES entry"
```

---

## Final verification (whole feature)

- [ ] **Step 1: All four surfaces reference the launch check / decisions**

Run: `for f in product-advisor brainstorming writing-plans subagent-driven-development; do echo "== $f =="; grep -c "promoted-now\|decision question\|Decision question\|launch check" skills/$f/SKILL.md; done`
Expected: each ≥1.

- [ ] **Step 2: The agent is untouched (the command DOES change — triage entry)**

Run: `git diff --name-only <diff_base> HEAD | grep -q "agents/product-advisor.md" && echo "AGENT TOUCHED (should not be)" || echo "agent untouched (correct)"`
Expected: `agent untouched (correct)`.

Run: `git diff --name-only <diff_base> HEAD | grep -q "commands/product-advisor.md" && echo "command changed (correct — triage entry)" || echo "command unchanged (MISSING triage entry)"`
Expected: `command changed (correct — triage entry)`.

- [ ] **Step 3: Backlog not bulk-migrated**

Run: `git diff --name-only <diff_base> HEAD | grep -q "docs/superpowers/product-backlog.md" && echo "backlog changed — confirm it is only real decision writes, not a bulk decision-field migration" || echo "backlog unchanged (fine)"`
Expected: unchanged, or changed only by genuine decision writes during testing — never a bulk field-migration of existing entries.

- [ ] **Step 4: Decision field consistency across skill and fixture**

Run: `grep -h "decision:" skills/product-advisor/SKILL.md tests/product-advisor/fixtures/decision-states-backlog.md | grep -oE "undecided|kept-open|promoted-now|promoted" | sort -u`
Expected: the four state names appear and match the spec's vocabulary exactly.

- [ ] **Step 5: Run the manual verification** (gated, on-demand)

Follow `tests/product-advisor/MANUAL-VERIFICATION.md` — the new decision-flow procedures — in a fresh session. Interactive `AskUserQuestion` flows are not CI-automatable; this is the real coverage.
