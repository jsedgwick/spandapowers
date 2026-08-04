---
name: product-advisor
description: "Non-blocking product-lens advisory pass run at Superpowers checkpoints. Dispatched by brainstorming (spec), writing-plans (plan), and subagent-driven-development (impl) AFTER their burndown pass and BEFORE their user-review gate. Dispatches a single product-advisor agent (light at spec/plan, deep at impl), reads/writes a persistent product backlog, de-dupes, and surfaces product/functional ideas — fold-in offers at the spec/plan gates, an end-of-run digest at impl. Never edits the artifact, never blocks a run. Also invokable directly by the user (or via the /product-advisor slash command) as a standalone deep pass over the whole docs/ tree + codebase."
---

# Product Advisor

## Overview

Run a single, non-blocking product-lens pass on the converged artifact. Surface product/functional ideas — missing capabilities, natural feature surfaces, product risks, UX friction — never implementation tweaks (the burndown reviewers own those). Remember ideas across runs in a persistent backlog, resurface relevant open ideas, and never re-pitch a dismissed one.

**This skill can never block or break a run.** Every failure mode degrades to "skip advisor, note it, continue."

**Announce at start — but only after the stage gate passes:** "Running product-advisor on the {stage} artifact." Run the stage gate below **first**. A gated-out pass must not announce that it is running and then immediately report that it isn't; on a skip, emit only the one-line skip notice.

## Spec

Authoritative behavior is defined in `docs/superpowers/specs/2026-07-24-product-advisor-design.md`. This skill file is the operational checklist; consult the spec for the why and the edge cases. The self-actuating backlog behavior (decision lifecycle, standalone sweep, transition ownership) is authoritatively defined in `docs/superpowers/specs/2026-07-24-self-actuating-backlog-design.md`, which supersedes the older spec in part.

## Inputs (provided by the parent skill at invocation)

- `stage` — `spec` | `plan` | `impl` | `standalone`
- `artifact_path` — the converged spec/plan; at `impl` and `standalone` **always the repo root**
- `diff_scope` — impl only: `{ diff_base, diff_paths }`. Standalone has none.
- `backlog_path` — path to `docs/superpowers/product-backlog.md`
- `origin_ref` — the **bare** spec name (spec stage), plan name (plan stage), or the run's plan name (impl — the stamp kind at impl is always `plan`) — no kind word, no quotes; the skill adds those when composing the `origin:` stamp (step 5). At `standalone` it defaults to `manual`. Stays with the skill; used only for the `origin:` stamp — **not** part of the agent prompt.
- `triage_only` — standalone only; default false. When true, the skill skips the deep pass + digest and enters directly at the sweep (see § "Standalone sweep (self-driven)").
- `advisor_intent` — `skip` | `force` | `unset`, supplied by the invoking parent. `unset` is the
  conservative default for ambiguous intent; it is not a skip.
- `resolved_config` — the run-level configuration value. At the three checkpoint-driven stages
  this is how the skill gets `advisor` and `advisor.stages`; absent, fail loudly naming the
  parent and dispatch nothing. At `stage=standalone` the skill is the top-level entry and
  resolves for itself instead, emitting I1's warning on a collapsed pair.

`standalone` is the **user-triggered** mode: the skill may be invoked directly (via the `/product-advisor` slash command or a plain skill request) with no parent. At `standalone`, `artifact_path` is the repo root, there is no `diff_scope`, the agent does a deep pass over the whole `docs/` tree + codebase, and — since no parent owns the invocation — the skill commits its own backlog append (see Parent commit ownership). Neither `advisor_intent` nor `advisor.stages` applies at this stage: invoking the skill directly *is* the explicit request, so `standalone` bypasses both (§ "Stage gate", carve-out).

## Configuration

This skill owns two config keys, both read from `resolved_config`: `advisor` (the model its
advisor agent dispatches on, at every stage and both depths) and `advisor.stages` (which stages
the checkpoint-driven pass runs at).

They are never read from a file here and never defaulted inline — the sole exception is
`stage=standalone`, where this skill is itself the top-level entry and performs the run-start
resolution below. See `config/spandapowers.md` for the layers and precedence.

**Run-start config resolution (precondition — `stage=standalone` only).** At the three
checkpoint-driven stages the parent resolves and passes `resolved_config`; at `stage=standalone`
this skill is itself the top-level entry and owns *resolution*. Before any dispatch:

