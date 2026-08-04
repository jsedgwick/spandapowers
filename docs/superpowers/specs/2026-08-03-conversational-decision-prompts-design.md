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
and the research-spike host escalation (one widget question per escalation in
the delegate's returned batch — the delegate batches one or more escalations
into a single return).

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
   `suggestion`. For an escalation: the evidence and the relevant positions or
   constraints — "both positions" only where there are two (a `blocked-task` or
   `authority-breach` escalation has one position and a boundary). Never just
   the summary line.
2. **What changed since filing** — resurfaced items only: **age**, derived from
   the entry's `origin:` date plus any later observation dates the entry
   carries, and anything in the current artifact that bears on it. **No
   resurface count** — a re-observation inherits the matched entry's state
   without modifying its body, so no count is persisted to report. Omitted for
   brand-new items and escalations.
3. **Numbered options** (PB-0032) — every choice numbered `1.`, `2.`, …; a bare
   digit is a complete answer. Numbering restarts at 1 in each message, so a
   digit is always read against the current item's options only. Each option
   carries its pro **and** its con — the trade-off stays visible, not
   pre-resolved.
4. **The deferral case, argued** — where deferral is a legitimate outcome, it
   is a **numbered option in its own right**, with its own stated rationale,
   never the residual. With the widget's 4-option cap gone, this applies at
   every scope: the `fold-in`-scoped set becomes five options —
   `1.` fold in now, `2.` give it its own brainstorm, `3.` keep open,
   `4.` dismiss, `5.` ask me later — and the old spec's "at `fold-in` scope,
   defer = the per-question 'Other' escape" is superseded along with the rest
   of the presentation mechanics. Defer-on-ambiguous-reply (below) survives as
   a **safety net**, not as the mechanism.
5. **A recommendation with reasoning** — the reasoning is mandatory; a bare
   "I recommend 2" is non-compliant.
6. **Fold-in caution** — whenever a fold-in is on the table, the message flags
   that fold-in is the only outcome that edits the artifact mid-run, so a hasty
   yes is the expensive mistake.

**Mention-bucket items** — this paragraph is **scoped to the spec/plan gates**.
At a gate, resurfaced `kept-open`/`promoted`/`promoted-now` items get no
decision question: they are surfaced as a single non-decision line or message —
naturally in the walk opener — and never occupy a walk slot. If the prompt
bucket is **empty** there is no walk and therefore no opener: the mention line
is still delivered at the gate, as a standalone non-decision message with
nothing to answer. **The standalone sweep's pass 2 is the deliberate
exception**: its optional revisit offer re-prompts these same statuses with the
full per-item option set (self-actuating-backlog spec, § "At the standalone
sweep", pass 2 — the only surface where decided items are re-prompted), where
they are ordinary walk items, not mentions. Nothing above overrides that.

### Answer semantics

These replace the widget's mechanical semantics (the "Other" free-text escape,
cancel-defers-all):

- A bare digit or a clear paraphrase selects that option.
- On an **item walk** (backlog decisions), a reply that **engages the item** but
  is non-committal or unreadable as a choice = **defer**: the item's existing
  `decision:` value is untouched — exactly the old defer no-op. The agent says
  so in one line, state-neutrally — "ambiguous — leaving PB-NNNN's decision
  unchanged" — and moves on. (State-neutral because the same block serves the
  sweep's pass-2 revisit, where the untouched value is `kept-open`/`promoted`/
  `promoted-now`, not `undecided`.)
- On a **blocking question** (a brainstorm clarifying question, a spike
  escalation), defer is meaningless — the flow, or a paused delegate, is
  waiting. An ambiguous answer is **re-asked**, never silently deferred.
- On the **promoted-now launch check**, a reply aimed at the offer but
  unreadable as a pick — ambiguous or non-committal — resolves to the stated
  default, "continue with the original request." No promoted item's `decision:`
  is touched (they stay `promoted-now`), and the offer repeats at the start of
  the next eligible top-level run. A reply aimed at the **agent** instead is not
  a pick at all and does not trigger the default — see the precedence rule
  below. The contract names these three cases separately.
- "Defer the rest" / "skip the rest" at any point defers all remaining items
  and ends the walk. At the standalone sweep, "the walk" is the **current pass**:
  it ends pass 1 (or pass 2) only — the pass-2 revisit offer is still made after
  a pass-1 exit ramp, since that offer is a separate question, not a walk slot.
  The exit ramp is an **item-walk** mechanism only — gates and the sweep. An
  **escalation batch has no exit ramp**: escalations run under blocking-question
  semantics, so each one is re-asked until answered and none can be deferred (a
  paused delegate cannot receive a deferred escalation). See § Site-by-site
  item 5.
