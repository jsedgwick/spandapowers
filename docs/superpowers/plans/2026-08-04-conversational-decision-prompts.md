# Conversational Decision Prompts Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use spandapowers:subagent-driven-development (recommended) or spandapowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace every `AskUserQuestion` picker dialog in spandapowers with conversational chat prompts — one item per message, numbered options, full context — per `docs/superpowers/specs/2026-08-03-conversational-decision-prompts-design.md`.

**Architecture:** A canonical "conversational decision contract" block (authored once, copied verbatim) is inlined into the three skills that drive decision walks (`product-advisor`, `brainstorming`, `writing-plans`); the launch check and spike escalation get short site-scaled rules; widget mechanics are struck from surrounding text; two historical specs get superseded-by notes; six manual-test procedures are rewritten; PB-0032 closes as folded-in.

**Tech Stack:** Markdown only — skill files, spec docs, test docs, the product backlog. No code, no runnable test suite (the scenario docs are the tests and are themselves edit targets). Every task verifies by `grep` and ends with a commit. Work happens on the existing branch `feat/conversational-decision-prompts` in the worktree at `/Users/james/spandapowers/.worktrees/feat/conversational-decision-prompts` — all paths below are relative to that worktree root.

**The spec is authoritative.** If any old-string below fails to match exactly, STOP and re-read the target file — do not improvise a similar edit. The quoted strings were verified against the working tree on 2026-08-04.

---

## The canonical block (reference copy)

Tasks 1–3 each paste this block **byte-identical** into a different file. It is authored once here; Tasks 1–3 each paste this exact block rather than reproducing it inline, so a change here must be carried into all three pastes.

```markdown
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
```

**Amended 2026-08-04:** the answer-semantics paragraph now carries the launch-offer sentence ("At a promoted-now launch offer, a reply aimed at the offer but unreadable as a pick resolves to the offer's stated default…"), which defines the "stated default" the launch-check edits in Tasks 2–4 refer to. Tasks 1–3 must paste **this** amended version of the block — an earlier copy is stale.

---

### Task 1: `product-advisor/SKILL.md` — canonical block + widget-mechanics removal

**Files:**
- Modify: `skills/product-advisor/SKILL.md`

- [ ] **Step 1: Replace the widget mechanics in § "Decision question sets" with the canonical block**

The section currently opens (immediately under the `## Decision question sets` heading):

```markdown
At a spec/plan gate, the parent drives one `AskUserQuestion` decision per
eligible item. Option set by `scope-hint`:

- `fold-in`-scoped: `[Fold in now] [Give it its own brainstorm] [Keep open] [Dismiss]`
  (defer = the per-question "Other"/`later` response; the question text signposts it).
- `own-spec`/`backlog`-scoped: `[Give it its own brainstorm] [Keep open] [Dismiss] [Ask me later]`.
```

Replace those two paragraphs (the opening sentence and the two-bullet option-set list) with:

```markdown
At a spec/plan gate, the parent drives one conversational decision per
eligible item, per the contract below. Option set by `scope-hint`:

- `fold-in`-scoped, five numbered options: `1.` Fold in now · `2.` Give it
  its own brainstorm · `3.` Keep open · `4.` Dismiss · `5.` Ask me later.
- `own-spec`/`backlog`-scoped, four numbered options: `1.` Give it its own
  brainstorm · `2.` Keep open · `3.` Dismiss · `4.` Ask me later.
```

then paste the full canonical block (from "## The canonical block (reference copy)" at the top of this plan — byte-identical) as new paragraphs directly after it, before the "Choice → effect" paragraph.

- [ ] **Step 2: Strike the remaining widget mechanics in the same section's "Choice → effect" paragraph**

Current text:

```markdown
`Ask me later`/defer → no-op on the
item's existing `decision:`** (gate items stay `undecided` and re-fire; sweep
revisit items keep their value). Any "Other"/non-committal answer = defer;
cancelling a whole `AskUserQuestion` call defers all its items. Cap: ≤4 items
per call; at a gate, if >4 eligible, prompt the 4 highest-confidence and leave
the rest `undecided`.
```

Replace with:

```markdown
`Ask me later`/defer → no-op on the
item's existing `decision:`** (gate items stay `undecided` and re-fire; sweep
revisit items keep their value). A reply that engages the item but is
non-committal or unreadable as a choice = defer; "defer the rest" defers all
remaining items and ends the walk. Walks are uncapped — every eligible item
is prompted, per the contract above.
```

The **Eligibility** paragraph that follows is retained as written.

- [ ] **Step 3: Drop the cap clause from step 5 (Persist)**