1. Resolve both config sections across all three layers in precedence order **user > project > shipped** — `~/.claude/spandapowers.md`, then `<repo>/.spandapowers/config.md`, then `<plugin-root>/config/spandapowers.md`. Locate `<plugin-root>` in this order: **(a)** the **grandparent of this skill's own base directory**, when the harness states that directory at invocation (the Claude Code mechanism, confirmed in `docs/superpowers/plans/2026-07-27-environment-findings.md`); **(b)** when the harness states no base directory, resolve **`../../config/spandapowers.md` relative to the skill file's own directory** — a skill lives at `<plugin-root>/skills/<name>/SKILL.md`, so the plugin root is exactly two directories above it, and the config file is `config/spandapowers.md` beneath that root — because this plugin ships to harnesses that do not announce one, and config is a hard dependency on all of them; **(c)** only when both fail, apply the failure rule that follows. There is no environment variable to read for it, and a **guessed absolute path** is never an acceptable substitute — (b) is a relative resolution from a known anchor, not a guess. Fallback is per row. If the **shipped** file cannot be read by either (a) or (b), fail loudly naming the expected path and dispatch nothing. **A row that is present but unparseable in the *shipped* file is equally fatal — fail loudly naming the key and the file, and dispatch nothing.** It is not a fallback: there is no layer beneath it to fall back to.
2. **Warn on every fallback, in the optional layers.** A row that is present but unparseable in the user or project file emits one line naming the key and its originating file — `<file>: <key> = "<value>" is unparseable, falling back` — and then falls back to the next layer. A *missing* row does **not** warn: absence from a partial file is normal. This is the same warning `/spandapowers:config` replays, and its text must match that command's.
3. Hold the result as `resolved_config` for the whole run. Nothing re-reads the files mid-run.
4. **Compare the resolved `reviewer-a` and `reviewer-b`. If they are equal, emit one warning:** `reviewer-a and reviewer-b both resolve to <model> — cross-model review diversity is disabled. Proceeding as configured.` A standalone advisor run dispatches neither reviewer, but the warning is a property of the resolution, not of what the run goes on to dispatch: a user inspecting their config through this entry point must see the same thing every other entry point shows.
5. **Forward `resolved_config` to nothing.** This skill dispatches only its own advisor agent, whose model comes from the `advisor` role it reads directly.

At the three checkpoint-driven stages, **do not run this block** — consume the passed
`resolved_config` instead, and fail loudly if it is absent. Re-resolving there would reintroduce
the second resolution point this design removes.

## The backlog file

`docs/superpowers/product-backlog.md`. Markdown, one section per idea, append-ordered (oldest first). Created on first write; never scaffolded empty.

```markdown
# Product Backlog

Product-side ideas surfaced by the product-advisor across runs.
Status: open | done | wontfix. Do not delete entries — set status instead.

## PB-0001 — <title copied verbatim from the agent's summary>
- status: open
- decision: undecided
- summary: <the agent's one-line summary — the de-dup key, verbatim>
- observed: 1 · last 2026-07-24
- origin: spec · 2026-07-24 · spec "some-feature"
- value: <full prose, stored so a resurface needs no re-derivation>
- suggestion: <full prose>
```

- **`decision:` field** (self-actuating backlog) — every `open` entry carries a
  `decision:` line: `undecided` | `kept-open · <date>` | `promoted · <date>` |
  `promoted-now · <date>`. A **missing** `decision:` on an `open` entry is read
  as `undecided` (backward-compatible with pre-feature entries). Full semantics:
  see `docs/superpowers/specs/2026-07-24-self-actuating-backlog-design.md`
  § "Decision state in the backlog".
- **`observed:` field** — `N · last <date>`. How many times the advisor has
  independently rediscovered this idea, and when it last did. Incremented by the
  re-observation branch of step 4. A **missing `observed:` reads as
  `1 · last <the entry's origin date>`** — the same backward-compatible discipline
  the missing `decision:` line has. **No backfill is performed on existing
  entries and none is needed.** It is the tiebreak inside a decision bucket for
  `/backlog`'s ordering; an idea the system keeps rediscovering is worth deciding
  on now.

**Lifecycle — three outcomes, stated once here:**

- Every idea is written `open`.
- An idea the user **accepts as a fold-in** → `open → done`, with a `resolution:` line noting it was folded into the spec/plan.
  - A `promoted`/`promoted-now` item also goes `open → done` — at its launched brainstorm's convergence, with `resolution: promoted → spec at <path>` (performed by brainstorming; see the self-actuating-backlog spec § "Own-brainstorm → now" mechanics / promotion close-out).