- A reply that is **not an answer at all** — a new request or a question
  directed at the agent — is not a defer signal. The agent handles it, then
  offers to resume the walk; unreached items keep their existing `decision:`
  value via the ordinary defer no-op (`undecided` at a gate; the stored value at
  a sweep revisit). This takes **precedence** over both the defer rule and the
  launch-check default above: defer covers replies aimed at the item, and the
  stated default covers replies aimed at the offer but unreadable as a pick;
  a reply aimed at the agent is answered, and then the question — or the launch
  offer — is re-made.

### Walk mechanics

- Multi-item walks are **uncapped**: all eligible items, oldest-first at gates,
  backlog order at the sweep. The 4-highest-confidence gate cap is removed —
  nothing is silently skipped.
- **"Oldest-first" defined:** origin-date order, oldest `origin:` date first,
  with `confidence` (high → med → low) as the same-date tiebreak. Genuinely-new
  items all carry the current run's date, so among themselves they fall back to
  confidence order — the same order `product-advisor` step 6 (Surface) already
  uses. Ordering is the only thing the removed cap decided; it now decides
  sequence, not inclusion.
- Walks open with the count and the exit ramp ("6 items eligible — say 'defer
  the rest' at any point"), restated roughly every 3 items.
- Each answer is **applied immediately** — the status/decision transition and
  any fold-in edit land before the next item is presented. A dead session
  therefore loses nothing: answered items are persisted, unanswered items
  haven't moved.
- **Failed fold-in edit:** if the edit conflicts or cannot be applied, report it
  and leave the item `open` with its **existing `decision:` value untouched** —
  the same no-op as defer, including writing no `decision:` line onto a legacy
  entry that has none. Status must never claim an edit that didn't land.

### What is unchanged

All backlog lifecycle semantics: the transitions table, the prompt/mention
eligibility buckets, gate-vs-sweep ownership, parent commit ownership, the
"Keep open = mute vs Ask me later = defer" distinction, intent and config
gating. This spec redefines only the interaction format — **with one
acknowledged exception**: the failed-fold-in-edit rule above is a narrowly
scoped *addition*, not a redefinition. The transitions table never covered what
happens when an accepted fold-in cannot be applied; this spec defines that one
path (report it, leave the item `open`, `decision:` untouched) because the old
spec is silent on it. Nothing else in the lifecycle is touched.

## Where the contract lives

The contract's authoritative definition is this spec. Operatively it is a
**compact canonical block** — all of § The contract: the six elements, the
mention-bucket paragraph, the answer semantics, **and** the walk mechanics,
tightly written — inlined **verbatim** in the three skills that drive decision
walks:

- `skills/product-advisor/SKILL.md` (inserted into § "Decision question sets",
  replacing that section's widget mechanics only — see item 1)
- `skills/brainstorming/SKILL.md` (the spec-gate decision text)
- `skills/writing-plans/SKILL.md` (the Handoff-gate decision text)

Inlining the block is not by itself the whole change at those three sites: the
edits in § Site-by-site items 1–3 are **additional**, targeted at surrounding
text that would otherwise contradict the block (widget mechanics, the gate cap,
batch-apply language).

Each copy is marked "verbatim copy; canonical source: this spec §The contract"
— the same keep-the-wording-identical pattern `brainstorming`, `writing-plans`,
and `subagent-driven-development` already use for `burndown_intent`/
`advisor_intent` detection. That convention's marker is a sibling
cross-reference ("Same wording is used in … to keep the contract consistent
across all three parent skills"); the marker here is a deliberate variant, since
these copies have a canonical source outside the skill set to point at. Sites
that don't drive full walks (the launch check, the spike escalation) get short
site-scaled conversational rules inline rather than the full block. At those
sites the six elements are the **general shape the message draws from, not a
verbatim-block requirement**: a site-scaled message carries the elements that
apply to it (explainer, numbered options, and — at the escalation — a
recommendation with reasoning) and omits the ones that don't (a launch check has
nothing "since filing" to report, and omits element 5 as well: its stated
default, "continue with the original request", stands in for a recommendation;
an escalation has no fold-in caution).

## Site-by-site changes

1. **`product-advisor/SKILL.md`** — the canonical contract block is **inserted
   into** § "Decision question sets", replacing only the widget mechanics there
   (the `AskUserQuestion` framing, the "Other"-as-defer sentence,
   cancel-defers-all, the ≤4-per-call/4-highest-confidence cap). The
   "Other"-as-defer text occurs **twice** in this file and both go: the
   standalone sentence just named, and the `fold-in` option set's parenthetical
   ("defer = the per-question 'Other'/`later` response; the question text
   signposts it"), which is struck when that set gains the numbered "Ask me
   later". Retained as written: the per-`scope-hint` option sets (amended per
   § The contract element 4 — the `fold-in` set gains the explicit numbered
   "Ask me later" and loses the parenthetical above, to which "retained as
   written" therefore does not apply), the choice → effect summary, and the
   **Eligibility** paragraph. Also in this
   file: step 5 (Persist) drops the "subject to the 4-item cap" clause from its
   parenthetical, keeping the rest of it (impl leaves the entry `undecided`;
   standalone may decide it via the sweep); step 6 (Surface)'s ordering sentence
   ("Order suggestions by `confidence` (high → med → low)") gains a
   **gate-scoped** clause — at a **spec/plan gate** the order is origin-date
   first with confidence as the same-date tiebreak, so the surfaced digest order
   and the walk order cannot diverge, while at **impl and standalone** the
   existing confidence order is unchanged. The **standalone sweep is the
   deliberate exception**: it walks in backlog order (§ Walk mechanics), and the
   digest's order does not bind it. The sweep also drops "batched ≤4 per
   `AskUserQuestion` call" in favor of the walk mechanics above, **and the
   sentence after it** — "(The 4-highest-confidence cap is gate-only; the sweep
   is exempt.)" — which goes with it: once the gate cap is removed there is no
   4-highest-confidence cap at any site for the sweep to be exempt from, so the
   carve-out has nothing left to say. Finally, the
   **Triage-only mode** paragraph drops `batching` from its "All sweep rules
   (passes, eligibility, batching, self-commit) are identical" list.
2. **`brainstorming/SKILL.md`** — the canonical block appears **exactly once**,
   in the **User Review Gate** section, where the questions are actually driven;
   checklist step 10 gains **no copy** of the block — its decision-outcome and
   commit-ownership text stays and points at the gate, amended only by the two
   edits below. Nothing else in step 10 changes: its advisor result-line
   reporting contract and its promotion close-out / resume-offer paragraph are
   untouched by this spec. Each paragraph needs two further edits, and they are
   not the same two: **step 10** needs apply-in-walk plus the defer-trigger
   rewrite (the widget residue lives only in its paragraph); the **gate
   paragraph** needs apply-in-walk plus the gate-cap strike:
   - **Apply in-walk, not in a batch.** Today step 10 says "After the gate
     resolves, apply the FULL decision-outcome set for each eligible item's
     choice", and the gate section defers to it. Rewrite both so each item's
     transition (and any fold-in edit) is applied **immediately, as the walk
     reaches it**, per § Walk mechanics — the backlog commit still happens once,
     after the walk. Left as-is, apply-immediately and the dead-session
     guarantee would be false at this gate.
   - **Strike the widget residue in the defer trigger** (step 10 only). Step 10's
     `defer/undecided ("Ask me later", any "Other"/non-committal answer, or a
     cancelled question)` is rewritten to the contract's answer semantics: a
     bare digit or clear paraphrase selects; a reply that engages the item but
     is non-committal or unreadable defers; "defer the rest" ends the walk. The
     `"Other"`/cancelled-question clause goes — those are widget events with no
     conversational counterpart. The transition each choice produces is
     unchanged.
   - **Strike the gate cap** (gate paragraph only). Its parenthetical "option
     set by `scope-hint`; ≤4 items per `AskUserQuestion` call, the 4
     highest-confidence if more are eligible, the rest stay `undecided`" keeps
     only "option set by `scope-hint`"; the per-call batching and the
     4-highest-confidence cap go, per § Walk mechanics.

   The "Multiple choice preferred" key principle is rewritten:
   brainstorming's own clarifying questions and approach proposals follow the
   formatting rules — numbered options, pros and cons per option,
   recommendation with reasoning, the deferral case argued when "not now" is a
   legitimate answer. (Walk semantics — defer-on-ambiguity, exit ramp — apply
   only to item walks, not to clarifying questions.)
3. **`writing-plans/SKILL.md`** — the same gate change at the Execution Handoff,
   canonical block verbatim. Its **Product Advisory Pass** paragraph carries the
   same two defects as `brainstorming` step 10 — "After the user responds …
   apply the FULL decision-outcome set", and the identical
   `defer/undecided ("Ask me later", any "Other"/non-committal answer, or a
   cancelled question)` clause — and gets the identical two edits: apply each
   item's transition immediately, in-walk, and restate the defer trigger in the
   contract's answer semantics. The Handoff section's own decision text follows
   suit — including its copy of the same gate-cap parenthetical, "option set by
   `scope-hint`; ≤4 items per `AskUserQuestion` call, the 4 highest-confidence
   if more are eligible, the rest stay `undecided`", struck exactly as in
   `brainstorming`: the `scope-hint` option set survives, the cap and the
   batching language go.
4. **Promoted-now launch check** (`brainstorming`, `writing-plans`,
   `subagent-driven-development`): what all three share verbatim is the **offer
   sentence** ("If any exist, offer to launch one now: list up to 3 (oldest by
   origin date) plus a 'Continue' option in one `AskUserQuestion` call"), and it
   converts identically in all three. The surrounding skill-specific text is
   untouched — and it does differ: all three carry an
   `advisor_intent`-independence sentence in near-identical wording, but
   `brainstorming`'s sits in a separate paragraph a few lines below the offer
   (`skills/brainstorming/SKILL.md:40`, with its own "Full detail: spec §…"
   pointer) while the other two append theirs to the offer's own paragraph;
   `subagent-driven-development` adds a further launch-check-only sentence; and
   each phrases its own `deferred-request` capture differently. The offer
   remains a **single** conversational message, since it is one decision, not
   an item walk. Up to 3 promoted items (oldest by origin date, as today), each
   with a one-to-two-line explainer (what it is, why it was promoted, when),
   numbered `1..N`, with "continue with the original request" as the last
   numbered option and the stated default. **The "up to 3" survives the 4-option
   cap's removal deliberately.** It was never a widget bound; it is a
   message-length bound — this is an unsolicited interruption at the start of a
   run the user asked for something else in, so it stays one readable offer. The
   removed caps were about *silently dropping decisions*; nothing is dropped
   here — unpicked `promoted-now` items keep their decision and the offer
   repeats next run.
5. **`delegating-research-spikes/SKILL.md`** — the host→human escalation bubble
   becomes a conversational escalation message: the disagreement, the evidence,
   the relevant positions or constraints, numbered options, a recommendation
   with reasoning. **Five** host-side `AskUserQuestion` mentions convert. In
   `SKILL.md`: the two escalation-rung list entries (the delegate→host rung,
   whose text has the host resolve it "or bubble[] to the human (skip-level) via
   `AskUserQuestion`, then resume[] the same delegate via `SendMessage`", and
   the "host → human: `AskUserQuestion`" rung), the rationalization-table row
   ("or bubbles to the human via `AskUserQuestion`"), and the Red Flags line
   ("resolve (or bubble to the human via `AskUserQuestion`)"). In
   `background-delegate-profile.md`: the §5 sentence following the `reason` enum
   table — "The host resolves the escalation (or bubbles to the human skip-level
   via `AskUserQuestion`), appends the resolution … and **resumes you via
   `SendMessage`**" — which narrates the same host-side edge from the delegate's
   side. **Explicitly excluded** are the delegate-side prohibitions, which stay
   as written: profile §1 ("there is no user on the other end of your turn"),
   §5's return-shape line ("not a chat message, not an `AskUserQuestion`"), and
   the §9b red flag ("About to `AskUserQuestion` / 'wait for the user'"). Those
   are correct regardless of how the host talks to the human. Because the
   delegate **batches** its escalations into one return (profile §5 return
   shape, §6 batch policy), a returned batch is walked **one escalation per
   message**, each numbered `1..N` independently; blocking-question semantics
   (re-ask an ambiguous answer, never defer) apply per escalation; and the
   single `SendMessage` resume carries all the answers, sent after the last
   escalation in the batch is resolved.
6. **Superseded-by notes** — in
   `docs/superpowers/specs/2026-07-24-self-actuating-backlog-design.md`, widget
   mechanics recur in **six** places, so use **two** notes rather than six: one
   **summary note near the top** of that spec, stating that every
   `AskUserQuestion` mechanic in the document — the 4-option cap, the ≤4-items-
   per-call batching, the 4-highest-confidence gate cap, "Other"-as-defer, and
   cancel-defers-all — is superseded by this spec, and naming the recurrences
   (§ "Locked-in decisions" item 3, § "The decision question sets",
   § "Decision state in the backlog" — its "subject to the 4-item cap —
   overflow new items stay `undecided` and resurface later" sentence, the
   easiest recurrence to miss because it reads as lifecycle, not presentation —
   § "At the standalone sweep", § "Own-brainstorm → now" mechanics,
   § "Testing"); plus the **section note** on § "The decision question sets",
   where the mechanics are defined in full. The old text stays as historical
   record; option sets and the choice→effect table remain authoritative there —
   except that the `fold-in` option set gains the explicit numbered defer entry
   (element 4 above), and the 4-option cap no longer binds. Only presentation
   mechanics are superseded. **Carve-out:** in § "Own-brainstorm → now"
   mechanics, only the `AskUserQuestion` framing is superseded — its **"up to 3"
   launch-check bound is retained** on purpose, for the message-length reason in
   item 4. The 4-option cap's removal does not lift it.
   `docs/superpowers/specs/2026-06-05-delegating-research-spikes-design.md`
   gets one note of the same kind, for its "the host→human edge is an
   `AskUserQuestion` skip-level prompt" claims (the escalation-edge diagram and
   the two prose restatements below it).
