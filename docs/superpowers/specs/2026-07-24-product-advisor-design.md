# Product Advisor — Design

**Date:** 2026-07-24
**Status:** Approved design, pre-implementation
**Author:** brainstormed with the human partner via `spandapowers:brainstorming`

## Problem

Superpowers' review machinery is entirely **implementation-facing**. The
`burndown-reviews` loop (Fable + Opus reviewers + a fixer) catches correctness,
quality, and scope-drift defects in specs, plans, and code. Nothing in the
system ever steps back and asks the **product/functional** question: *given
what we're building and what the codebase already is, is there a capability
users need that we're not considering?*

The human partner wants a sibling to the burndown reviewer that runs at the same
checkpoints but through a **product lens** — surfacing functional ideas (missing
capabilities, natural feature surfaces, product risks, UX friction), never
implementation tweaks. It should be advisory, remember its ideas across runs,
and deliver its best big-picture thinking after implementation.

## The boundary (load-bearing)

The advisor reasons about **what the product does for a user**, never **how the
code is built**. This distinction is the single most important part of the
design; the agent's value depends on holding it.

| ✅ In scope — product / functional | ❌ Out of scope — implementation (burndown reviewers own this) |
|---|---|
| A capability users are missing ("no way to undo a delete") | "extract this into a helper function" |
| A feature the codebase makes natural ("you have a plugin loader → a plugin marketplace is a product surface") | "this loop could be O(n) instead of O(n²)" |
| A product risk ("this may solve a problem users don't have") | "add a test for the empty-list case" |
| A user-facing gap ("export exists but not import") | "rename this variable / restructure this module" |
| Feature sequencing/priority ("ship read-only sharing before edit sharing") | "this file is too long, split it" |
| UX / workflow friction ("users must configure X before every run — make it a default") | "swap this dependency / refactor this abstraction" |

**The hard rule (goes verbatim into the agent prompt):**

> Every suggestion must name a **user** and a **capability or outcome** for that
> user. If you cannot state "*a user who wants to ___ can't currently ___, and
> this would let them*," it is not a product idea — drop it. Never suggest code
> refactors, tests, performance tweaks, renames, or restructuring; the burndown
> reviewers own all of that. When in doubt, stay silent — `No suggestions.` is a
> better outcome than an implementation note in disguise.

The "name a user + a capability" test is the primary filter: an implementation
tweak cannot pass it, because there is no user story behind "extract a helper."
The agent file also carries a **negative-example block** — impl-flavored
suggestions labelled "NOT your job — do not emit" — so the boundary is trained
by example as well as by rule.

## Architecture

Two new components mirroring the existing `burndown-reviews` / `burndown-reviewer`
pair, plus one persistent artifact.

- **`product-advisor` agent** (`agents/product-advisor.md`, `model: inherit`) —
  a subagent with the product lens. Reads the converged artifact + the open
  backlog (+ a full codebase pass at impl). Returns structured product
  suggestions. Never edits code or the artifact — purely generative.
- **`product-advisor` skill** (`skills/product-advisor/SKILL.md`) — the
  orchestrator. Dispatches the agent, reads/writes the backlog, de-dupes, and
  decides how output surfaces (fold-in offer vs. end-of-run digest). Non-blocking
  by contract.
- **`docs/superpowers/product-backlog.md`** — the persistent, bidirectional
  backlog. One entry per idea, status-tracked, never deleted.

### Data flow

```
                    ┌─────────────────────────────────────────┐
                    │  docs/superpowers/product-backlog.md      │
                    │  (persistent, read + write)               │
                    └───────▲───────────────────────▲───────────┘
                            │ read open+wontfix      │ append new
     ┌──────────────────────┴──────┐                 │
spec │ brainstorming ──► product-advisor skill ──► agent (Fable, light)
     │                      └─ surfaces at EXISTING spec-review gate:
     │                         "fold any of these N ideas in?"
     ├──────────────────────────────
plan │ writing-plans ──► product-advisor skill ──► agent (Fable, light)
     │                      └─ surfaces at EXISTING plan-review gate
     ├──────────────────────────────
impl │ SDD ──► product-advisor skill ──► agent (Opus, DEEP)
     │                      └─ end-of-run DIGEST (no gate) + append to backlog
     └──────────────────────────────
```

