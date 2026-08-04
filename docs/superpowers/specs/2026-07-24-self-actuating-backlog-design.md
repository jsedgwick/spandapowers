# Self-Actuating Product Backlog — Design

**Date:** 2026-07-24
**Status:** Approved design, pre-implementation
**Author:** brainstormed with the human partner via `spandapowers:brainstorming`
**Refines:** the hard half of `PB-0001` in `docs/superpowers/product-backlog.md`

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

## Problem

The `product-advisor` feature (shipped in `5.0.8-btc.3`) *captures* product ideas
into `docs/superpowers/product-backlog.md`, resurfaces relevant open ones, and
suppresses dismissed ones — but the loop is **write-only**. Acting on an idea
requires the user to open the markdown by hand, and pruning requires hand-editing
status lines. `PB-0001` (the advisor's own first finding) named this: an "inbox
that only fills up." Nothing gets promoted or retired except as a side effect of a
spec-gate fold-in.

The fix inverts the relationship: instead of the user coming to the backlog, the
backlog comes to the user. Every idea gets an **explicit decision** — driven by an
interactive question set — at a natural pause, so the `open → done`/`wontfix`/
stay-open transitions happen automatically and nothing depends on manual file
management.

## Guiding principle

Preserve the advisor's existing **staged-cost / "pause only while it's cheap and
relevant"** design. Decision prompts must never nag: they fire only where a pause
already exists (spec/plan gates) and only for items relevant to the work in flight
— plus one deliberate, user-triggered clear-house sweep so nothing rots forever,
and one run-start launch offer (see "Own-brainstorm → now" mechanics) that exists
only because the user explicitly opted an item into "start now" — user-invited
follow-through, not nagging.

## Locked-in decisions

1. **Relevance-filtered per-run prompts.** At a spec/plan gate, a decision prompt
   fires for an open item iff it is (new this run) OR (`decision: undecided` AND
   the advisor judged it relevant this run). Relevance reuses the *existing*
   resurfacing mechanism — the agent already emits `resurface PB-NNNN` for open
   items relevant to the current artifact; no new relevance machinery is added.
2. **Standalone sweep is the catch-all.** The user-triggered `/product-advisor`
   standalone run doubles as the "review everything" surface: after its deep-pass
   digest it always offers to triage **all** still-`undecided` items, and optionally revisits
   decided-but-open ones (see "At the standalone sweep" for the two-pass scope).
   This guarantees nothing rots without ever injecting off-topic prompts into
   unrelated work.
3. **Volume is bounded by relevance** → one decision question per relevant item,
   up to 4 items per run; if more are eligible, only the 4 highest-confidence
   items are prompted this run and the rest stay `undecided`. This cap applies
   **only to relevance-filtered spec/plan-gate runs**; the standalone sweep is
   exempt and unbounded (see "At the standalone sweep").
4. **Own-brainstorm → ask "now or later" per item.** "Now" surfaces a launch
   offer at the **start of the next top-level Superpowers run** (persisted in
   the backlog, so it works across sessions) — see the "Own-brainstorm → now"
   mechanics section; never a nested brainstorm, never preempting in-flight
   work. "Later" leaves the item ready to start.
5. **Decided items go quiet.** A `kept-open` item still resurfaces as a *mention*
   but never re-prompts; the standalone sweep's optional revisit pass (see "At
   the standalone sweep") is where it can be revisited.
6. **The agent does not change.** All decision logic is host-side (skill +
   parents); the agent stays read-only, emitting suggestions and resurfaces only.

## Decision state in the backlog

One new per-entry field, `decision:`, distinguishes "open, never decided" from
"open, decided keep-it" so decided items never re-nag:

```markdown
## PB-0007 — Offline-first sync
- status: open
- decision: undecided
- summary: ...
- origin: impl · 2026-07-24 · plan "realtime-collab"
- value: ...
- suggestion: ...
```

`decision:` values (only meaningful while `status: open`):

- **`undecided`** — no decision prompt has resolved this item yet. All new items
  are persisted `undecided`; impl/standalone items stay this way until a relevant
  run or the sweep decides them.
- **`kept-open · <date>`** — user chose "keep open." Still `open`, still
  resurfaces as a mention, but **never re-prompts**. Revisit only via the
  sweep's optional revisit pass.
- **`promoted · <date>`** — user chose "own brainstorm," to start later. Stays
  `open` until the resulting spec converges, then → `done`.
- **`promoted-now · <date>`** — user chose "own brainstorm," to start now. Same
  close-out as `promoted`; the start-now intent is persisted here so this or
  any later session honors it by surfacing the launch offer at the start of
  the next top-level Superpowers run (see "Own-brainstorm → now" mechanics).

Once an item leaves `open` (→ `done` via fold-in or a completed promotion, or →
`wontfix` via dismissal) it carries the existing `resolution:` line and `decision:`
is moot.

**Backward compatibility:** a missing `decision:` line on an `open` entry is read
as `undecided`. The three entries already in the backlog (`PB-0001`–`PB-0003`,
written before this field existed) therefore become eligible automatically — no
migration step.

**Uniform persist:** the skill writes every new item `decision: undecided` at
persist time (skill step 5). The spec/plan gate then decides it in the same
run (subject to the 4-item cap — overflow new items stay `undecided` and
resurface later); impl leaves it `undecided`; standalone persists `undecided`,
then may
decide it via the sweep in the same run. A run aborted mid-decision leaves
items `undecided` — they resurface later; no data is lost.

## The prompt-eligibility rule

At a spec/plan gate, fire a decision question for an open item **iff**:

- it is **new** this run (genuinely new after de-dup — a fresh `PB-NNNN` was
  created), OR
- it is **`decision: undecided`** AND the advisor emitted a `resurface PB-NNNN`
  for it this run (i.e., relevant).

Eligibility is evaluated on the **post-de-dup classification** (SKILL.md step
4), not the agent's raw emission: a `new-idea` whose normalized summary matches
an existing open entry is reclassified as a re-observation and inherits the
matched entry's `decision:` state — so a new-idea that de-dups onto a
`kept-open` entry is a mention, not a prompt.

`kept-open`, `promoted`, and `promoted-now` items that resurface are
**mentioned, not prompted**. This refers to the *decision* prompt only:
`promoted-now` items additionally trigger the separate run-start launch offer
(see "Own-brainstorm → now" mechanics), which is a launch offer, not a
decision prompt.

## The decision question sets

> **Superseded (2026-08-04):** the presentation mechanics in this section
> (widget calls, the 4-option cap, "Other"-as-defer, cancel-defers-all, the
> gate cap) are superseded by the conversational decision contract in
> `docs/superpowers/specs/2026-08-03-conversational-decision-prompts-design.md`.
> The option sets and the choice→effect table below remain authoritative.

### At a spec/plan gate (artifact exists — fold-in available)

Per eligible item, one question:

```
PB-0007 — "Offline-first sync"   [confidence: high]  (or answer 'later' to decide later)
  → [Fold into this spec/plan now] [Give it its own brainstorm] [Keep open] [Dismiss]
```

| Choice | Backlog effect | Side effect |
|---|---|---|
| **Fold in now** | `status → done`; `resolution: folded into <artifact>` | apply the fold-in edit to the current spec/plan |
| **Own brainstorm** | `decision → promoted-now · <date>` ("now") or `promoted · <date>` ("later"); stays `open` | then ask **"now or later?"** — "now" persists the intent, honored by the launch offer at the start of the next top-level run (see mechanics below); "later" leaves it ready |
| **Keep open** | `decision → kept-open · <date>` (stays `open`) | goes quiet — no re-prompt (a deliberate *mute*) |
| **Dismiss** | `status → wontfix` | one-line free-text follow-up captured as `resolution:` |
| **Ask me later** | **no-op** — the item's **existing** `decision:` value is unchanged (a gate/pass-1 item is already `undecided`; a sweep pass-2 revisit item stays `kept-open`/`promoted`/`promoted-now`) | an `undecided` item re-fires at the next relevant run or in the sweep, exactly like the abort-mid-decision case; a revisit item keeps its prior decision (e.g. a deferred `promoted-now` keeps its launch intent) |

**"Ask me later" vs "Keep open" — the load-bearing distinction:** a user hit
with decision questions mid-flow (they are, by definition, shipping something
else) usually wants to *defer* the question, not permanently *mute* the item.
"Keep open" is a deliberate mute (`kept-open`, goes quiet); "Ask me later" is a
defer (stays `undecided`, re-fires). Without an explicit defer, users reach for
"Keep open" as the low-friction escape and accidentally mute an item they only
meant to postpone — defeating the "nothing rots" goal. So every decision
question offers a defer path.

The option set varies by the item's `scope-hint` (respecting `AskUserQuestion`'s
4-option cap):