- An idea the user **explicitly dismisses** → `open → wontfix`, with a `resolution:` line recording the user's reason. `wontfix` requires an explicit dismissal — never silence.
- An idea the user defers — the explicit "Ask me later"/defer outcome of its decision prompt (§ "Decision question sets") — **stays `open` with its existing `decision:` unchanged** (defer is a no-op: `undecided` for a never-decided item; a sweep-revisit item keeps its `kept-open`/`promoted`/`promoted-now`; a legacy entry keeps no `decision:` line) and remains in the resurfacing pool. Deferral is an explicit prompt outcome, never a silent non-response. `own-spec`- and `backlog`-scoped ideas are logged `open` and get their own decision prompt (the no-fold-in option set) — never auto-dismissed.

These transitions are **parent-owned at the spec/plan gates** (the parent owns the gate) and **self-driven by this skill at standalone** (the sweep); the agent never performs them. Re-pitch prevention comes from `wontfix`/`done` entries being seen in de-dup (step 4) and `wontfix` entries appearing in the agent's `open_backlog` digest.

## Decision question sets

At a spec/plan gate, the parent drives one conversational decision per
eligible item, per the contract below. Option set by `scope-hint`:

- `fold-in`-scoped, five numbered options: `1.` Fold in now · `2.` Give it
  its own brainstorm · `3.` Keep open · `4.` Dismiss · `5.` Ask me later.
- `own-spec`/`backlog`-scoped, four numbered options: `1.` Give it its own
  brainstorm · `2.` Keep open · `3.` Dismiss · `4.` Ask me later.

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

Choice → effect (authoritative table: spec § "The decision question sets"):
`Fold in now` → `status: done` + apply fold-in edit; `Own brainstorm` → ask
"now/later" → `promoted-now`/`promoted`; `Keep open` → `kept-open` (mute, goes
quiet); `Dismiss` → `wontfix` + reason; **`Ask me later`/defer → no-op on the
item's existing `decision:`** (gate items stay `undecided` and re-fire; sweep
revisit items keep their value). A reply that engages the item but is
non-committal or unreadable as a choice = defer; "defer the rest" defers all
remaining items and ends the walk. Walks are uncapped — every eligible item
is prompted, per the contract above.

**Eligibility** (which items get a decision prompt): new-after-de-dup items, and
`undecided` items the agent resurfaced this run. `kept-open`/`promoted`/
`promoted-now` resurfaced items are **mentioned, not prompted**. See spec
§ "The prompt-eligibility rule".

## Loop / sequence

**Stage gate (before step 1).** Resolve `advisor.stages` from `resolved_config` and combine with
`advisor_intent`, same table as the burndown gate: `skip` → return; `force` → run; `unset` → run
iff `stage` is listed. On a config-gated skip return the one-line notice
`product-advisor: skipped by config ({stage} not in advisor.stages)` **without reading the
backlog or dispatching**.

**Carve-out:** `stage=standalone` — the `/product-advisor` slash command and direct user
invocation — **bypasses both the intent check and `advisor.stages` entirely.** Invoking it *is*
the explicit request, and explicit intent wins.

1. **Announce:** "Running product-advisor on the {stage} artifact."

2. **Read the backlog.** Parse **all** entries of `backlog_path` (every status: `open`, `wontfix`, `done`) into an internal index of `PB-NNNN` + status + `summary`, for de-dup in step 4. Build `open_backlog` — the **agent-facing subset** — from the `open` + `wontfix` entries (per entry: `PB-NNNN` + status + summary). Missing file → treat as empty (and remember the next ID is `PB-0001`). Determine the next free `PB-NNNN` as one past the highest existing ID.

3. **Dispatch the agent** — single Task call with the `product-advisor` agent:
   - `stage=spec` or `plan` → the `advisor` model, `depth="light"`
   - `stage=impl` or `stage=standalone` → the `advisor` model, `depth="deep"`
   - The stage → **depth** mapping is the single source of truth; parents never pass `depth`.
     The model comes from the `advisor` config role at every stage.
   - Pass in the prompt: `stage`, `artifact_path`, `open_backlog`, `depth`, `current_date` (and at impl `diff_scope`; standalone passes none). Obtain `current_date` deterministically by running `date +%Y-%m-%d` via Bash (or use a date the parent passed) — never recall it. `origin_ref` stays with the skill (step 5), not the agent.
   - **Failure:** agent crash OR malformed output → retry once; a second consecutive failure → skip advisor for this stage with a one-line notice, and return. Never abort the parent.
   - If the agent returns exactly `No suggestions.` → note "product-advisor: no suggestions". At `spec`/`plan`/`impl`, return (no gate, no write). At `standalone`, do NOT return early: skip the digest but still fall through to the Standalone sweep (§ "Standalone sweep (self-driven)") and its self-commit before returning — a run with nothing new must still offer to triage stale `undecided` items.