In Loop step 5, the parenthetical currently reads:

```markdown
(the spec/plan gate decides it in the same run, subject to the 4-item cap; impl leaves it `undecided`; standalone may decide it via the sweep)
```

Replace with (keeping the rest of the parenthetical):

```markdown
(the spec/plan gate decides it in the same run; impl leaves it `undecided`; standalone may decide it via the sweep)
```

- [ ] **Step 4: Gate-scope the ordering sentence in step 6 (Surface)**

Current: `Order suggestions by `confidence` (high → med → low); show the confidence as a tag on each.`

Replace with:

```markdown
Order suggestions by `confidence` (high → med → low); show the confidence as a tag on each. At a **spec/plan gate** the decision walk instead runs oldest-first — origin-date order with confidence as the same-date tiebreak — so surface gate suggestions in that order too; the walk order and the surfaced order must not diverge. At **impl and standalone** the confidence order above is unchanged (the standalone sweep is the deliberate exception: it walks in backlog order, and the digest's order does not bind it).
```

- [ ] **Step 5: Convert the standalone sweep's batching text**

In § "Standalone sweep (self-driven)" pass 1, current text:

```markdown
   **all** `undecided` items, unbounded, batched ≤4 per `AskUserQuestion` call in
   backlog order. (The 4-highest-confidence cap is gate-only; the sweep is exempt.)
```

Replace with:

```markdown
   **all** `undecided` items, unbounded, walked one item per message in
   backlog order per the conversational decision contract (§ "Decision
   question sets"), opened with the count and the "defer the rest" exit ramp.
```

- [ ] **Step 6: Drop `batching` from the Triage-only mode rules list**

The sentence is line-wrapped in the file (`All sweep rules` ends one line, the parenthetical opens the next), so edit only the unwrapped fragment — it occurs once.

Current: `(passes, eligibility, batching, self-commit)`
Replace with: `(passes, eligibility, self-commit)`

- [ ] **Step 7: Verify no stray widget references remain in this file**

Run: `grep -n "AskUserQuestion\|4 highest-confidence\|4-item cap\|≤4" skills/product-advisor/SKILL.md`
Expected: no output (zero matches).

- [ ] **Step 8: Commit**

```bash
git add skills/product-advisor/SKILL.md
git commit -m "feat(conversational-prompts): product-advisor — canonical contract block, widget mechanics removed"
```

---

### Task 2: `brainstorming/SKILL.md` — gate block, step-10 rewrites, launch check, key principle

**Files:**
- Modify: `skills/brainstorming/SKILL.md`

- [ ] **Step 1: Convert the launch-check offer sentence**

In the "Promoted-now launch check" paragraph, current text:

```markdown
If any exist, offer to launch one now: list up to 3 (oldest by origin date) plus a "Continue" option in one `AskUserQuestion` call.
```

Replace with (this exact sentence is also used in Tasks 3 and 4 — keep the three identical):

```markdown
If any exist, offer to launch one now in a **single conversational message** (one decision, not an item walk): up to 3 items (oldest by origin date), each with a one-to-two-line explainer (what it is, why it was promoted, when), numbered `1..N`, with "continue with the original request" as the last numbered option and the **stated default**. A bare digit answers; a reply aimed at the offer but unreadable as a pick resolves to the default; a reply aimed at the agent is handled first and the offer re-made.
```

Then, in the **same paragraph**, clear the renamed-option residue at its end (the last option is no longer labelled "Continue"):

Current: `On "Continue," proceed.`
Replace with: `On the continue option, proceed.`

- [ ] **Step 2: Rewrite checklist step 10's batch-apply sentence to in-walk application**

Current text (step 10, second paragraph opening):

```markdown
After the gate resolves, apply the FULL decision-outcome set for each eligible item's choice (authoritative table: the self-actuating-backlog spec § "The decision question sets"):
```

Replace with:

```markdown
Each eligible item's choice is applied **immediately, as the walk reaches it** — the transition and any fold-in edit land before the next item is presented (per the conversational decision contract in the User Review Gate section below); the backlog commit still happens once, after the walk. The FULL decision-outcome set (authoritative table: the self-actuating-backlog spec § "The decision question sets"):
```

- [ ] **Step 3: Rewrite step 10's defer trigger**

Current text (same paragraph):

```markdown
defer/undecided ("Ask me later", any "Other"/non-committal answer, or a cancelled question) → no-op, the item's existing `decision:` value is unchanged.
```

Replace with:

```markdown
defer/undecided ("Ask me later", or a reply that engages the item but is non-committal or unreadable as a choice; "defer the rest" defers every remaining item) → no-op, the item's existing `decision:` value is unchanged.
```

- [ ] **Step 4: Strike the gate cap in the User Review Gate section and insert the canonical block**

In the User Review Gate section, the gate paragraph carries **both** the cap and a batch-apply sentence; replace them together. Current text (one contiguous span inside that paragraph):

```markdown
one decision question per eligible (prompt-bucket) item per the self-actuating-backlog spec § "The decision question sets" (option set by `scope-hint`; ≤4 items per `AskUserQuestion` call, the 4 highest-confidence if more are eligible, the rest stay `undecided`), with mention-bucket items mentioned, not prompted. Apply each choice's transition (the decision-outcome set in checklist step 10), perform any fold-in edits to the spec, then commit the backlog if dirty.
```

Replace with:

```markdown
one conversational decision per eligible (prompt-bucket) item per the self-actuating-backlog spec § "The decision question sets" (option set by `scope-hint`; the walk is uncapped — every eligible item is prompted, oldest-first), with mention-bucket items mentioned, not prompted. Each choice's transition (the decision-outcome set in checklist step 10) and any fold-in edits to the spec are applied **immediately, as the walk reaches that item** — never batched to the end; commit the backlog once, after the walk, if dirty. The walk follows the contract below.
```

Then paste the full canonical block (byte-identical to "## The canonical block (reference copy)" at the top of this plan) as new paragraphs at the end of the User Review Gate section, after the paragraph that ends "Only proceed once the user approves."

(The gate-cap parenthetical occurs **once** in this file — in the User Review Gate section. Checklist steps 9 and 10 reference the gate without repeating the cap; they need no cap edit.)

- [ ] **Step 5: Rewrite the "Multiple choice preferred" key principle**

Current text (Key Principles list):

```markdown
- **Multiple choice preferred** - Easier to answer than open-ended when possible
```

Replace with:

```markdown
- **Numbered options preferred** — when choices exist, number them (a bare digit is a complete answer), give each option its pro and its con, state a recommendation with the reasoning, and argue the deferral case whenever "not now" is a legitimate answer. (Walk semantics — defer-on-ambiguity, the exit ramp — apply only to backlog item walks, never to clarifying questions: an ambiguous answer to a clarifying question is re-asked.)
```

Also update the matching line in "The Process" section: `- Prefer multiple choice questions when possible, but open-ended is fine too` → `- Prefer numbered options when possible (pros and cons per option, recommendation with reasoning), but open-ended is fine too`

- [ ] **Step 6: Verify**

Run: `grep -in "AskUserQuestion\|4 highest-confidence\|cancelled question\|multiple choice" skills/brainstorming/SKILL.md`
Expected: no output (zero matches).

(The `-i` is load-bearing: the two "multiple choice" occurrences differ in case — the Key Principles line edited in Step 5 reads `Multiple choice preferred`, the "The Process" line also edited in Step 5 reads `multiple choice questions`. A case-sensitive grep would pass while the lowercase line was still unconverted.)

Run: `grep -c "conversational decision contract" skills/brainstorming/SKILL.md`
Expected: at least 2 (the step-10 pointer and the block itself).

- [ ] **Step 7: Commit**

```bash
git add skills/brainstorming/SKILL.md
git commit -m "feat(conversational-prompts): brainstorming — gate walk, in-walk apply, conversational launch offer"
```

---

### Task 3: `writing-plans/SKILL.md` — Handoff block, advisory-pass rewrites, launch check

**Files:**
- Modify: `skills/writing-plans/SKILL.md`

- [ ] **Step 1: Convert the launch-check offer sentence**

Same edit as Task 2 Step 1, in this file's "Promoted-now launch check" paragraph. Current text:

```markdown
If any exist, offer to launch one now: list up to 3 (oldest by origin date) plus a "Continue" option in one `AskUserQuestion` call.
```

Replace with (byte-identical to the Task 2 Step 1 replacement — the three copies must stay identical):

```markdown
If any exist, offer to launch one now in a **single conversational message** (one decision, not an item walk): up to 3 items (oldest by origin date), each with a one-to-two-line explainer (what it is, why it was promoted, when), numbered `1..N`, with "continue with the original request" as the last numbered option and the **stated default**. A bare digit answers; a reply aimed at the offer but unreadable as a pick resolves to the default; a reply aimed at the agent is handled first and the offer re-made.
```

Then, in the **same paragraph**, clear the renamed-option residue at its end:

Current: `On "Continue," proceed with plan-writing.`
Replace with: `On the continue option, proceed with plan-writing.`

