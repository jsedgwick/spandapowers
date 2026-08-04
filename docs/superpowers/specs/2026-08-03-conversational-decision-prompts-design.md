# Conversational Decision Prompts

**Date:** 2026-08-03
**Status:** Approved
**Scope note:** This is a small UX change — one interaction pattern replaced
across the plugin's decision surfaces. Nothing about backlog lifecycle,
eligibility, transitions, commit ownership, or config moves.

## Problem

Every decision surface in spandapowers currently presents choices through
`AskUserQuestion` picker widgets: the spec/plan advisory gates (≤4 items per
call, capped at the 4 highest-confidence), the standalone sweep (batched ≤4 per
call), the promoted-now launch check (up to 3 items plus Continue in one call),
and the research-spike host escalation (a single widget question).

In practice the widget compresses each decision to a summary line and a
recommendation — "10 words and a rec with no context." Packing the explainer
into the widget's question text does not fix it: the format itself is the
problem. The user rejected two widget sweeps in a row on 2026-08-03 and ruled:
walk decisions one at a time in chat, with a real explainer.

Two further defects fall out of the widget:

- **Silent skips.** The gate cap prompts only the 4 highest-confidence items;
  the rest stay `undecided` without the user ever learning they existed — the
  "no context" failure in another guise.
- **A portability hole.** `AskUserQuestion` is a Claude Code tool. On the other
  harnesses this plugin ships to (Gemini CLI, opencode, Copilot CLI), the
  widget-bound instructions were already degrading into unspecified behavior.
  Plain-prose prompts behave identically everywhere.

## The contract

A single named protocol — the **conversational decision contract** — replaces
every widget. Decision surfaces present choices as **chat prose, one item per
message**. Each decision message contains, in order:

1. **The explainer** — what the item or question actually is, in enough prose
   to decide from cold. For a backlog item: its `value` case in brief and its
   `suggestion`. For an escalation: the evidence and both positions. Never just
   the summary line.
2. **What changed since filing** — resurfaced items only: age, resurface count,
   anything in the current artifact that bears on it. Omitted for brand-new
   items and escalations.
3. **Numbered options** (PB-0024) — every choice numbered `1.`, `2.`, …; a bare
   digit is a complete answer. Numbering restarts at 1 in each message, so a
   digit is always read against the current item's options only. Each option
   carries its pro **and** its con — the trade-off stays visible, not
   pre-resolved.
4. **The deferral case, argued** — where deferral is a legitimate outcome, it
   is a first-class option with its own stated rationale, never the residual.
5. **A recommendation with reasoning** — the reasoning is mandatory; a bare
   "I recommend 2" is non-compliant.
6. **Fold-in caution** — whenever a fold-in is on the table, the message flags
   that fold-in is the only outcome that edits the artifact mid-run, so a hasty
   yes is the expensive mistake.

### Answer semantics

These replace the widget's mechanical semantics (the "Other" free-text escape,
cancel-defers-all):

- A bare digit or a clear paraphrase selects that option.
- On an **item walk** (backlog decisions), any non-committal, ambiguous, or
  off-topic reply = **defer**: the item's existing `decision:` value is
  untouched — exactly the old defer no-op. The agent says so in one line
  ("ambiguous — leaving PB-NNNN undecided") and moves on.
- On a **blocking question** (a brainstorm clarifying question, a spike
  escalation), defer is meaningless — the flow, or a paused delegate, is
  waiting. An ambiguous answer is **re-asked**, never silently deferred. The
  contract names these two cases separately.
- "Defer the rest" / "skip the rest" at any point defers all remaining items
  and ends the walk.
- If the user changes the subject mid-walk, the agent handles it, then offers
  to resume; unreached items stay `undecided` via the ordinary defer no-op.

### Walk mechanics

- Multi-item walks are **uncapped**: all eligible items, oldest-first at gates,
  backlog order at the sweep. The 4-highest-confidence gate cap is removed —
  nothing is silently skipped.