- `own-spec`- and `backlog`-scoped items (no fold-in) get the four-option set
  `[Give it its own brainstorm] [Keep open] [Dismiss] [Ask me later]`.
- `fold-in`-scoped items already fill four slots with
  `[Fold into this spec/plan now] [Give it its own brainstorm] [Keep open]
  [Dismiss]`; here the defer path is the per-question **"Other"** response
  (signposted in the question text, "or answer 'later' to decide later").

Because `AskUserQuestion` always renders an "Other" free-text escape, defer is
defined robustly for **every** decision question, at either scope:

1. An "Other"/free-text or otherwise non-committal response to any decision
   question is treated as **defer** — the same no-op as "Ask me later": the
   item's existing `decision:` value is unchanged.
2. Cancelling or dismissing a whole `AskUserQuestion` call defers **all** items
   batched in that call.

Decision questions are issued up to 4 items per `AskUserQuestion` call. If more
than 4 items are eligible in a single run, prompt decisions for the **4
highest-confidence** items this run and leave the rest `undecided` — they
resurface at the next relevant run or in the sweep.

### At the standalone sweep (no artifact — no fold-in)

The sweep's scope is defined here, once, in two passes:

1. **Always-offered triage of `undecided` items.** ("Always-offered" means the
   triage offer is made at **every** standalone run — unlike pass 2's
   conditional second offer — never that triage runs without the user's
   consent.) After the deep-pass digest, if any `undecided` open items exist,
   offer: *"N open ideas have never been decided — triage them now?"* If yes,
   run the same per-item flow over **all** `undecided` items (not
   relevance-filtered — this is the deliberate clear-house).