**Ordering relative to burndown:** at each checkpoint the advisor runs **after**
`burndown-reviews` terminates (so it reasons about the converged, clean
artifact) and **before** the parent's user-review gate (so its suggestions can
ride that existing gate — no second interruption).

### The staged-cost principle

Blocking behavior tracks the cost of changing direction:

| Stage | Depth | Model | Surfaces at | Rationale |
|---|---|---|---|---|
| spec | light | Fable | existing spec-review gate (fold-in offered) | redirect is cheap; no plan/code yet |
| plan | light | Fable | existing plan-review gate (fold-in offered) | redirect still cheap; no code yet |
| impl | deep | Opus | end-of-run digest (backlog; no gate) | redirect is expensive → ideas become backlog |

Light spec/plan passes are cheap and grounded in what's being touched; the single
deep read at impl is where "look over all the code and have a big idea" pays off,
and it's paid once per run on the model best suited to high-judgment synthesis.

## The backlog file

**Path:** `docs/superpowers/product-backlog.md` (alongside `specs/` and `plans/`).

Markdown, one section per idea, machine-appendable and line-oriented for clean diffs:

```markdown
# Product Backlog

Product-side ideas surfaced by the product-advisor across runs.
Status: open | done | wontfix. Do not delete entries — set status instead.

## PB-0007 — Offline-first sync for the mobile client
- status: open
- origin: impl · 2026-07-24 · spec "realtime-collab"
- value: <full prose — who it's for, what problem it solves, why now, the
  evidence in the artifact/codebase that prompted it>
- suggestion: <full prose — rough shape, sequencing, adjacent opportunities>
- tags: sync, mobile, retention

## PB-0006 — Merge the settings and profile screens
- status: wontfix
- origin: plan · 2026-07-20 · spec "user-settings"
- value: <full prose>
- suggestion: <full prose>
- resolution: Declined 2026-07-22 — kept separate for permission-boundary reasons.
```

**Rules:**

- **Stable IDs** — `PB-NNNN`, monotonic, never reused. Enables cross-session
  resurfacing ("PB-0007 is still open and relevant here").
- **Never delete** — status transitions only (`open → done` / `wontfix`).
  `wontfix` entries keep a `resolution:` line so the advisor never re-pitches a
  dismissed idea.
- **Full prose stored** — the backlog holds the complete `value` and `suggestion`
  prose so a resurfaced idea arrives with its argument intact, no re-derivation.
- **Origin line** — stage · date · originating spec/run, for traceability.
- **De-dup on write** — before appending, the advisor scans existing `## PB-`
  headings + status lines; a substantial match with an open entry is treated as
  a re-observation (no duplicate created). Full bodies are read only for entries
  actually being resurfaced or written, so read cost stays bounded as the file
  grows.
- **Dates** — stamped from the real current date passed in by the skill
  (subagents cannot call `Date.now()`).

## The `product-advisor` agent

**File:** `agents/product-advisor.md`, `model: inherit` (skill selects Fable or
Opus at dispatch, exactly like `burndown-reviewer`).

**Inputs (in the dispatch prompt):**

- `stage` — `spec` | `plan` | `impl`
- `artifact_path` — the converged spec/plan, or for impl the diff scope
  `{ diff_base, diff_paths }`
- `open_backlog` — digest of open + wontfix entries (headings + status +
  one-line value) so the agent can resurface and avoid re-pitching
- `depth` — `light` (spec/plan) or `deep` (impl; instructed to read project
  source, not just the diff)
- `current_date` — stamped in by the skill

**Lens:** the boundary table and hard rule above. Purely product/functional;
implementation suggestions are explicitly forbidden and covered by the burndown
reviewers.