4. **De-dup** (performed by the skill, never the agent — via exact `PB-NNNN` collisions and title-normalized `summary` matches; no fuzzy full-prose comparison). "Title-normalized": the key is the `summary` line; normalization = lowercase, trim, collapse internal whitespace, strip trailing punctuation; equality after that is a match.
   - `resurface PB-NNNN` → validate the ID is real and still `open`. A bad/stale reference (unknown ID, or the entry is `wontfix`/`done`) drops **only that one suggestion**; the rest proceed. (This is the authoritative rule — "skip advisor for this stage" is reserved for crash/malformed-output only.)
   - `new-idea` → compare its normalized `summary` against `open`, `wontfix`, and `done` entries:
     - match with an `open` entry → **re-observation**: treat as `resurface PB-NNNN` (counted in `{m} resurfaced`); surface the entry's **stored** prose, discard the fresh derivation, and do not modify the entry body **except its `observed:` line, which is the one carve-out**: increment its count and set its date to `current_date`. If the entry has no `observed:` line (every entry written before this change), **write one**, as `observed: 2 · last {current_date}` — the missing line reads as `1`, and this is its second observation. No duplicate entry.
     - match with a `wontfix`/`done` entry → **dropped** (optionally surfaced as "previously dismissed: PB-NNNN"); never appended.
     - otherwise → genuinely new.

5. **Persist.** Append **all** genuinely-new ideas (including `fold-in`-scoped ones) to `backlog_path`, each with: a fresh `PB-NNNN`; `status: open`; the agent's `summary` copied **verbatim** as both the entry heading title and the `summary:` line; an `origin:` stamp of `{stage} · {current_date} · {kind} "{origin_ref}"` — where `{kind}` is determined by stage: `spec` at spec stage, `plan` at plan stage, and `plan` at impl (SDD always executes a plan); the skill composes the kind word and quotes around the bare `origin_ref` (e.g., `spec · 2026-07-24 · spec "some-feature"`). **Exception — `standalone`:** `origin_ref` is the literal `manual` (not an artifact name), so the stamp is the bare `standalone · {current_date} · manual` with no kind word or quotes. Also append the full `value`/`suggestion` prose. Each new entry is written `observed: 1 · last {current_date}` (its first observation is the one that created it — the same `{current_date}` the `origin:` stamp uses, obtained by running `date +%Y-%m-%d`, never recalled) and `decision: undecided` (the spec/plan gate decides it in the same run; impl leaves it `undecided`; standalone may decide it via the sweep). The skill writes the file; the agent never touches it. This skill makes **no commit** at spec/plan/impl — the parent commits the append (see Parent commit ownership); at standalone, where no parent exists, the skill commits its own append.