2. **Optional revisit of decided-but-open items.** Then, if any `kept-open`
   items or still-`open` `promoted`/`promoted-now` items (i.e., any promoted
   item whose brainstorm hasn't converged yet) exist, offer a second pass:
   *"also revisit N kept-open / still-open promoted items?"* The revisit scope
   is exactly that — **every** still-`open` `promoted` and `promoted-now` item
   plus every `kept-open` item, with **no age filter** (no "stalled"
   heuristic). If accepted, run the same per-item flow over those
   decided-but-still-`open` entries. This is the only surface where decided
   items are re-prompted — it is what keeps the "nothing rots forever"
   guarantee true.

In both passes the option set **drops "Fold in"** (nothing to fold into):
`[Give it its own brainstorm] [Keep open] [Dismiss] [Ask me later]` — consistent
with impl and standalone having no fold-in path. ("Ask me later" is the no-op
defer — it leaves a swept item's decision unchanged, so a clear-house run the
user doesn't finish loses nothing: pass-1 items stay `undecided`; pass-2
revisit items keep their existing `kept-open`/`promoted`/`promoted-now`
decision.)

The sweep is **unbounded**: the "4 highest-confidence per run" cap applies
only to relevance-filtered spec/plan-gate runs. Pass 1 triages **every**
undecided item and pass 2 every to-revisit decided item — batched at up to 4
questions per `AskUserQuestion` call, iterated across multiple calls, in
backlog order.

**Triage-only entry (decouple the sweep from the deep pass).** The sweep is the
"nothing rots" catch-all, but a full standalone run runs the **expensive Opus
deep pass** over the whole `docs/` tree + codebase first — so the cheap, frequent
triage the feature wants to encourage is the costliest thing to invoke, and users
will run it rarely. Provide a **triage-only entry** that skips the deep pass
entirely and goes straight to the two-pass sweep (and its self-commit): a
`/product-advisor triage` argument on the slash command (and an equivalent plain
request, e.g. "triage the backlog"). Everything the sweep needs — the pass rules,
eligibility, batching, and self-commit — is defined independently of the digest,
so triage-only reuses it unchanged; it simply enters at the sweep instead of
after the digest. The full deep-pass run still ends with the sweep as before; the
triage-only entry is the lightweight door to the same room.

### Skip interaction

If `advisor_skip` is set for a run, the whole advisory — including decision prompts
— is skipped; `undecided` items simply wait for a future run or the sweep.

## "Own-brainstorm → now" mechanics

Choosing "own brainstorm" never nests a brainstorm inside the running one and
never preempts in-flight work. The persisted `decision:` value records the
intent — `promoted-now` (start soon) or `promoted` (start later) — and a
**single launch mechanism** honors it:

- **`promoted-now`**: a launch offer surfaces at the **start of the next
  top-level Superpowers run** — the next `brainstorming`, `writing-plans`, or
  `subagent-driven-development` invocation, in this or any later session. At
  run start, before its normal work, that skill checks the backlog for
  `promoted-now` items and offers: *"You have N idea(s) promoted to start now
  — brainstorm one now, or continue?"* When N > 1, the offer lists the
  `promoted-now` items as `AskUserQuestion` options alongside a **"Continue"**
  option — at most **3** items plus "Continue," respecting the 4-option cap.
  If more than 3 are pending, list the 3 oldest by origin date; the remainder
  are re-offered at the next **non-promoted** top-level run start (see the
  recursion carve-out below). The user picks one. On
  "brainstorm now" it invokes `brainstorming` for the chosen item as the
  top-level cycle (passing its `PB-NNNN` and the captured original invocation);
  the run the user originally invoked
  is deferred. **The original invocation is captured** (the skill name plus the
  user's one-line topic) alongside the promotion — as a `deferred-request:`
  line in the promoted brainstorm's context file — so it is not left to the
  user's memory (the same asymmetry this design exists to eliminate, applied to
  the user's own intent). See "Resuming the deferred request" below. On
  "continue" the offer repeats at the next non-promoted top-level run start
  until acted on.
  Because the intent is
  persisted in the backlog, this works across sessions and needs no transient
  state.
- **`promoted` (later)**: no proactive launch offer; it is re-promptable for
  a decision only in the standalone sweep's revisit pass — gate resurfaces
  remain mentions per the prompt-eligibility rule (consistent with locked
  decision 5 — decided items go quiet).

The run-start launch check is **not relevance-filtered** — `promoted-now`
items surface regardless of the current artifact.

**When the launch check runs (top-level detection).** The check fires **only on
a user-initiated top-level run** — a `brainstorming`, `writing-plans`, or
`subagent-driven-development` invocation the *user* started directly. A skill
invoked as a **downstream transition of another Superpowers skill in the same
pipeline** (e.g., `brainstorming` → `writing-plans` at its terminal step, or
`writing-plans` → SDD at the Execution Handoff) is **not** a fresh top-level run
and **skips** the check — otherwise a `promoted-now` item chosen at a brainstorm
gate would be re-offered the instant the pipeline transitions to planning,
preempting the in-flight work (violating "never preempt"). Concretely, a parent
skips its run-start launch check when **any** of these holds: (a) it was invoked
as a transition/sub-step from another Superpowers skill (not directly by the
user); (b) it carries a `Promoted-from: PB-NNNN` (the recursion carve-out below);
or (c) it carries a **one-shot `resume-skip` marker** (the resume path — see
"Resuming the deferred request"). The three suppression signals are passed the
same way: as invocation parameters the launching/transitioning skill sets when it
invokes the next skill.

**Recursion carve-out:** a top-level run invoked via this launch path (i.e.,
carrying a `Promoted-from: PB-NNNN`) skips the run-start `promoted-now` check
**entirely** — it never re-offers the item it was launched to brainstorm, and
it does not offer any other pending `promoted-now` items either (no
offer-chaining). Any remaining `promoted-now` items are re-offered at the
next user-initiated top-level run start. Without the carve-out, the launched
run's own run-start check would re-find the same still-`promoted-now` entry
(it flips to `done` only at spec convergence) and re-offer it, recursing.

**Promotion close-out:** the launch passes **both** `PB-NNNN` **and** the
captured original invocation (skill name plus one-line topic) into the
`brainstorming` invocation; `brainstorming` records the former in the new
spec's context file as a `Promoted-from: PB-NNNN` line (and the latter as the
`deferred-request:` line, per above). On that spec's convergence (spec written and
committed — not plan or impl completion), the entry flips `open → done` with
`resolution: promoted → spec at <path>`. A `promoted` or `promoted-now` item
whose brainstorm is never launched through this mechanism stays `open` and is
caught by the sweep's revisit pass — no orphan. Only launches through the
run-start offer carry the tag: a plain user-initiated brainstorm that doesn't
go through the offer won't auto-close the entry — the sweep catches it the
same way.

