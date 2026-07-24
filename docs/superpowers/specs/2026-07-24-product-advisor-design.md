# Product Advisor — Design

> **Superseded-in-part** by `docs/superpowers/specs/2026-07-24-self-actuating-backlog-design.md` (decision lifecycle / standalone sweep / transition ownership) — the rest of this document is a point-in-time historical record.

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
  suggestions. Never edits code, the artifact, or the backlog — purely
  generative.
- **`product-advisor` skill** (`skills/product-advisor/SKILL.md`) — the
  orchestrator. Dispatches the agent, reads/writes the backlog, de-dupes, and
  decides how output surfaces (fold-in offer vs. end-of-run digest). Non-blocking
  by contract.
- **`docs/superpowers/product-backlog.md`** — the persistent, bidirectional
  backlog. One entry per idea, status-tracked, never deleted.
- **`commands/product-advisor.md`** — a `/product-advisor` slash command, the
  user-facing manual entry point that invokes the skill with `stage=standalone`
  for an on-demand deep pass over the whole `docs/` tree + codebase.

### Data flow

```
                    ┌─────────────────────────────────────────┐
                    │  docs/superpowers/product-backlog.md      │
                    │  (persistent, read + write)               │
                    └───────▲───────────────────────▲───────────┘
                            │ read all entries       │ append new
                            │ (agent digest:         │
                            │  open+wontfix)         │
     ┌──────────────────────┴──────┐                 │
spec │ brainstorming ──► product-advisor skill ──► agent (Fable, light)
     │                      └─ surfaces at EXISTING spec-review gate:
     │                         "fold any of these N ideas in?"
     ├──────────────────────────────
plan │ writing-plans ──► product-advisor skill ──► agent (Fable, light)
     │                      └─ surfaces at EXISTING Execution Handoff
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
| plan | light | Fable | existing Execution Handoff (fold-in offered) | redirect still cheap; no code yet |
| impl | deep | Opus | end-of-run digest (backlog; no gate) | redirect is expensive → ideas become backlog |

Light spec/plan passes are cheap and grounded in what's being touched; the single
deep read at impl is where "look over all the code and have a big idea" pays off,
and it's paid once per run on the model best suited to high-judgment synthesis.

### Manual / standalone mode

Beyond the three checkpoint stages, the advisor can be **invoked directly by the
user** at any time — via the `product-advisor` skill or a `/product-advisor`
slash command — as a `standalone` stage. This runs the deep pass (Opus) over the
**whole `docs/` tree and codebase** (not a diff), independent of any
spec/plan/impl run, and returns a print-only digest with every idea logged
`open`. It is the on-demand version of the impl deep read: "look over everything
we have and tell me the best product ideas." Because no parent skill owns the
invocation, at `standalone` **the skill commits the backlog append itself**.
`origin_ref` defaults to `manual` (stamped `standalone · <date> · manual`). Like
impl, there is no fold-in path and no gate. The `advisor_skip` flag does not
apply to a standalone run — the user is explicitly asking for it.

## The backlog file

**Path:** `docs/superpowers/product-backlog.md` (alongside `specs/` and `plans/`).

Markdown, one section per idea, machine-appendable and line-oriented for clean diffs:

```markdown
# Product Backlog

Product-side ideas surfaced by the product-advisor across runs.
Status: open | done | wontfix. Do not delete entries — set status instead.

## PB-0006 — Merge the settings and profile screens
- status: wontfix
- summary: One place for users to manage account settings and profile
- origin: plan · 2026-07-20 · plan "user-settings"
- value: <full prose>
- suggestion: <full prose>
- resolution: Declined 2026-07-22 — kept separate for permission-boundary reasons.

## PB-0007 — Offline-first sync for the mobile client
- status: open
- summary: Let mobile users keep working offline and sync when reconnected
- origin: impl · 2026-07-24 · plan "realtime-collab"
- value: <full prose — who it's for, what problem it solves, why now, the
  evidence in the artifact/codebase that prompted it>
