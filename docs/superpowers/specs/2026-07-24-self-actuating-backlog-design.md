# Self-Actuating Product Backlog — Design

**Date:** 2026-07-24
**Status:** Approved design, pre-implementation
**Author:** brainstormed with the human partner via `spandapowers:brainstorming`
**Refines:** the hard half of `PB-0001` in `docs/superpowers/product-backlog.md`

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
— plus one deliberate, user-triggered clear-house sweep so nothing rots forever.

## Locked-in decisions

1. **Relevance-filtered per-run prompts.** At a spec/plan gate, a decision prompt
   fires for an open item iff it is (new this run) OR (`decision: undecided` AND
   the advisor judged it relevant this run). Relevance reuses the *existing*
   resurfacing mechanism — the agent already emits `resurface PB-NNNN` for open
   items relevant to the current artifact; no new relevance machinery is added.
2. **Standalone sweep is the catch-all.** The user-triggered `/product-advisor`
   standalone run doubles as the "review everything" surface: after its deep-pass
   digest it triages **all** still-`undecided` items, and optionally revisits
   decided-but-open ones (see "At the standalone sweep" for the two-pass scope).
   This guarantees nothing rots without ever injecting off-topic prompts into
   unrelated work.
3. **Volume is bounded by relevance** → one decision question per relevant item,
   up to 4 items per run; if more are eligible, only the 4 highest-confidence
   items are prompted this run and the rest stay `undecided`.
4. **Own-brainstorm → ask "now or later" per item.** "Now" means *launch as the
   next top-level cycle once the current work hands off* — per-surface rules in
   the "Own-brainstorm → now" mechanics section; never a nested brainstorm,
   never preempting in-flight work. "Later" leaves the item ready to start.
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
  close-out as `promoted`; the start-now intent is persisted here so any later
  session honors it by surfacing the launch offer at the item's per-surface
  launch point (or the next run start).

Once an item leaves `open` (→ `done` via fold-in or a completed promotion, or →
`wontfix` via dismissal) it carries the existing `resolution:` line and `decision:`
is moot.

**Backward compatibility:** a missing `decision:` line on an `open` entry is read
as `undecided`. The three entries already in the backlog (`PB-0001`–`PB-0003`,
written before this field existed) therefore become eligible automatically — no
migration step.

**Uniform persist:** the skill writes every new item `decision: undecided` at
persist time (skill step 5). The spec/plan gate then decides it **in the same
run**; impl leaves it `undecided`; standalone persists `undecided`, then may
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
**mentioned, not prompted**.

## The decision question sets

### At a spec/plan gate (artifact exists — fold-in available)

Per eligible item, one question:

```
PB-0007 — "Offline-first sync"   [confidence: high]
  → [Fold into this spec/plan now] [Give it its own brainstorm] [Keep open] [Dismiss]
```

| Choice | Backlog effect | Side effect |
|---|---|---|
| **Fold in now** | `status → done`; `resolution: folded into <artifact>` | apply the fold-in edit to the current spec/plan |
| **Own brainstorm** | `decision → promoted-now · <date>` ("now") or `promoted · <date>` ("later"); stays `open` | then ask **"now or later?"** — "now" launches per the per-surface rules below; "later" leaves it ready |
| **Keep open** | `decision → kept-open · <date>` (stays `open`) | goes quiet — no re-prompt |
| **Dismiss** | `status → wontfix` | one-line free-text follow-up captured as `resolution:` |

The option set varies by the item's `scope-hint`: `fold-in`-scoped eligible
items get the full four options above; `own-spec`- and `backlog`-scoped items
get the three-option set `[Give it its own brainstorm] [Keep open] [Dismiss]` —
no fold-in — matching the sweep's option set.

Decision questions are issued up to 4 items per `AskUserQuestion` call. If more
than 4 items are eligible in a single run, prompt decisions for the **4
highest-confidence** items this run and leave the rest `undecided` — they
resurface at the next relevant run or in the sweep.

### At the standalone sweep (no artifact — no fold-in)

The sweep's scope is defined here, once, in two passes:

1. **Mandatory triage of `undecided` items.** After the deep-pass digest, if any
   `undecided` open items exist, offer: *"N open ideas have never been decided —
   triage them now?"* If yes, run the same per-item flow over **all** `undecided`
   items (not relevance-filtered — this is the deliberate clear-house).
2. **Optional revisit of decided-but-open items.** Then, if any `kept-open` or
   stalled `promoted`/`promoted-now` items exist, offer a second pass: *"also
   revisit N kept-open / stalled-promoted items?"* If accepted, run the same
   per-item flow over those decided-but-still-`open` entries. This is the only
   surface where decided items are re-prompted — it is what keeps the "nothing
   rots forever" guarantee true.

In both passes the option set **drops "Fold in"** (nothing to fold into):
`[Give it its own brainstorm] [Keep open] [Dismiss]` — consistent with impl and
standalone having no fold-in path.

### Skip interaction

