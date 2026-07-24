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
   digest it offers to triage **all** still-`undecided` items. This guarantees
   nothing rots without ever injecting off-topic prompts into unrelated work.
3. **Volume is bounded by relevance** → one decision question per relevant item;
   a triage multi-select is only a fallback for the rare >4-in-one-run case.
4. **Own-brainstorm → ask "now or later" per item.** "Now" means *launch at the
   current run's handoff boundary* (never a nested brainstorm); "later" leaves the
   item ready to start.
5. **Decided items go quiet.** A `kept-open` item still resurfaces as a *mention*
   but never re-prompts; the standalone sweep is where it can be revisited.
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
  resurfaces as a mention, but **never re-prompts**. Revisit only via the sweep.
- **`promoted · <date>`** — user chose "own brainstorm." Stays `open` until that
  brainstorm converges, then → `done`.

Once an item leaves `open` (→ `done` via fold-in or a completed promotion, or →
`wontfix` via dismissal) it carries the existing `resolution:` line and `decision:`
is moot.

**Backward compatibility:** a missing `decision:` line on an `open` entry is read
as `undecided`. The three entries already in the backlog (`PB-0001`–`PB-0003`,
written before this field existed) therefore become eligible automatically — no
migration step.

**Uniform persist:** the skill writes every new item `decision: undecided` at
persist time (skill step 5). The spec/plan gate then decides it **in the same
run**; impl/standalone leave it `undecided`. A run aborted mid-decision leaves
items `undecided` — they resurface later; no data is lost.

## The prompt-eligibility rule

At a spec/plan gate, fire a decision question for an open item **iff**:

- it is **new** this run (the advisor surfaced it as a `new-idea`), OR
- it is **`decision: undecided`** AND the advisor emitted a `resurface PB-NNNN`
  for it this run (i.e., relevant).

`kept-open` and `promoted` items that resurface are **mentioned, not prompted**.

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
| **Own brainstorm** | `decision → promoted · <date>` (stays `open`) | then ask **"now or later?"** — "now" flags start-at-handoff; "later" leaves it ready |
| **Keep open** | `decision → kept-open · <date>` (stays `open`) | goes quiet — no re-prompt |
| **Dismiss** | `status → wontfix` | one-line free-text follow-up captured as `resolution:` |

Up to 4 items ride one `AskUserQuestion` call. If more than 4 are eligible in a
single run, present a triage multi-select first ("pick which to act on now — the
rest stay as they are"), then decide only the picked ones; unpicked stay
`undecided`.

### At the standalone sweep (no artifact — no fold-in)

After the deep-pass digest, if any `undecided` open items exist, offer: *"N open
ideas have never been decided — triage them now?"* If yes, run the same per-item
flow over **all** `undecided` items (not relevance-filtered — this is the
deliberate clear-house). The option set **drops "Fold in"** (nothing to fold into):
`[Give it its own brainstorm] [Keep open] [Dismiss]` — consistent with impl and
standalone having no fold-in path.

### Skip interaction

If `advisor_skip` is set for a run, the whole advisory — including decision prompts
— is skipped; `undecided` items simply wait for a future run or the sweep.

## "Own-brainstorm → now" mechanics

"Now" must not nest a brainstorm inside the running one. It is defined as **launch
at the current run's handoff boundary**:

- The item is marked `decision: promoted · <date>` and flagged start-now
  (transient run state, not a persisted backlog field).
- When the current run reaches its natural handoff (brainstorming → writing-plans,
  or the plan/impl run completes), the orchestrator surfaces it prominently:
  *"You promoted PB-0007 to start now — kick off its brainstorm?"* On yes it
  invokes `brainstorming` for that item as the next top-level cycle.
- "Later" leaves the item `promoted` to surface at run-end and in the sweep.

Either way there is no nesting; the prompt rides a handoff that already happens.

**Promotion close-out:** when a `promoted` item's brainstorm is launched, it is
tagged with the PB-id so the resulting spec's completion flips that entry
`open → done` (`resolution: promoted, spec written at <path>`). An abandoned
promotion stays `promoted` and resurfaces in the sweep — no orphan.

## Surfaces that change

The `product-advisor` **agent is unchanged**. Four host-side surfaces change:

- **`skills/product-advisor/SKILL.md`** — parse/write the `decision:` field
  (missing = `undecided`); persist new items `decision: undecided`; return to the
  parent an **eligibility list** (new + `undecided`-and-resurfaced → prompt;
  `kept-open`/`promoted` resurfaced → mention). At standalone, self-drive the
  sweep and its question sets, then self-commit.
- **`skills/brainstorming/SKILL.md`** — at the User Review Gate, drive the per-item
  question sets over the eligibility list, apply outcomes, perform fold-in edits,
  then the existing backlog commit. Handle the promotion-close-out flip when a
  spec launched from a promoted item converges.
- **`skills/writing-plans/SKILL.md`** — the same decision flow at the Execution
  Handoff.
- **`commands/product-advisor.md`** (standalone) — unchanged invocation; the sweep
  behavior lives in the skill.

Existing control flow in each parent is untouched — the decision prompts slot into
pauses that already exist, and "now" rides the handoff that already happens.

## Testing

Extends `tests/product-advisor/`, same gated/manual convention (decision flows are
interactive `AskUserQuestion`, not CI-automatable):

- **Backlog-state fixtures** — entries in each `decision:` state (`undecided`,
  `kept-open`, `promoted`) plus a legacy entry with **no** `decision:` line, to
  exercise the parser and the prompt-eligibility rule.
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
  - "own-brainstorm → now" surfaces the launch-at-handoff prompt and, on yes,
    starts the promoted item's brainstorm as the next top-level cycle;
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