**Output shape** (product suggestions get room to make their case):

```
## Suggestion {n}
- kind: new-idea | resurface PB-NNNN
- value: <a full paragraph — the user/product value: who it's for, what
  problem it solves, why it matters now, and the evidence in the artifact
  or codebase that prompted it. Make the case, don't just name it.>
- suggestion: <a full paragraph — what to consider doing, the rough shape
  of it, sequencing thoughts, and any adjacent opportunities it unlocks.
  Concrete enough to act on or turn into a spec.>
- scope-hint: fold-in | own-spec | backlog
- confidence: high | med | low
```

- `kind: resurface PB-NNNN` pulls a relevant open backlog item back up.
- `scope-hint` tells the skill how to surface: `fold-in` = small enough to add to
  the current spec/plan now; `own-spec` = deserves its own brainstorm cycle;
  `backlog` = capture, not now.
- If nothing genuinely product-worthy surfaces, output exactly `No suggestions.`
  **Silence is a valid, encouraged outcome** — it prevents nagging with filler.

## The `product-advisor` skill orchestration

**File:** `skills/product-advisor/SKILL.md`. Invoked by a parent with `stage`,
`artifact_path` (or impl diff scope), and backlog path. Non-blocking: never edits
the artifact, never gates convergence.

**Sequence:**

1. **Announce:** "Running product-advisor on the {stage} artifact."
2. **Read the backlog** — parse `product-backlog.md` (headings + status lines)
   into `open_backlog`. Missing file → treat as empty.
3. **Dispatch the agent** — single Task call:
   - `stage=spec|plan` → `model=fable`, `depth=light`
   - `stage=impl` → `model=opus`, `depth=deep`
   - Pass `stage`, `artifact_path`, `open_backlog`, `depth`, `current_date`.
   - Crash → retry once; second crash → skip advisor for this stage with a
     one-line notice. Never abort the parent run.
4. **De-dup against backlog:**
   - `resurface PB-NNNN` → validate ID is real and still `open`; if `wontfix`/
     `done`, drop silently.
   - `new-idea` → compare against open entries; substantial match → re-observation
     (no duplicate); else genuinely new.
5. **Persist** — append genuinely-new ideas with fresh `PB-NNNN`, `status: open`,
   origin stamp, and full prose. The advisor writes the file but makes no commit
   of its own — the parent's normal commit flow captures it, keeping history
   attributable to the stage.
6. **Surface** (stage-dependent):

| Stage | Surfacing |
|---|---|
| spec | Returned to `brainstorming`, presented at its existing spec-review gate: "the advisor surfaced N product ideas; `fold-in` ones I can add to the spec now; `own-spec`/`backlog` are logged." User chooses per-idea; accepted fold-ins are applied to the spec by the parent and re-committed. |
| plan | Same pattern at `writing-plans`' plan-review gate. |
| impl | **End-of-run digest** — no gate. Markdown summary with full value + suggestion prose, printed after impl. All logged `open`. User acts next cycle. |

7. **Return** a trajectory line: `product-advisor: {stage}, {n} new, {m}
   resurfaced, {k} folded in` — echoed by the parent, auditable.

**Guarantees:**

- **The advisor can never block or break a run.** Every failure mode (crash,
  missing file, malformed output, bad PB reference) degrades to "skip advisor,
  note it, continue."
- **Fold-in edits go through the parent, not the advisor.** The advisor proposes;
  `brainstorming`/`writing-plans` own the spec/plan edit and its commit. The
  advisor stays read-only against artifacts, preserving the existing burndown →
  user-review contract.

## Parent-skill integration

Each parent gets a new **"Product Advisory Pass"** section directly after its
existing "Burndown Review Pass," plus a one-line checklist/flowchart entry.
Strictly additive — no logic changes to existing flow. ~4–6 lines per parent.