- suggestion: <full prose — rough shape, sequencing, adjacent opportunities>
```

**Rules:**

- **Stable IDs** — `PB-NNNN`, monotonic, never reused. Enables cross-session
  resurfacing ("PB-0007 is still open and relevant here").
- **Summary line** — every entry carries a one-line `summary:` the skill can
  cheaply extract without reading full bodies. It feeds the `open_backlog`
  digest and title-normalized de-dup. The summary originates with the agent —
  its REQUIRED `summary` output field — and the skill copies it verbatim into
  both the entry heading title and the `summary:` line, so the canonical de-dup
  string is authored once, by the agent, never re-synthesized by the skill.
- **Never delete** — status transitions only. The lifecycle, stated once here
  and referenced everywhere else, has **three** outcomes: every idea is written
  as `open`; an idea the user accepts as a fold-in transitions `open → done`
  with a `resolution:` line recording that it was folded into the spec/plan;
  an idea the user **explicitly dismisses** transitions `open → wontfix` with a
  `resolution:` line recording the user's reason; an idea the user neither
  folds in nor explicitly rejects simply **stays `open`** — no transition — and
  remains in the resurfacing pool. `open → wontfix` requires an explicit
  dismissal with a reason, never silence. At the gate, `own-spec`- and
  `backlog`-scoped ideas are logged `open` and mentioned to the user — not
  folded in, not auto-dismissed. These post-gate transitions are performed by
  the **parent skill** (which owns the user-review gate) — never by the advisor
  agent. The `resolution:` line on `wontfix` entries is for human/skill
  traceability; re-pitch prevention comes from (a) `wontfix` entries appearing
  in the agent's `open_backlog` digest with their status + summary, and (b)
  skill-side de-dup dropping matches against `wontfix`/`done`.
- **Full prose stored** — the backlog holds the complete `value` and `suggestion`
  prose. On resurface the skill re-injects this stored prose into the surfaced
  output, so a resurfaced idea arrives with its argument intact — the agent
  never re-derives it.
- **Origin line** — stage · date · `{kind} "{origin_ref}"`, for traceability.
  `origin_ref` is the bare artifact name; the skill composes the kind word and
  quotes. Kind is deterministic per stage: `spec` at spec stage, `plan` at plan
  stage, and **`plan` at impl** (SDD always executes a plan, so an impl-origin
  idea traces to that plan). At `standalone`, `origin_ref` is the literal
  `manual` and no kind word/quotes are added (bare `standalone · date · manual`).
- **De-dup on write** — performed by the **skill** (host orchestration), never
  the agent. New ideas are checked against `open`, `wontfix`, **and** `done`
  entries via exact `PB-NNNN` collisions and title-normalized `summary`
  matches — not fuzzy full-prose comparison. "Title-normalized" is defined
  here: the match key is the entry's `summary:` line (not the heading title);
  normalization = lowercase, trim, collapse internal whitespace, strip trailing
  punctuation; equality after normalization is a match. The agent-side
  `open_backlog` digest (which includes summaries) is the **primary**
  duplicate-avoidance mechanism — the agent should emit `resurface PB-NNNN`
  when it recognizes an idea — with this skill-side normalized matching as a
  backstop. A match with an `open` entry is a
  **re-observation**: treated exactly like `resurface PB-NNNN` (surfaced,
  counted in `{m} resurfaced`) — the skill surfaces the **stored** prose from
  the entry and discards the freshly derived `value`/`suggestion`; the entry
  body is never modified, though an observation date may optionally be
  appended to the existing entry — no duplicate entry is created. A match with a `wontfix` or
  `done` entry is **dropped** (optionally surfaced as "previously dismissed:
  PB-NNNN"), never appended as new. Full bodies are read only for entries
  actually being resurfaced or written, so read cost stays bounded as the file
  grows.
- **Dates** — stamped from the real current date passed in by the skill. The
  skill obtains it deterministically — by running `date` via Bash, or from the
  parent passing its known current date — never from model recall.

## The `product-advisor` agent

**File:** `agents/product-advisor.md`, `model: inherit` (skill selects Fable or
Opus at dispatch, exactly like `burndown-reviewer`).

**Inputs (in the dispatch prompt):**

- `stage` — `spec` | `plan` | `impl` | `standalone`
- `artifact_path` — the converged spec/plan; at impl and standalone, **always the
  repo root** (matching the burndown precedent in SDD)
- `diff_scope` — impl only, a distinct input: `{ diff_base, diff_paths }`.
  Standalone has no diff — it reviews the whole tree, not a change set.
- `open_backlog` — digest of open + wontfix entries: per entry, `PB-NNNN` +
  status + the `summary` line — so the agent can resurface and avoid
  re-pitching
- `depth` — `light` (spec/plan) or `deep` (impl and standalone; instructed to
  read project source, not just the diff — and at standalone, to also read the
  `docs/` tree broadly)
- `current_date` — stamped in by the skill

**Lens:** the boundary table and hard rule above. Purely product/functional;
implementation suggestions are explicitly forbidden and covered by the burndown
reviewers.

**Output shape** (product suggestions get room to make their case):

```
## Suggestion {n}
- kind: new-idea | resurface PB-NNNN
- summary: <REQUIRED — one line, a short title-line naming the idea. The skill
  copies this VERBATIM into both the backlog entry's heading title and its
  `summary:` line; it is the de-dup match key. The canonical string originates
  here, once, from the agent — the skill never synthesizes or rewrites it.>