If `advisor_skip` is set for a run, the whole advisory — including decision prompts
— is skipped; `undecided` items simply wait for a future run or the sweep.

## "Own-brainstorm → now" mechanics

"Now" must not nest a brainstorm inside the running one, and it never preempts
or replaces the work in flight — the promoted brainstorm always queues behind
it. The item is marked `decision: promoted-now · <date>` — a **persisted**
backlog value, not transient run state — so the intent survives a session
boundary: any later session honors it by surfacing the launch offer at the next
run start or launch point. The launch point is defined per surface:

- **Spec gate:** the promoted item's brainstorm is offered as the next top-level
  cycle **after** the current spec's downstream work (its plan, and impl if run
  in-session) hands off — not mid-cycle. It never interrupts writing the
  current spec's plan.
- **Plan gate (Execution Handoff):** the offer is made after the Execution
  Handoff exchange completes and before dispatching the execution skill.
- **Standalone sweep:** the promoted item's brainstorm launches as the next
  top-level cycle after the sweep completes.

At the launch point the orchestrator surfaces it prominently: *"You promoted
PB-0007 to start now — kick off its brainstorm?"* On yes it invokes
`brainstorming` for that item as the next top-level cycle. "Later" (`decision:
promoted · <date>`) leaves the item to surface at run-end and in the sweep's
optional revisit pass.

**Promotion close-out:** when a promoted item's brainstorm is launched via the
run-end / sweep launch offer, the orchestrator passes `PB-NNNN` into the
`brainstorming` invocation; `brainstorming` records it in the new spec's context
file as a `Promoted-from: PB-NNNN` line. On that spec's convergence (spec
written and committed — not plan or impl completion), the entry flips
`open → done` with `resolution: promoted → spec at <path>`. Only launches
through this supported offer carry the tag: a plain user-initiated brainstorm
that doesn't go through the offer won't auto-close the entry — the item stays
`promoted` and the sweep's optional revisit pass catches it, so "no orphan"
still holds via the sweep.

## Surfaces that change

The `product-advisor` **agent is unchanged**. Four host-side surfaces change:

- **`skills/product-advisor/SKILL.md`** — parse/write the `decision:` field
  (missing = `undecided`); persist new items `decision: undecided`; return to the
  parent an **eligibility list** (new + `undecided`-and-resurfaced → prompt;
  `kept-open`/`promoted`/`promoted-now` resurfaced → mention). At standalone,
  self-drive the two-pass sweep and its question sets, then self-commit.
- **`skills/brainstorming/SKILL.md`** — at the User Review Gate, drive the per-item
  question sets over the eligibility list, apply outcomes, perform fold-in edits,
  then the existing backlog commit. Handle the promotion-close-out flip when a
  spec launched from a promoted item (carrying its `Promoted-from: PB-NNNN`
  line) converges.
- **`skills/writing-plans/SKILL.md`** — the same decision flow at the Execution
  Handoff.
- **`commands/product-advisor.md`** (standalone) — unchanged invocation; the sweep
  behavior lives in the skill.

Existing control flow in each parent is untouched — the decision prompts slot into
pauses that already exist, and "now" launches only at the per-surface points
defined in the mechanics section above.

**Relationship to the product-advisor spec:** this spec **amends**
`docs/superpowers/specs/2026-07-24-product-advisor-design.md`. The
implementation must update two of its shipped statements: the skill's
standalone behavior (now a sweep with interactive decisions, not only a
print-only digest), and the ownership split — post-gate transitions remain
parent-owned at spec/plan while the skill self-drives decisions only at
standalone. The original advisor spec stays authoritative except where this one
supersedes it on the decision loop.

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
  - the standalone sweep covers all `undecided` items and its option set omits
    "Fold in";
  - "own-brainstorm → now" surfaces the launch offer at its per-surface launch
    point and, on yes, starts the promoted item's brainstorm as the next
    top-level cycle;
  - with 5+ eligible items in one run, exactly the **4 highest-confidence**
    items are prompted; the rest stay `undecided` and resurface later;
  - promotion close-out: when a promoted item's spec converges, its entry flips
    `open → done` with `resolution: promoted → spec at <path>`;
  - an abandoned promotion (launched outside the supported offer, or never
    launched) stays `promoted` and resurfaces in the sweep's optional revisit
    pass;
  - a legacy entry with no `decision:` field is treated as `undecided`.

## Non-goals

- **Not a standalone triage UI/command.** Decisions ride existing pauses and the
  standalone sweep; no separate `/backlog` command or TUI.
- **Not automatic backlog nagging.** No age-based or time-based force-surfacing;
  relevance + the user-triggered sweep are the only prompt triggers.
- **Not a change to the advisor agent.** The agent stays read-only; relevance and
  suggestion generation are unchanged.
- **No new dependencies.**

## Open questions

None blocking. The interactive decision flows will need adversarial manual
verification during implementation (per the fork's `writing-skills` discipline),
since they shape tuned parent-skill gate behavior.