- **`brainstorming/SKILL.md`** — new step 8b, after step 8 (burndown), before
  step 9 (user reviews spec): invoke `product-advisor` with `stage=spec`,
  `artifact_path=<spec path>`, backlog path. Present `fold-in` suggestions at the
  step-9 gate so spec review and product fold-ins resolve in one pass.
- **`writing-plans/SKILL.md`** — after the "Burndown Review Pass" (≈ line 147),
  before the plan-review gate: invoke with `stage=plan`, `artifact_path=<plan
  path>`. Surface `fold-in` at the plan-review gate.
- **`subagent-driven-development/SKILL.md`** — after the "Burndown Review Pass"
  (≈ line 284), before `finishing-a-development-branch`: invoke with `stage=impl`,
  `artifact_path=<repo root>`, diff scope `{ diff_base, diff_paths }`,
  `depth=deep`, `model=opus`. Emit the end-of-run digest (no gate), then proceed
  to finishing. **Skip if `diff_paths` is empty** (reuse burndown's guard —
  nothing built, nothing to advise on).
- **`executing-plans/SKILL.md`** — has no burndown pass of its own (it delegates
  impl to SDD), so **no separate insertion**; the impl advisory happens inside the
  SDD run it delegates to. Add a one-line note pointing at SDD so it isn't
  mistaken for a gap.

## Edge cases & failure handling

- **Skip intent** — reuse the exact `burndown_skip` detection wording in all three
  parents, but as an **independent `advisor_skip` flag** (a user may want burndown
  but not product ideas, or vice-versa). Default: run. Intent like "skip the
  product advisor" / "no product ideas this run" sets `advisor_skip = true`.
  Ambiguous → run (conservative).
- **First run** — no backlog file → `open_backlog` empty; file is created on first
  write. Nothing to write → no empty scaffolding created.
- **Agent crash / malformed output / bad `PB-NNNN` reference** — degrade to "skip
  advisor for this stage, one-line notice, continue." Never aborts the parent.
- **Advisor silent** (`No suggestions.`) — parent notes "product-advisor: no
  suggestions" and moves on. No gate, no fold-in prompt.
- **Backlog write** — advisor is the only writer; reads-then-appends within a
  single invocation, so no concurrent-write concern in single-session use.
- **Concurrent with burndown** — advisor always runs after burndown fully
  terminates, on the converged artifact; they never interleave.
- **Overlap-with-reviewers drift** — guarded by the hard product-not-implementation
  rule, the "name a user + capability" test, the negative-example block, and the
  `No suggestions.` escape hatch. Drift into code-quality territory is a
  skill-content bug to fix via eval (per CLAUDE.md's bar), not a runtime concern.

## Testing

Following the fork's convention (`tests/burndown-reviews/`):

- **Fixtures** — a spec/plan/diff that *should* provoke a product idea and one
  that should draw `No suggestions.`, to verify both the signal and the silence.
- **Boundary fixtures** — artifacts salted with obvious impl-tweak bait (a long
  file, an O(n²) loop) to confirm the advisor does **not** emit implementation
  suggestions.
- **Backlog lifecycle** — resurface an `open` entry; confirm a `wontfix` entry is
  never re-pitched; confirm de-dup skips a substantial match.
- **Manual verification doc** — mirror `tests/burndown-reviews/MANUAL-VERIFICATION.md`.

## Non-goals

- **Not a second code reviewer.** Implementation quality, correctness, tests, and
  refactors are owned by `burndown-reviews`. Any impl-flavored output is a bug.
- **Not a blocker.** The advisor never gates convergence or aborts a run.
- **Not auto-implementing ideas.** It proposes; the human partner decides. Even
  accepted fold-ins are applied by the parent skill through the normal edit/commit
  path, not by the advisor.
- **No new dependencies.** Zero-dependency, consistent with Superpowers core
  (though this is a fork-local feature).

## Open questions

None blocking. Model-tier and depth choices are locked (Fable light / Opus deep).
Skill-content tuning of the agent's lens will need adversarial eval during
implementation, per the fork's `writing-skills` discipline.