- value: <a full paragraph — the user/product value: who it's for, what
  problem it solves, why it matters now, and the evidence in the artifact
  or codebase that prompted it. Make the case, don't just name it.>
- suggestion: <a full paragraph — what to consider doing, the rough shape
  of it, sequencing thoughts, and any adjacent opportunities it unlocks.
  Concrete enough to act on or turn into a spec.>
- scope-hint: fold-in | own-spec | backlog
- confidence: high | med | low
```

- `kind: resurface PB-NNNN` pulls a relevant open backlog item back up. For a
  resurface the agent replaces only the `value`/`suggestion` paragraphs with a
  one-line relevance note — the skill re-injects the stored full prose from the
  backlog; the agent never re-derives it. The agent **does** emit a fresh
  `scope-hint` and `confidence`, judged for the current context (the backlog
  stores neither), so a resurfaced idea is fold-in-eligible at the spec/plan
  gates and sorts by confidence like any other suggestion.
- `scope-hint` tells the skill how to surface: `fold-in` = small enough to add to
  the current spec/plan now; `own-spec` = deserves its own brainstorm cycle;
  `backlog` = capture, not now. At impl there is no fold-in path — the agent
  must not emit `fold-in` at impl, and the skill logs every impl idea as `open`
  regardless of hint value.
- If nothing genuinely product-worthy surfaces, output exactly `No suggestions.`
  **Silence is a valid, encouraged outcome** — it prevents nagging with filler.

## The `product-advisor` skill orchestration

**File:** `skills/product-advisor/SKILL.md`. Invoked by a parent with `stage`,
`artifact_path` (the converged spec/plan; at impl always the repo root), the
distinct `diff_scope: { diff_base, diff_paths }` at impl, the backlog path, and
`origin_ref` — the spec/plan name or a run identifier, which the skill writes
into each new entry's `origin:` line. It may also be invoked **directly by the
user** with `stage=standalone` (via the `/product-advisor` slash command or a
plain skill request), in which case `artifact_path` is the repo root, there is no
`diff_scope`, and `origin_ref` defaults to `manual`.
Non-blocking: never edits the artifact, never gates convergence.

**Sequence:**

1. **Announce:** "Running product-advisor on the {stage} artifact."
2. **Read the backlog** — parse **all** entries of `product-backlog.md`
   (headings + status lines, every status: `open`, `wontfix`, `done`) into an
   internal index of `PB-NNNN` + status + `summary`, used for de-dup in step 4.
   `open_backlog` — the **agent-facing subset** passed to the agent — is the
   `open` + `wontfix` entries from that index (per entry: `PB-NNNN` + status +
   summary). Missing file → treat as empty.
3. **Dispatch the agent** — single Task call:
   - `stage=spec|plan` → `model=fable`, `depth=light`
   - `stage=impl` or `stage=standalone` → `model=opus`, `depth=deep`
   - This stage → model/depth mapping is the **single source of truth**;
     parents never pass `model` or `depth`.
   - Pass `stage`, `artifact_path`, `open_backlog`, `depth`, `current_date`
     (and at impl `diff_scope`). `origin_ref` stays with the skill for the
     step-5 `origin:` stamp — it is not part of the agent prompt.
     `current_date` is obtained by the skill running `date` via Bash, or
     passed in by the parent — never recalled.
   - Agent crash OR malformed output → retry once; a second consecutive
     failure → skip advisor for this stage with a one-line notice. Never abort
     the parent run.
4. **De-dup against backlog** (performed by the skill, not the agent, via exact
   `PB-NNNN` collisions and title-normalized `summary` matches — no fuzzy
   full-prose comparison):
   - `resurface PB-NNNN` → validate ID is real and still `open`; a bad or
     stale reference (unknown ID, or `wontfix`/`done`) drops **only that one
     suggestion** — the rest proceed. This is authoritative: "skip advisor for
     this stage" is reserved for crash/malformed-output cases only.
   - `new-idea` → compare against `open`, `wontfix`, and `done` entries. Match
     with an `open` entry → re-observation: treat as `resurface PB-NNNN`
     (surfaced, counted in `{m} resurfaced`). The skill surfaces the entry's
     **stored** prose and discards the fresh `value`/`suggestion` derivation;
     the entry body is never modified (optionally append an observation date
     to the entry — no duplicate created). Match with a `wontfix`/`done`
     entry → dropped (optionally surfaced as "previously dismissed: PB-NNNN"),
     never appended. Else genuinely new.
5. **Persist** — append **all** genuinely-new ideas — including `fold-in`-scoped
   ones — with fresh `PB-NNNN`, `status: open`, the agent's `summary` copied
   through unmodified as both the entry heading title and the `summary:` line,
   origin stamp (stage · `current_date` · `origin_ref`), and full prose. The skill writes the file
   (the agent never touches it) but makes no commit of its own — the **parent**
   commits the backlog append, keeping history attributable to the stage, and
   every stage has a named committer: at spec, `brainstorming` stages and
   commits when the backlog is dirty after its gate resolves — whether the
   dirtiness is a new append *or* a status transition on a resurfaced idea
   (together with any accepted fold-in edits, or on its own); at plan,
   `writing-plans` does the same; at impl, SDD commits the backlog append
   **before** invoking `finishing-a-development-branch`, so the tree is clean
   entering finishing; at `standalone` there is no parent, so **the skill
   commits the backlog append itself** after writing it (a failed self-commit
   is non-fatal — the file is still written for the user to commit manually). The impl digest is print-only — no digest file is ever
   written, so the backlog append is the only advisor artifact to commit at
   impl. Fold-in-scoped entries are transitioned by the parent after its gate
   resolves (step 6).
6. **Surface** (stage-dependent):

| Stage | Surfacing |
|---|---|
| spec | Returned to `brainstorming`, presented at its existing spec-review gate: "the advisor surfaced N product ideas; `fold-in` ones I can add to the spec now; all are logged `open` in the backlog." User chooses per-idea; accepted fold-ins are applied to the spec by the parent and re-committed. After the gate resolves, the **parent** updates the backlog per the lifecycle: accepted fold-ins `open → done` (resolution line noting they were folded into the spec); explicitly dismissed ideas `open → wontfix` (with the user's reason); everything else stays `open` — no transition. `own-spec`- and `backlog`-scoped ideas are mentioned at the gate and left `open` (not folded in, not auto-dismissed). |
| plan | Same pattern at `writing-plans`' Execution Handoff (it has no separate plan-review gate; the Handoff's user exchange is the advisory gate), including the parent's post-exchange backlog transitions. |
| impl | **End-of-run digest** — no gate. Markdown summary with full value + suggestion prose, printed after impl (print-only — never written to a file). All logged `open` regardless of scope-hint (no fold-in path at impl). User acts next cycle. |
| standalone | **On-demand digest** — same shape as impl (print-only, no gate, all logged `open`), but user-triggered over the whole `docs/` tree + codebase rather than a diff. The skill commits the backlog append **itself**, since no parent owns the invocation. |

In both surfacings the skill orders suggestions by `confidence` (high → med →
low) and displays the confidence as a tag on each idea — this is the field's
consumer, in the gate presentation and the impl digest alike. Resurfaced ideas
carry the fresh `scope-hint`/`confidence` the agent emitted this run, so they
classify (fold-in vs. mention) and sort exactly like new ideas.

7. **Return** a trajectory line: `product-advisor: {stage}, {n} new, {m}
   resurfaced` — echoed by the parent, auditable. The skill returns before the
   parent's gate, so it cannot know the fold-in count; the **parent** reports
   `{k} folded in` separately after its gate resolves.

**Guarantees:**

- **The advisor can never block or break a run.** Crash and malformed output
  get one retry, then degrade to "skip advisor, note it, continue"; a missing
  backlog file is treated as empty; a bad or stale PB reference drops only
  that one suggestion
  (step 4).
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
  `artifact_path=<spec path>`, backlog path, `origin_ref=<spec name>`. Present
  `fold-in` suggestions at the step-9 gate so spec review and product fold-ins
  resolve in one pass. After the step-9 gate resolves, stage and commit the
  backlog append (together with any accepted fold-in edits, or on its own if
  no fold-in was accepted).
- **`writing-plans/SKILL.md`** — after the "Burndown Review Pass" (≈ line 147),
  before the Execution Handoff: invoke with `stage=plan`, `artifact_path=<plan
  path>`, backlog path, `origin_ref=<plan name>`. writing-plans has no separate
  plan-review gate; surface `fold-in` as part of the Execution Handoff message
  (before the execution-choice question) — that exchange is the advisory gate.
  After the user responds, stage and commit the backlog append — even when no
  fold-in edit occurred — before dispatching the execution skill.
- **`subagent-driven-development/SKILL.md`** — after the "Burndown Review Pass"
  (≈ line 284), before `finishing-a-development-branch`: invoke with `stage=impl`,
  `artifact_path=<repo root>` (always the repo root at impl, matching the
  burndown precedent), the distinct `diff_scope={ diff_base, diff_paths }`,
  backlog path, `origin_ref=<the run's plan name>` (kind at impl is always
  `plan`). Depth and model come
  from the skill's stage mapping (step 3), never from the parent. Emit the
  end-of-run digest (print-only — no gate, no file written), then **commit the
  backlog append before invoking `finishing-a-development-branch`** so the tree
  is clean entering finishing. **Skip if `diff_paths` is empty** (reuse burndown's
  guard — nothing built, nothing to advise on).