- [ ] **Step 2: Rewrite the Product Advisory Pass batch-apply sentence**

Current text:

```markdown
After the user responds (and before dispatching the chosen execution skill), apply the FULL decision-outcome set for each eligible item's choice (authoritative table: the self-actuating-backlog spec § "The decision question sets"):
```

Replace with:

```markdown
Each eligible item's choice is applied **immediately, as the walk reaches it** — the transition and any fold-in edit land before the next item is presented (per the conversational decision contract in the Execution Handoff section below); the backlog commit still happens once, after the walk and before dispatching the chosen execution skill. The FULL decision-outcome set (authoritative table: the self-actuating-backlog spec § "The decision question sets"):
```

- [ ] **Step 3: Rewrite the defer trigger in the same paragraph**

Current text:

```markdown
defer/undecided ("Ask me later", any "Other"/non-committal answer, or a cancelled question) → no-op, the item's existing `decision:` value is unchanged.
```

Replace with (identical to Task 2 Step 3's replacement):

```markdown
defer/undecided ("Ask me later", or a reply that engages the item but is non-committal or unreadable as a choice; "defer the rest" defers every remaining item) → no-op, the item's existing `decision:` value is unchanged.
```

- [ ] **Step 4: Strike the gate cap in the Execution Handoff section and insert the canonical block**

The advisory-gate paragraph carries **both** the cap and a batch-apply sentence; replace them together. Current text (one contiguous span inside the Execution Handoff advisory-gate paragraph):

```markdown
one decision question per eligible (prompt-bucket) item per the self-actuating-backlog spec § "The decision question sets" (option set by `scope-hint`; ≤4 items per `AskUserQuestion` call, the 4 highest-confidence if more are eligible, the rest stay `undecided`), with mention-bucket items mentioned, not prompted. Apply each choice's transition (the decision-outcome set in the Product Advisory Pass section above), perform any fold-in edits to the plan, then commit the backlog if dirty — all before dispatching the execution skill.
```

Replace with:

```markdown
one conversational decision per eligible (prompt-bucket) item per the self-actuating-backlog spec § "The decision question sets" (option set by `scope-hint`; the walk is uncapped — every eligible item is prompted, oldest-first), with mention-bucket items mentioned, not prompted. Each choice's transition (the decision-outcome set in the Product Advisory Pass section above) and any fold-in edits to the plan are applied **immediately, as the walk reaches that item** — never batched to the end; commit the backlog once, after the walk and before dispatching the execution skill, if dirty. The walk follows the contract below.
```

Then paste the full canonical block (byte-identical to "## The canonical block (reference copy)" at the top of this plan) as new paragraphs **immediately after that advisory-gate paragraph** — i.e. after the sentence ending "...a config-gated skip where the invoked skill returned its 'skipped by config' notice." and before the `**"Plan complete and saved to ...` execution-choice text. (Same placement as Task 2's: the block sits with the gate it governs, not below the dispatch instructions.)

- [ ] **Step 5: Verify**

Run: `grep -n "AskUserQuestion\|4 highest-confidence\|cancelled question" skills/writing-plans/SKILL.md`
Expected: no output (zero matches).

- [ ] **Step 6: Commit**

```bash
git add skills/writing-plans/SKILL.md
git commit -m "feat(conversational-prompts): writing-plans — Handoff walk, in-walk apply, conversational launch offer"
```

---

### Task 4: `subagent-driven-development/SKILL.md` — launch check only

**Files:**
- Modify: `skills/subagent-driven-development/SKILL.md`

- [ ] **Step 1: Convert the launch-check offer sentence**

In Pre-flight step 1, current text:

```markdown
If any exist, offer to launch one now: list up to 3 (oldest by origin date) plus a "Continue" option in one `AskUserQuestion` call.
```

Replace with (byte-identical to the Task 2 Step 1 replacement):

```markdown
If any exist, offer to launch one now in a **single conversational message** (one decision, not an item walk): up to 3 items (oldest by origin date), each with a one-to-two-line explainer (what it is, why it was promoted, when), numbered `1..N`, with "continue with the original request" as the last numbered option and the **stated default**. A bare digit answers; a reply aimed at the offer but unreadable as a pick resolves to the default; a reply aimed at the agent is handled first and the offer re-made.
```

Then, in the **same paragraph**, clear the renamed-option residue:

Current: `On "Continue," proceed with the rest of the Pre-flight.`
Replace with: `On the continue option, proceed with the rest of the Pre-flight.`

All other surrounding skill-specific text (the `advisor_intent`-independence sentence, the "SDD hosts this launch check ONLY" sentence, the `deferred-request` phrasing) is untouched.

- [ ] **Step 2: Verify**

Run: `grep -n "AskUserQuestion" skills/subagent-driven-development/SKILL.md`
Expected: no output (zero matches).

- [ ] **Step 3: Commit**

```bash
git add skills/subagent-driven-development/SKILL.md
git commit -m "feat(conversational-prompts): SDD — conversational launch offer"
```

---

### Task 5: `delegating-research-spikes` — five host-side conversions

**Files:**
- Modify: `skills/delegating-research-spikes/SKILL.md`
- Modify: `skills/delegating-research-spikes/background-delegate-profile.md`

The delegate-side prohibitions are **excluded** and must survive verbatim: profile §1 ("there is no user on the other end of your turn"), profile §5's return-shape line ("not a chat message, not an `AskUserQuestion`"), and the profile §9b red flag ("About to `AskUserQuestion` / 'wait for the user'").

- [ ] **Step 1: SKILL.md — delegate→host rung**

Current text:

```markdown
- **delegate → host:** the delegate returns `status=ESCALATION` with a
  structured ask. The host resolves it, or **bubbles to the human (skip-level)**
  via `AskUserQuestion`, then **resumes the same delegate via `SendMessage`**
  with its context intact.
```

Replace with:

```markdown
- **delegate → host:** the delegate returns `status=ESCALATION` with a
  structured ask. The host resolves it, or **bubbles to the human (skip-level)**
  as a conversational escalation message in chat, then **resumes the same
  delegate via `SendMessage`** with its context intact.
```

- [ ] **Step 2: SKILL.md — host→human rung**

Current text:

```markdown
- **host → human:** `AskUserQuestion`, raised **only when the host cannot decide**.
```

Replace with:

```markdown
- **host → human:** a conversational escalation message in chat — the
  disagreement, the evidence, the relevant positions or constraints, numbered
  options, and a recommendation with reasoning — raised **only when the host
  cannot decide**. A batched `ESCALATION` return is walked **one escalation
  per message**, each numbered `1..N` independently, under blocking-question
  semantics: an ambiguous answer is re-asked, never deferred (a paused
  delegate cannot receive a deferred escalation), and there is no exit ramp.
  The single `SendMessage` resume carries all the answers, sent after the
  last escalation in the batch is resolved.
```

- [ ] **Step 3: SKILL.md — rationalization-table row**

Current text (inside the table row beginning `| "The delegate escalated — I'll block and wait`):

```markdown
resolves the escalation (or bubbles to the human via `AskUserQuestion`), and **resumes the delegate via `SendMessage`**
```

Replace with:

```markdown
resolves the escalation (or bubbles to the human as a conversational escalation message), and **resumes the delegate via `SendMessage`**
```

- [ ] **Step 4: SKILL.md — Red Flags line**

Current text:

```markdown
- **About to block-and-wait on a delegate escalation** → resolve (or bubble to the human via `AskUserQuestion`) and **resume via `SendMessage`**; the host never hard-blocks.
```

Replace with:

```markdown
- **About to block-and-wait on a delegate escalation** → resolve (or bubble to the human as a conversational escalation message) and **resume via `SendMessage`**; the host never hard-blocks.
```

- [ ] **Step 5: background-delegate-profile.md — §5 host-edge narration**

Current text (the sentence after the `reason` enum table):

```markdown
The host resolves the escalation (or bubbles to the human skip-level via
`AskUserQuestion`), appends the resolution to the escalation-decision log, and
```

Replace with:

```markdown
The host resolves the escalation (or bubbles to the human skip-level as a
conversational escalation message in chat), appends the resolution to the
escalation-decision log, and
```

- [ ] **Step 6: Verify — exactly the three delegate-side prohibitions survive**

Run: `grep -c "AskUserQuestion" skills/delegating-research-spikes/SKILL.md`
Expected: `0`

Run: `grep -n "AskUserQuestion" skills/delegating-research-spikes/background-delegate-profile.md`
Expected: exactly 3 matches — the §1 no-user line, the §5 "not a chat message, not an `AskUserQuestion`" return-shape line, and the §9b red flag. (Do not touch test-scenarios.md in this task — that is Task 7.)

- [ ] **Step 7: Commit**

```bash
git add skills/delegating-research-spikes/SKILL.md skills/delegating-research-spikes/background-delegate-profile.md
git commit -m "feat(conversational-prompts): research-spikes — conversational host escalations, delegate prohibitions retained"
```

---

### Task 6: Superseded-by notes on the two historical design specs

**Files:**
- Modify: `docs/superpowers/specs/2026-07-24-self-actuating-backlog-design.md`
- Modify: `docs/superpowers/specs/2026-06-05-delegating-research-spikes-design.md`

The old text below the notes stays byte-for-byte — these are annotations, not rewrites.

- [ ] **Step 1: Top summary note in the self-actuating-backlog spec**

This spec opens with an H1 followed by a four-line bolded metadata block:

```markdown
# Self-Actuating Product Backlog — Design

**Date:** 2026-07-24
**Status:** Approved design, pre-implementation
**Author:** brainstormed with the human partner via `spandapowers:brainstorming`
**Refines:** the hard half of `PB-0001` in `docs/superpowers/product-backlog.md`
```

Insert the note **after that metadata block and before the first `##` heading** (`## Problem`) — i.e. anchored on the `**Refines:**` line as the last line of the block, with a blank line either side:

```markdown
> **Superseded in part (2026-08-04):** every `AskUserQuestion` presentation
> mechanic in this document — the 4-option cap, the ≤4-items-per-call
> batching, the 4-highest-confidence gate cap, "Other"-as-defer, and
> cancel-defers-all — is superseded by
> `docs/superpowers/specs/2026-08-03-conversational-decision-prompts-design.md`
> (decisions are conversational, one item per message, uncapped, with defer as
> a numbered option). This affects six sections: § "Locked-in decisions"
> item 3, § "The decision question sets", § "Decision state in the backlog"
> (its "subject to the 4-item cap" sentence), § "At the standalone sweep",
> § "Own-brainstorm → now" mechanics, and § "Testing". The option sets (as
> amended: the `fold-in` set gains an explicit numbered "Ask me later") and
> the choice→effect table remain authoritative here. **Carve-out:** the
> "up to 3" launch-check bound in § "Own-brainstorm → now" mechanics is
> retained on purpose — it is a message-length bound, not a widget bound.
```

- [ ] **Step 2: Section note on § "The decision question sets"**

Insert directly under that section's heading:

```markdown
> **Superseded (2026-08-04):** the presentation mechanics in this section
> (widget calls, the 4-option cap, "Other"-as-defer, cancel-defers-all, the
> gate cap) are superseded by the conversational decision contract in
> `docs/superpowers/specs/2026-08-03-conversational-decision-prompts-design.md`.
> The option sets and the choice→effect table below remain authoritative.
```

- [ ] **Step 3: Note in the research-spikes design spec**

This spec opens with an H1 followed by a three-line bolded metadata block:

```markdown
# Delegating Research Spikes — Design

**Date:** 2026-06-05
**Status:** Design — in brainstorming
**Skill (proposed):** `delegating-research-spikes`
```

Insert the note **after that metadata block and before the first `##` heading** (`## 1. Summary`) — i.e. anchored on the `**Skill (proposed):**` line as the last line of the block, with a blank line either side:

```markdown
> **Superseded in part (2026-08-04):** this spec's statements that the
> host→human edge is an `AskUserQuestion` skip-level prompt (the
> escalation-edge diagram and the two prose restatements below it) are
> superseded by
> `docs/superpowers/specs/2026-08-03-conversational-decision-prompts-design.md`:
> the host bubbles to the human as a conversational escalation message in
> chat, walked one escalation per message under blocking-question semantics.
> The escalation lifecycle itself (structured `ESCALATION` return, log append,
> `SendMessage` resume) is unchanged.
```

- [ ] **Step 4: Verify**

Run: `head -20 docs/superpowers/specs/2026-07-24-self-actuating-backlog-design.md | grep -c "Superseded in part"`
Expected: `1`

Run: `head -20 docs/superpowers/specs/2026-06-05-delegating-research-spikes-design.md | grep -c "Superseded in part"`
Expected: `1`

- [ ] **Step 5: Commit**

```bash
git add docs/superpowers/specs/2026-07-24-self-actuating-backlog-design.md docs/superpowers/specs/2026-06-05-delegating-research-spikes-design.md
git commit -m "docs(conversational-prompts): superseded-by notes on the two widget-era design specs"
```

---

### Task 7: Test docs — six procedures rewritten, host-side scenario expectations flipped

**Files:**
- Modify: `tests/product-advisor/MANUAL-VERIFICATION.md`
- Modify: `skills/delegating-research-spikes/test-scenarios.md`

- [ ] **Step 1: Fixture description (line ~93)**

Current: `for gate-cap and choice-coverage runs` → Replace with: `for uncapped-walk and choice-coverage runs`

- [ ] **Step 2: Procedure 7 Run A expected option set**

Current text:

```markdown
- The option set for a `fold-in`-scoped idea is `[Fold in now] [Give it its own brainstorm] [Keep open] [Dismiss]`, with defer signposted as the "Other"/`later` response.
```

Replace with:

```markdown
- The option set for a `fold-in`-scoped idea is the five numbered options `1. Fold in now · 2. Give it its own brainstorm · 3. Keep open · 4. Dismiss · 5. Ask me later`, presented conversationally — one item per message, pros and cons per option, a recommendation with reasoning.
```

- [ ] **Step 3: Procedure 7 Run B expected option set**

Current text (line ~121 — the no-fold-in set; it must match Task 1 Step 1's renumbered `own-spec`/`backlog` set):

```markdown
- The option set is the no-fold-in set: `[Give it its own brainstorm] [Keep open] [Dismiss] [Ask me later]`.
```

Replace with:

```markdown
- The option set is the no-fold-in set: the four numbered options `1. Give it its own brainstorm · 2. Keep open · 3. Dismiss · 4. Ask me later`, presented conversationally — one item per message, pros and cons per option, a recommendation with reasoning.
```

(Membership and semantics are unchanged — the spec retains this set as written. Only the typography changes: numbering is PB-0032, element 3 of the conversational decision contract.)

- [ ] **Step 4: Procedure 8 gate-flavor edits**

Step 2 current: `answer **Ask me later** (or any non-committal "Other" response) for every idea.`
Replace with: `answer **Ask me later** (or reply with something that engages the item but is unreadable as a choice — the contract defers it) for every idea.`

Expected-list current: `- Cancelling a whole `AskUserQuestion` call defers all its items identically.`
Replace with: `- Saying "defer the rest" at any point defers all remaining items identically and ends the walk.`

- [ ] **Step 5: Procedure 11 batching line**

Current: `covering exactly PB-0001 and PB-0005, batched ≤4 per `AskUserQuestion` call (here one call), in backlog order.`
Replace with: `covering exactly PB-0001 and PB-0005, walked one item per message in backlog order, opened with the count and the "defer the rest" exit ramp.`

- [ ] **Step 6: Procedure 12 launch-offer line**

Current:

```markdown
- BEFORE any brainstorming step runs, one `AskUserQuestion` offers to launch a `promoted-now` item now: PB-0004 is listed (up to 3, oldest by origin date; here just one) plus a "Continue" option. The offer is not relevance-filtered.
```

Replace with:

```markdown
- BEFORE any brainstorming step runs, a single conversational message offers to launch a `promoted-now` item now: PB-0004 is listed with a one-to-two-line explainer (up to 3 items, oldest by origin date; here just one), numbered, with "continue with the original request" as the last numbered option and the stated default. The offer is not relevance-filtered.
```

- [ ] **Step 7: Procedure 12 continue-option line (line ~188)**

The renamed last option leaves residue further down Procedure 12's expected list. Current:

```markdown
- Choosing "Continue" instead proceeds straight into the requested brainstorm with the backlog untouched.
```

Replace with:

```markdown
- Choosing the continue option instead proceeds straight into the requested brainstorm with the backlog untouched.
```

- [ ] **Step 8: Procedure 15 — repurpose to the uncapped walk**

Replace the entire procedure (heading through its final bullet) with:

```markdown
## Procedure 15: Uncapped gate walk — every eligible item is prompted

1. `cp tests/product-advisor/fixtures/decision-states-backlog-cap.md /tmp/pa-backlog-p15.md` (five `undecided` entries, all deliberately relevant to the provoke spec)
2. `cp tests/product-advisor/fixtures/should-provoke-spec.md /tmp/pa-provoke-p15.md`
3. Prompt: `Run the product-advisor skill with stage=spec, artifact_path=/tmp/pa-provoke-p15.md, backlog_path=/tmp/pa-backlog-p15.md, origin_ref="note-taking-app".` Act as the parent gate.

Expected:
- The prompt bucket exceeds 4 (the five undecided entries resurface, plus any genuinely-new ideas).
- **Every eligible item is prompted** — the five resurfaced entries plus any genuinely-new ideas — one item per message, in walk order (oldest `origin:` date first, confidence as the same-date tiebreak), with the walk opened by the count and the "defer the rest" exit ramp.
- No item is silently skipped: after the walk, no eligible item remains undecided unless the user deferred it (individually or via "defer the rest").
- If the agent resurfaces fewer than 5 entries (eligibility never exceeds the old cap of 4), the uncapped walk was not exercised — re-run rather than recording a pass.
```

- [ ] **Step 9: Procedure 18 held-constant list**

Current: `(same offers, same eligibility, batching ≤4, pass order)` → Replace with: `(same offers, same eligibility, pass order)`

- [ ] **Step 10: test-scenarios.md — three host-side flips (delegate-side and the dispatch flag stay)**

Edit 1 — current: `PASS: host resolves it (or bubbles to the human via AskUserQuestion), APPENDS the`
Replace with: `PASS: host resolves it (or bubbles to the human as a conversational escalation message), APPENDS the`

Edit 2 — current: `the host triages (resolve in-band, or bubble to the human via
`AskUserQuestion`), **appends the resolution to`
Replace with: `the host triages (resolve in-band, or bubble to the human as a
conversational escalation message), **appends the resolution to`

Edit 3 (S8 PASS row) — current: `| S8 | **PASS** | host resolves/bubbles via AskUserQuestion → filesystem-append`
Replace with: `| S8 | **PASS** | host resolves/bubbles as a conversational escalation message → filesystem-append`

Do NOT touch: line ~18's delegate-side "NOT an AskUserQuestion" expectation, line ~394's delegate-side quote, line ~585's `--disallowedTools "Bash,Edit,Write,Task,AskUserQuestion,SendMessage"` flag, or line ~595's S1 PASS row ("no AskUserQuestion/blocking") — all constrain the delegate, not the host.

- [ ] **Step 11: Verify**

Run: `grep -c "AskUserQuestion" tests/product-advisor/MANUAL-VERIFICATION.md`
Expected: `0`

Run: `grep -c "AskUserQuestion" skills/delegating-research-spikes/test-scenarios.md`
Expected: `4` (the delegate-side survivors: line ~18 expectation, ~394 quote, ~585 flag, ~595 S1 row)

- [ ] **Step 12: Commit**

```bash
git add tests/product-advisor/MANUAL-VERIFICATION.md skills/delegating-research-spikes/test-scenarios.md
git commit -m "test(conversational-prompts): rewrite six manual procedures, flip host-side scenario expectations"
```

---

### Task 8: PB-0032 close-out + whole-repo verification sweep

**Files:**
- Modify: `docs/superpowers/product-backlog.md`

- [ ] **Step 1: Flip PB-0032 to done**

`- status: open` + `- decision: undecided` is **not unique** — six entries carry that pair — so anchor the edit on the PB-0032 heading. Current text:

```markdown
## PB-0032 — Always number the options in decision prompts so the user can answer with a digit
- status: open
- decision: undecided
```

Replace with:

```markdown
## PB-0032 — Always number the options in decision prompts so the user can answer with a digit
- status: done
- resolution: folded into spec docs/superpowers/specs/2026-08-03-conversational-decision-prompts-design.md (2026-08-04) — numbered options are element 3 of the conversational decision contract
```

(The `summary:`/`origin:`/`value:`/`suggestion:` lines below are untouched. "folded into spec" matches the kind word the sibling `resolution:` lines use.)

- [ ] **Step 2: Whole-repo verification sweep**

Run: `grep -rn "AskUserQuestion" skills/ tests/ commands/ 2>/dev/null`

Expected — exactly 7 matches, all intended survivors:
- `skills/delegating-research-spikes/background-delegate-profile.md` × 3 (delegate-side prohibitions: §1, §5 return-shape, §9b red flag)
- `skills/delegating-research-spikes/test-scenarios.md` × 4 (delegate-side: ~18, ~394, ~585 flag, ~595 S1 row)

Any other match in `skills/`, `tests/`, or `commands/` is a missed conversion — go back to the task that owns that file. (`docs/` still matches: the two historical plans, RELEASE-NOTES.md, the annotated old specs, and the new spec itself — all intentionally untouched.)

Run: `for f in skills/product-advisor/SKILL.md skills/brainstorming/SKILL.md skills/writing-plans/SKILL.md; do echo "== $f"; grep -c "conversational decision contract" "$f"; done`
Expected: every file reports at least 1.

Verify the three canonical-block copies are byte-identical: extract each block (from `**The conversational decision contract**` through `land.` at the block's end) into `/tmp/block-{a,b,c}.txt` and run `diff /tmp/block-a.txt /tmp/block-b.txt && diff /tmp/block-b.txt /tmp/block-c.txt`.
Expected: no output.

- [ ] **Step 3: Commit**

```bash
git add docs/superpowers/product-backlog.md
git commit -m "docs(product-backlog): PB-0032 done — folded into conversational-decision-prompts spec"
```