7. **Test docs** — no new tests, but the
   `tests/product-advisor/MANUAL-VERIFICATION.md` pass is a rewrite of six
   procedures, not a wording flip:
   - **Procedure 15** ("Gate cap — more than 4 eligible prompts exactly the 4
     highest-confidence") asserts behavior this spec removes, so it is
     **repurposed, not deleted**: retitled to assert the **uncapped** walk
     (pass condition: **every eligible item prompted**, in walk order, with the
     exit ramp offered — not a named count, since resurfacing is
     nondeterministic), keeping a setup-precondition escape hatch in the
     Procedure 7/9 style: if fewer than 5 entries resurface, eligibility never
     exceeded the old cap, the uncapped walk was not exercised — re-run rather
     than recording a pass. Its fixture `decision-states-backlog-cap.md`
     is **retained unconditionally** — Procedure 7 Run B copies it and depends
     on it — and the stale fixture description at `MANUAL-VERIFICATION.md`
     line 93 ("for gate-cap and choice-coverage runs") is updated to name the
     uncapped-walk and choice-coverage runs it now serves.
   - **Procedure 7 Run A** — its expected `fold-in` option set gains the
     numbered "Ask me later" (element 4), and the trailing "with defer
     signposted as the 'Other'/`later` response" is dropped: defer is now an
     option, not a signpost.
   - **Procedure 8** — "cancelling a whole `AskUserQuestion` call defers all its
     items" becomes the "defer the rest" exit ramp; and its Gate-flavor step 2,
     `answer **Ask me later** (or any non-committal "Other" response) for every
     idea`, loses the `(or any non-committal "Other" response)` parenthetical in
     favor of the contract's wording — a reply that engages the item but is
     non-committal or unreadable as a choice defers it.
   - **Procedure 11** — "batched ≤4 per `AskUserQuestion` call (here one call)"
     becomes the conversational walk shape.
   - **Procedure 12** — "one `AskUserQuestion` offers to launch a
     `promoted-now` item" becomes the single conversational launch message.
   - **Procedure 18** — its "behaves exactly as in Procedure 11" line drops
     `batching ≤4` from the list of things held constant; the rest of that
     assertion (same offers, same eligibility, pass order) stands.

   In `skills/delegating-research-spikes/test-scenarios.md`, only the
   **host-side** "resolves/bubbles via `AskUserQuestion`" expectations flip to
   conversational prose: scenario S8's PASS row and the two prose restatements
   of that same host edge. The **delegate-side** prohibitions stay as written —
   the same carve-out as item 5 — as does the dispatch flag
   `--disallowedTools "Bash,Edit,Write,Task,AskUserQuestion,SendMessage"`, which
   constrains the delegate, not the host.
8. **PB-0032** (always number the options) was folded into this spec's contract
   (element 3), so its backlog entry flips `open` → `done` with
   `resolution: folded into docs/superpowers/specs/2026-08-03-conversational-decision-prompts-design.md`,
   committed with this cycle's other backlog changes.

Explicitly untouched: `RELEASE-NOTES.md` history, the burndown loop (it has no
widgets), all backlog transition semantics, commit ownership, config, and the
two completed historical plans that also restate widget mechanics —
`docs/superpowers/plans/2026-07-24-self-actuating-backlog.md` and
`docs/superpowers/plans/2026-06-05-delegating-research-spikes.md`. Those are
executed build records, not live guidance, so they get no superseded-by note;
the notes in item 6 go on the design specs, which are still read as authority.

## Non-goals

- No change to which items are eligible for decisions, or to any
  status/decision transition — with the single acknowledged addition noted in
  § What is unchanged: the failed-fold-in-edit path, a case the old spec left
  undefined.
- No new tooling, no per-harness branching — the point is that prose needs
  none.
- No rewrite of the self-actuating-backlog spec beyond the superseded-by notes.
- No new tests or eval harness; the existing scenario docs are updated in place
  (the one exception is Procedure 15, whose whole subject is the removed cap —
  it is rewritten to assert the uncapped walk, not merely reworded).