- **`executing-plans/SKILL.md`** — a **sibling** executor to SDD, not a delegator:
  it runs the plan's tasks itself and is the fallback path used when subagents are
  unavailable (SDD is recommended when they are). It has no burndown pass either,
  and product-advisor — which dispatches a subagent — is likewise **not wired
  here** (consistent with how burndown treats executing-plans). So **no separate
  insertion**; add a one-line note that the advisor runs in the SDD path, and that
  a user on this path can run the `/product-advisor` standalone command afterward
  for the product-lens pass — so the absence isn't mistaken for an unhandled gap.
- **`commands/product-advisor.md`** (new) — the manual entry point. Invokes the
  `product-advisor` skill with `stage=standalone`, `artifact_path=<repo root>`,
  the backlog path, and `origin_ref=manual`. No gate; the skill commits its own
  backlog append (spec § "Manual / standalone mode"). This is not a parent-skill
  edit but a new user-facing command, listed here for completeness.

## Edge cases & failure handling

- **Skip intent** — use the same detection pattern/mechanism as `burndown_skip`
  in all three parents, but as an **independent `advisor_skip` flag** (a user
  may want burndown but not product ideas, or vice-versa). Default: run. The
  pattern matches advisor-specific trigger phrases — "skip the product
  advisor", "no product ideas this run" — which set `advisor_skip = true`.
  Ambiguous → run (conservative).