- Walks open with the count and the exit ramp ("6 items eligible — say 'defer
  the rest' at any point"), restated roughly every 3 items.
- Each answer is **applied immediately** — the status/decision transition and
  any fold-in edit land before the next item is presented. A dead session
  therefore loses nothing: answered items are persisted, unanswered items
  haven't moved.
- **Failed fold-in edit:** if the edit conflicts or cannot be applied, report
  it and leave the item `open`/`undecided`. Status must never claim an edit
  that didn't land.

### What is unchanged

All backlog lifecycle semantics: the transitions table, the prompt/mention
eligibility buckets, gate-vs-sweep ownership, parent commit ownership, the
"Keep open = mute vs Ask me later = defer" distinction, intent and config
gating. This spec redefines only the interaction format.

## Where the contract lives

The contract's authoritative definition is this spec. Operatively it is a
**compact canonical block** — the six elements plus answer semantics, tightly
written — inlined **verbatim** in the three skills that drive decision walks:

- `skills/product-advisor/SKILL.md` (rewriting § "Decision question sets")
- `skills/brainstorming/SKILL.md` (the spec-gate decision text)
- `skills/writing-plans/SKILL.md` (the Handoff-gate decision text)

Each copy is marked "verbatim copy; canonical source: this spec §The contract"
— the same keep-the-wording-identical pattern the three parent skills already
use for intent detection. Sites that don't drive full walks (the launch check,
the spike escalation) get short site-scaled conversational rules inline rather
than the full block.

## Site-by-site changes

1. **`product-advisor/SKILL.md`** — § "Decision question sets" becomes the
   canonical contract block. The sweep drops "batched ≤4 per `AskUserQuestion`
   call" in favor of the walk mechanics above. Widget-specific defer mechanics
   are replaced by the answer semantics above.
2. **`brainstorming/SKILL.md`** — the advisory-gate text (checklist step 10 and
   the User Review Gate section) carries the canonical block and walks all
   eligible items. The "Multiple choice preferred" key principle is rewritten:
   brainstorming's own clarifying questions and approach proposals follow the
   formatting rules — numbered options, pros and cons per option,
   recommendation with reasoning, the deferral case argued when "not now" is a
   legitimate answer. (Walk semantics — defer-on-ambiguity, exit ramp — apply
   only to item walks, not to clarifying questions.)
3. **`writing-plans/SKILL.md`** — the same gate change at the Handoff, canonical
   block verbatim.
4. **Promoted-now launch check** (`brainstorming`, `writing-plans`,
   `subagent-driven-development` — identical wording in all three, as today):
   remains a **single** conversational message, since it is one decision, not
   an item walk. Up to 3 promoted items, each with a one-to-two-line explainer
   (what it is, why it was promoted, when), numbered `1..N`, with "continue
   with the original request" as the last numbered option and the stated
   default.
5. **`delegating-research-spikes/SKILL.md`** — the host→human escalation bubble
   becomes a conversational escalation message: the disagreement, the evidence,
   both positions, numbered options, a recommendation with reasoning. The
   answer still resumes the delegate via `SendMessage`, unchanged. The
   delegate-side prohibitions ("there is no user — never call
   `AskUserQuestion`") stay as written; they are correct regardless of how the
   host talks to the human.
6. **Superseded-by notes** — in
   `docs/superpowers/specs/2026-07-24-self-actuating-backlog-design.md`, the
   § "The decision question sets" section and its widget-mechanics passages
   (4-option cap, "Other"-as-defer, cancel-defers-all) receive a short note
   pointing to this spec. The old text stays as historical record; option sets
   and the choice→effect table remain authoritative there — only the
   presentation mechanics are superseded.
7. **Test docs** — `tests/product-advisor/MANUAL-VERIFICATION.md` and
   `skills/delegating-research-spikes/test-scenarios.md` expectations that
   assert "via `AskUserQuestion`" flip to expecting conversational prose (e.g.
   scenario S8's PASS criterion). No new tests; the existing scenario docs
   simply stop asserting the widget.

Explicitly untouched: `RELEASE-NOTES.md` history, the burndown loop (it has no
widgets), all backlog transition semantics, commit ownership, config.

## Non-goals

- No change to which items are eligible for decisions, or to any
  status/decision transition.
- No new tooling, no per-harness branching — the point is that prose needs
  none.
- No rewrite of the self-actuating-backlog spec beyond the superseded-by notes.
- No new tests or eval harness; the scenario docs are updated in place.