**Resuming the deferred request:** when the user chose "brainstorm now" and a
`deferred-request:` line was captured (above), the promoted brainstorm's
convergence — the **same** hook that fires the `open → done` close-out flip, so
no new pause is added — additionally offers: *"Resume what you originally
started: '<deferred request>'?"* On yes, the orchestrator re-invokes the
captured skill (which may be `brainstorming`, `writing-plans`, or
`subagent-driven-development`) with the captured topic as the next top-level
cycle; on no, the line is dropped. This closes the loop on **both** intents (the
promoted idea and the user's original work), not just one. The re-invocation
sets the **one-shot `resume-skip` marker** (a suppression signal per "When the
launch check runs"), so the resumed run **skips its run-start `promoted-now`
check once** — whichever of the three skills it is. Without this the resumed run
(a fresh top-level invocation with no `Promoted-from:` tag) would immediately
re-offer remaining `promoted-now` items and deflect the very request the resume
just restored. Any remaining `promoted-now` items are re-offered at the next
ordinary user-initiated top-level run start. If the deferred brainstorm is abandoned
before convergence, the `deferred-request:` line rides with its context file and
the offer simply never fires — no orphaned prompt.

## Surfaces that change

The `product-advisor` **agent is unchanged**. Four host-side surfaces change,
plus the standalone command (which gains a `triage` argument for the triage-only
entry — the sweep behavior itself lives in the skill):

- **`skills/product-advisor/SKILL.md`** — parse/write the `decision:` field
  (missing = `undecided`); persist new items `decision: undecided`; return to the
  parent an **eligibility list** (new + `undecided`-and-resurfaced → prompt;
  `kept-open`/`promoted`/`promoted-now` resurfaced → mention). At standalone,
  self-drive the two-pass sweep and its question sets, then self-commit.
- **`skills/brainstorming/SKILL.md`** — at run start, check the backlog for
  `promoted-now` items and surface the launch offer (reads the backlog at run
  start; **not relevance-filtered**); when the user picks "brainstorm now" here,
  capture *this* run's own original invocation (skill + one-line topic) and pass
  it, with `PB-NNNN`, into the launched brainstorm — symmetric with
  writing-plans/SDD, so a promoted item launched from a brainstorming run start
  doesn't silently drop the user's original brainstorming request. At the User
  Review Gate, drive the
  per-item question sets over the eligibility list, apply outcomes, perform
  fold-in edits, then the existing backlog commit. Handle the
  promotion-close-out flip when a spec launched from a promoted item converges
  — the `Promoted-from: PB-NNNN` line lives in the spec's **context file**, and
  the convergence check reads it from there. When launched with a captured
  original invocation, write the `deferred-request:` line into the promoted
  brainstorm's context file and fire the resume offer at that spec's
  convergence (reusing the same close-out hook).
- **`skills/writing-plans/SKILL.md`** — the same run-start `promoted-now`
  launch check (backlog read at run start, not relevance-filtered); when the
  user picks "brainstorm now," capture the original invocation (skill +
  one-line topic) and pass it, with `PB-NNNN`, into the launched brainstorm.
  Plus the same decision flow at the Execution Handoff.
- **`skills/subagent-driven-development/SKILL.md`** — the run-start
  `promoted-now` launch check only (backlog read at run start, not
  relevance-filtered); when the user picks "brainstorm now," capture the
  original invocation and pass it, with `PB-NNNN`, into the launched
  brainstorm. No decision-prompt flow.
- **`commands/product-advisor.md`** (standalone) — gains a `triage` argument
  (`/product-advisor triage` → `stage=standalone, triage_only=true`), the
  triage-only entry that skips the deep pass and runs only the sweep; the sweep
  behavior lives in the skill.

Apart from the decision prompts replacing the ad-hoc fold-in-offer presentation
at the spec/plan gates (see the amendments list below), existing control flow in
each parent is untouched — the prompts slot into pauses that already exist, and
"now" launches only via the single run-start offer defined in the mechanics
section above.

**Relationship to the product-advisor spec:** this spec **amends**
`docs/superpowers/specs/2026-07-24-product-advisor-design.md`. The
implementation must update its shipped statements wherever this spec
supersedes them, **including** (non-exhaustively):

- the skill's standalone behavior — the shipped "print-only digest, no gate"
  statement is superseded by the digest-plus-sweep behavior with interactive
  decisions;
- the ownership split — post-gate transitions remain parent-owned at
  spec/plan while the skill self-drives decisions only at standalone;
- the ad-hoc fold-in-offer presentation at the spec/plan gates (SKILL.md step
  6) — subsumed by the four-option decision prompt: a `fold-in`-scoped item is
  offered fold-in via the prompt's "Fold in now" option, not a separate ask —
  no double-ask;
- the gate treatment of `own-spec`- and `backlog`-scoped items — the original
  spec/SKILL.md's "logged open and mentioned — not folded, not auto-dismissed"
  is superseded by the four-option decision prompt (including the explicit
  "Ask me later" defer);
- the lifecycle rule that a non-response leaves an item silently `open` —
  superseded by the explicit decision prompt: an item stays `undecided`, not
  silently decided.

The original advisor spec stays authoritative except where this one supersedes
it on the decision loop.

## Testing

Extends `tests/product-advisor/`, same gated/manual convention (decision flows are
interactive `AskUserQuestion`, not CI-automatable):

- **Backlog-state fixtures** — entries in each `decision:` state (`undecided`,
  `kept-open`, `promoted`, `promoted-now`) plus a legacy entry with **no**
  `decision:` line, to exercise the parser and the prompt-eligibility rule.
- **Manual procedures:**
  - each decision choice at a spec/plan gate produces the correct transition
    (`done` + fold-in edit / `wontfix` + reason / `promoted` + date / `kept-open`
    + date);
  - a `kept-open` item does **not** re-prompt on a later relevant run (mention
    only);
  - an `undecided` impl-origin item **does** prompt when relevant at a later spec
    run;
  - the standalone sweep covers all `undecided` items (unbounded — batched at
    up to 4 questions per `AskUserQuestion` call, iterated) and its option set
    omits "Fold in";
  - "own-brainstorm → now" surfaces the launch offer at the start of the next
    top-level run (`brainstorming`, `writing-plans`, or
    `subagent-driven-development`), including in a later session, and on
    "brainstorm now" starts the promoted item's brainstorm as the top-level
    cycle; on "continue" the offer repeats at the next non-promoted top-level
    run start;
  - with 5+ eligible items at one spec/plan gate, exactly the **4
    highest-confidence** items are prompted; the rest stay `undecided` and
    resurface later;
  - promotion close-out: when a promoted item's spec converges, its entry flips
    `open → done` with `resolution: promoted → spec at <path>`;
  - an abandoned promotion (launched outside the supported offer, or never
    launched) stays `open` under `promoted`/`promoted-now` and resurfaces in
    the sweep's optional revisit pass;
  - a legacy entry with no `decision:` field is treated as `undecided`;
  - **"Ask me later" / defer:** choosing "Ask me later" (own-spec/backlog set)
    or answering a fold-in-scoped decision question via the "Other" escape
    leaves the item `decision: undecided` (no mute), and it re-fires at the
    next relevant run; confirm it is distinct from "Keep open" (which sets
    `kept-open` and goes quiet);
  - **defer is a no-op on revisit items:** deferring a revisited `promoted-now`
    item in the sweep's pass 2 leaves its `decision:` unchanged — its launch
    intent is preserved and the run-start launch offer still fires;
  - **deferred-request resume:** after a "brainstorm now" launch, the promoted
    brainstorm's convergence offers to resume the captured `deferred-request:`;
    on yes the original skill+topic is re-invoked as the next top-level cycle
    (and that resumed run skips the run-start `promoted-now` check once); on
    no, the resume prompt fires, is declined, and the `deferred-request:` line
    is dropped; on an abandoned promoted brainstorm (never converges) the
    prompt never fires.

## Non-goals

- **No separate triage UI or new command surface.** Decisions ride existing
  pauses and the standalone sweep; no `/backlog` command, no TUI. The triage-only
  entry is a `triage` **argument on the existing `/product-advisor` command**
  reusing the existing sweep — not a new surface.
- **Not automatic backlog nagging.** No age-based or time-based force-surfacing;
  relevance + the user-triggered sweep are the only prompt triggers.
- **Not a change to the advisor agent.** The agent stays read-only; relevance and
  suggestion generation are unchanged.
- **No new dependencies.**

## Open questions

None blocking. The interactive decision flows will need adversarial manual
verification during implementation (per the fork's `writing-skills` discipline),
since they shape tuned parent-skill gate behavior.