- **First run** — no backlog file → `open_backlog` empty; file is created on first
  write. Nothing to write → no empty scaffolding created.
- **Agent crash / malformed output** — retry once; a second consecutive failure
  degrades to "skip advisor for this stage, one-line notice, continue." Never
  aborts the parent. A bad or stale `PB-NNNN`
  reference is **not** a skip case: it drops only that one suggestion (step 4);
  the rest proceed.
- **Advisor silent** (`No suggestions.`) — parent notes "product-advisor: no
  suggestions" and moves on. No gate, no fold-in prompt.
- **Backlog write** — the agent returns suggestions only and never writes the
  backlog. All writes are host-side: the skill (host orchestration) is the sole
  appender (reads-then-appends within a single invocation), and the parent
  applies the post-gate status transitions — so no concurrent-write concern in
  single-session use.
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
  never re-pitched; confirm de-dup drops a title-normalized `summary` match.
- **Impl fold-in prohibition** — run an impl-stage fixture and assert (1) the
  agent emits no `scope-hint: fold-in` at impl and no fold-in surfacing occurs,
  and (2) every emitted idea is logged to the backlog as `open`.
- **Standalone mode** — invoke `stage=standalone` over a small sample repo and
  assert: a print-only digest (no gate), every idea logged `open`, the skill
  commits the backlog append itself, and `origin_ref` defaults to `manual`.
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