6. **Surface** (stage-dependent). Order suggestions by `confidence` (high → med → low); show the confidence as a tag on each. At a **spec/plan gate** the decision walk instead runs oldest-first — origin-date order with confidence as the same-date tiebreak — so surface gate suggestions in that order too; the walk order and the surfaced order must not diverge. At **impl and standalone** the confidence order above is unchanged (the standalone sweep is the deliberate exception: it walks in backlog order, and the digest's order does not bind it). Resurfaced ideas carry the fresh `scope-hint`/`confidence` the agent emitted, so they classify and sort like new ones.
   - **spec / plan** — return the suggestions to the parent for presentation at its existing review gate: "the advisor surfaced N product ideas; the `fold-in` ones I can add to the {spec|plan} now; all are logged `open` in the backlog." The return includes an **eligibility list** partitioned into a *prompt* bucket (genuinely-new items + `undecided` items resurfaced this run) and a *mention* bucket (resurfaced `kept-open`/`promoted`/`promoted-now` items — surfaced for context, no decision question); the parent drives one decision question per prompt-bucket item at its gate (§ "Decision question sets"; spec § "The prompt-eligibility rule").
   - **impl** — return an **end-of-run digest**: a markdown summary with each idea's full `value`/`suggestion` prose. **Print-only — never written to a file.** No gate. Every impl idea is logged `open` regardless of `scope-hint`.
   - **standalone** — prints the same **print-only** on-demand digest as impl (never written to a file), every idea logged `open`. The differences: the trigger (user-invoked), the scope (whole `docs/` + codebase, not a diff), and the run does not end at the digest — the skill then self-drives the two-pass triage sweep, driving interactive decisions and self-committing; see § "Standalone sweep (self-driven)".

7. **Return** a trajectory line: `product-advisor: {stage}, {n} new, {m} resurfaced`. The skill returns before the parent's gate, so it cannot know the fold-in count — the **parent** reports `{k} folded in` after its gate resolves.

### Standalone sweep (self-driven)

After the standalone digest, the skill self-drives a two-pass triage (no parent):

1. **Always-offered triage of `undecided`** — if any `undecided` open items
   exist, offer "N open ideas have never been decided — triage them now?"; if
   yes, run the decision flow (§ "Decision question sets", no-fold-in set) over
   **all** `undecided` items, unbounded, walked one item per message in
   backlog order per the conversational decision contract (§ "Decision
   question sets"), opened with the count and the "defer the rest" exit ramp.
2. **Optional revisit of decided-but-open** — then, if any `kept-open` /
   still-`open` `promoted`/`promoted-now` items exist, offer "also revisit N
   kept-open / still-open promoted items?"; if yes, run the same flow over them.
   Defer here is a **no-op** (preserves each item's existing `decision:`, e.g. a
   `promoted-now` launch intent).

The skill commits the backlog itself after the sweep, only if the file changed
(`git add docs/superpowers/product-backlog.md && git commit -m "docs(product-backlog): standalone sweep decisions"`).
Full detail: spec § "The decision question sets" / "At the standalone sweep".

**Triage-only mode.** When invoked with `stage=standalone`, `triage_only=true`
(e.g. via `/product-advisor triage` or a plain "triage the backlog" request), the
skill skips the deep-pass dispatch (Loop step 3) and the digest entirely and
enters directly at this two-pass sweep, then self-commits. All sweep rules
(passes, eligibility, self-commit) are identical — only the
deep-pass/digest is skipped. A full standalone run still ends with the sweep as
before.

### Run-close spend report — `stage=standalone` only

**Run-close spend report — `stage=standalone` only.** A standalone advisor run is real spend and
must report it: dispatch count, wall-clock and tokens by role and by pass. The three
checkpoint-driven stages report through their parent instead and add nothing here.

Emit it after the sweep and its self-commit, as the last thing the standalone run does. Take the
figures from each dispatch's usage block (`subagent_tokens`, `duration_ms`). No currency figure is
reported; if a cost figure is ever shown it must be **visibly labelled an estimate**. If a build
stops returning the usage block, say token figures are unavailable rather than silently omitting
them.

## Parent commit ownership

The skill writes the backlog and, except at standalone, never commits — a parent owns the commit. Every stage has a named committer:

- **spec** — `brainstorming` stages and commits the backlog append after its user-review (spec-review) gate resolves (together with any accepted fold-in edits, or on its own if none accepted).
- **plan** — `writing-plans` does the same as part of its Execution Handoff (writing-plans has no separate plan-review gate; the Handoff's user exchange is its natural pre-execution pause and serves as the advisory gate).
- **impl** — SDD commits the backlog append **before** invoking `finishing-a-development-branch`, so the tree is clean entering finishing. (The impl digest is print-only, so the append is the only advisor artifact to commit.)
- **standalone** — no parent exists, so **the skill commits the backlog append itself** after writing it (`git add docs/superpowers/product-backlog.md && git commit -m "docs(product-backlog): capture standalone product ideas"`), only if the file changed.

An `observed:` increment dirties `product-backlog.md`, so it is picked up by each parent's existing
"commit the backlog only if dirty" condition. **No new commit and no new commit condition.**

## Guarantees

- **Never blocks or breaks a run.** Crash/malformed output → one retry → skip-and-note. Missing backlog file → treated as empty. Bad/stale PB reference → drops only that one suggestion. At `standalone`, a failed self-commit (the one place this skill touches git) is likewise non-fatal: report it and continue — the backlog file is still written, so the user can commit it manually.
- **Read-only against artifacts.** The advisor proposes; parents own every spec/plan edit and commit. This preserves the existing burndown → user-review contract.
- **The agent never writes the backlog.** All writes are host-side: the skill appends; status transitions are parent-applied at the spec/plan gates and skill-applied at standalone (the sweep).
