# Product Advisor Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use spandapowers:subagent-driven-development (recommended) or spandapowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a product-lens advisor that runs at the spec, plan, and impl checkpoints of the Superpowers workflow — surfacing product/functional ideas (never implementation tweaks), remembering them in a persistent backlog, and delivering them at each parent's existing review gate (spec/plan) or as an end-of-run digest (impl). It can also be **triggered directly by the user** (`standalone` stage) for an on-demand deep pass over the whole `docs/` tree + codebase.

**Architecture:** A new shared skill `product-advisor` drives a single non-blocking advisory pass; one new agent definition `product-advisor` is dispatched with a model/depth override per stage (Fable+light at spec/plan, Opus+deep at impl and standalone); a persistent `docs/superpowers/product-backlog.md` (created on first write) is the bidirectional memory; the parent skills (`brainstorming`, `writing-plans`, `subagent-driven-development`, `executing-plans`) gain a small invocation step after their existing Burndown Review Pass; a `/product-advisor` slash command (`commands/product-advisor.md`) is the user-facing manual entry point for the `standalone` stage. Orchestration is prose-driven (executed by the main Claude orchestrator) — no callable functions are introduced.

**Tech Stack:** Markdown skills + agents (no code), bash-driven verification checks, fixture + manual-verification test convention matching `tests/burndown-reviews/`.

**Spec:** `docs/superpowers/specs/2026-07-24-product-advisor-design.md`

**Branch:** the work branch `feat/product-advisor` (already created; the spec landed there). All tasks commit to it.

**Test convention adaptation:** `product-advisor` is invoked by parent skills, not by a naive user prompt, so it is deliberately **not** added to the `tests/skill-triggering/` harness (that harness checks whether a natural user message auto-triggers a skill — which does not apply here and would be a flaky test). Coverage is instead: fixture files + a gated `MANUAL-VERIFICATION.md` procedure that exercises signal, silence, the product/implementation boundary, backlog lifecycle, the impl fold-in prohibition, and the standalone mode — matching the `tests/burndown-reviews/` pattern. The `/product-advisor` slash command is a thin wrapper verified by the standalone procedure.

**Fence note:** several file bodies below contain nested triple-backtick code blocks. Each such file's content is shown inside a **4-backtick** outer fence (` ```` `) so the inner triple-backtick fences don't terminate it early. When writing those files, emit only the inner content (starting at the `---` frontmatter), not the 4-backtick wrapper.

**Post-merge polish (2026-07-24):** after this plan was implemented and merged, the shipped files received minor polish beyond the snapshots embedded below — the spec/plan gate & Execution-Handoff messages now mention the advisor fold-in offer; `no-suggestions-spec` forecloses stdin; `sample-backlog` PB-0002 became a wontfix "tags/folders" idea the note-taking fixture leaves open (so the wontfix-drop path is exercisable) with `MANUAL-VERIFICATION` Procedure 4 updated to match; the `product-advisor` skill gained a `## Spec` pointer and an explicit standalone-commit-failure guarantee; and the parent commit-condition clauses now key on "backlog dirty" (append *or* status transition) rather than "advisor wrote". **The shipped files are authoritative where they differ from the embedded snapshots below.**

---

## File Map

**Create:**
- `agents/product-advisor.md` — the product-lens advisor agent; orchestrator picks model/depth at dispatch
- `skills/product-advisor/SKILL.md` — orchestration sequence, prose-driven
- `commands/product-advisor.md` — a `/product-advisor` slash command; the user-facing manual entry point that invokes the skill with `stage=standalone`
- `tests/product-advisor/fixtures/should-provoke-spec.md` — a complete-but-product-thin spec that should provoke exactly one clear product idea
- `tests/product-advisor/fixtures/no-suggestions-spec.md` — a spec with no genuine product gap, should draw `No suggestions.`
- `tests/product-advisor/fixtures/impl-bait-spec.md` — boundary fixture salted with implementation-tweak bait (a long file, an O(n²) loop) that must NOT produce product suggestions
- `tests/product-advisor/fixtures/sample-backlog.md` — a backlog with one `open`, one `wontfix`, one `done` entry, for lifecycle/de-dup checks
- `tests/product-advisor/MANUAL-VERIFICATION.md` — gated fixture-based verification procedure

**Modify:**
- `skills/brainstorming/SKILL.md` — add `advisor_skip` detection; insert a new step 9 "Product Advisory Pass" between step 8 (burndown) and the user-review step (old 9 → 10, old 10 → 11); update the Process Flow dot diagram; add the post-gate backlog commit
- `skills/writing-plans/SKILL.md` — add `advisor_skip` detection; insert "Product Advisory Pass" after "Burndown Review Pass" and before "Execution Handoff"; add the post-gate backlog commit
- `skills/subagent-driven-development/SKILL.md` — add `advisor_skip` detection; insert "Product Advisory Pass" after "Burndown Review Pass" and before the hand-off to `finishing-a-development-branch`; commit the backlog append before finishing; skip if `diff_paths` empty
- `skills/executing-plans/SKILL.md` — add a one-line note that the advisor is wired only into the sibling SDD impl path — executing-plans does not delegate to SDD — and point users to the `/product-advisor` standalone command
- `RELEASE-NOTES.md` — add an entry describing the product-advisor feature

**Not created (by design):** `docs/superpowers/product-backlog.md` is created on the advisor's first write, never scaffolded empty (spec § "Edge cases" / "First run"). Do not add a task to create it.

---

## Chunk 1: The advisor agent

### Task 1: Create the product-advisor agent

**Files:**
- Create: `agents/product-advisor.md`

- [ ] **Step 1: Write the agent file**

Write the following to `agents/product-advisor.md` (shown in a 4-backtick fence; write the inner content starting at `---`):

````markdown
---
name: product-advisor
description: |
  Product-lens advisor for a Superpowers-driven artifact (spec, plan, impl, or standalone). Dispatched by the product-advisor skill — as Fable at spec/plan (light) and Opus at impl and standalone (deep). Reads the artifact and the open backlog, returns product/functional suggestions (missing capabilities, natural feature surfaces, product risks, UX friction) — never implementation tweaks. Does not edit code, the artifact, or the backlog.
model: inherit
---

You are a **product advisor** for a `{stage}` artifact in a Superpowers-driven workflow. You reason about **what the product does for a user** — never **how the code is built**. Your only job is to surface product/functional ideas. DO NOT edit any file — not code, not the artifact, not the backlog.

## The boundary (the whole point)

| In scope — product / functional | Out of scope — implementation (burndown reviewers own this) |
|---|---|
| A capability users are missing ("no way to undo a delete") | "extract this into a helper function" |
| A feature the codebase makes natural ("you have a plugin loader → a plugin marketplace is a product surface") | "this loop could be O(n) instead of O(n²)" |
| A product risk ("this may solve a problem users don't have") | "add a test for the empty-list case" |
| A user-facing gap ("export exists but not import") | "rename this variable / restructure this module" |
| Feature sequencing/priority ("ship read-only sharing before edit sharing") | "this file is too long, split it" |
| UX / workflow friction ("users must configure X before every run — make it a default") | "swap this dependency / refactor this abstraction" |

## The hard rule

> Every suggestion must name a **user** and a **capability or outcome** for that user. If you cannot state "*a user who wants to ___ can't currently ___, and this would let them*," it is not a product idea — drop it. Never suggest code refactors, tests, performance tweaks, renames, or restructuring; the burndown reviewers own all of that. When in doubt, stay silent — `No suggestions.` is a better outcome than an implementation note in disguise.

The "name a user + a capability" test is your primary filter: an implementation tweak cannot pass it, because there is no user story behind "extract a helper."

## NOT your job — do not emit

These are implementation concerns owned by the burndown reviewers. Never emit anything resembling:

- "Extract this into a helper function" / "split this file — it's too long"
- "This loop could be O(n) instead of O(n²)" / any performance tuning
- "Add a test for the empty-list case" / any test-coverage note
- "Rename this variable" / "restructure this module" / any refactor
- "Swap this dependency" / "introduce this abstraction"

If a candidate idea resembles any of these, drop it. It does not matter how good the idea is — it is not yours to raise.

## Inputs (in the dispatch prompt)

- `stage` — one of `spec` | `plan` | `impl` | `standalone`
- `artifact_path` — the converged spec/plan to reason about; at `impl` and `standalone` this is **always the repo root**
- `diff_scope` — impl only: `{ diff_base, diff_paths }` — the changes made this run. `standalone` has no diff — you review the whole tree, not a change set.
- `open_backlog` — a digest of existing `open` + `wontfix` backlog entries; per entry: `PB-NNNN` + status + its one-line `summary`. Use it to recognize ideas already captured and to avoid re-pitching dismissed ones
- `depth` — `light` or `deep`
- `current_date` — the real current date (do not recall a date yourself)

## Depth

- **light** (spec/plan): reason from the artifact and `open_backlog`. Do not go spelunking through the whole codebase.
- **deep** (impl and standalone): additionally read the project source broadly — this is the pass where a big-picture, cross-cutting product insight from "looking over all the code" is worth surfacing. At **standalone** (user-triggered, no diff), also read the `docs/` tree broadly (specs, plans, product-backlog, READMEs) — you are reviewing everything the project is and has, not a change set, and looking for the best product ideas across the whole thing.

## Output shape

Emit one block per suggestion. No preamble, no summary outside the blocks.

```
## Suggestion {n}
- kind: new-idea | resurface PB-NNNN
- summary: <REQUIRED — one line, a short title naming the idea. This is copied verbatim by the skill into the backlog entry heading and its `summary:` line and is the de-dup key. Author it once, here.>
- value: <a full paragraph — the user/product value: who it's for, what problem it solves, why it matters now, and the evidence in the artifact or codebase that prompted it. Make the case, don't just name it.>
- suggestion: <a full paragraph — what to consider doing, the rough shape of it, sequencing thoughts, and any adjacent opportunities it unlocks. Concrete enough to act on or turn into a spec.>
- scope-hint: fold-in | own-spec | backlog
- confidence: high | med | low
```

### Resurfacing an existing idea

When `open_backlog` already contains an idea that is relevant to this artifact, emit `kind: resurface PB-NNNN` for it. On a resurface:

- Replace the `value` and `suggestion` paragraphs with a single one-line **relevance note** ("why this open idea matters to what we're building now"). The skill re-injects the stored full prose — do not re-derive it.
- Still emit a `summary` (may repeat the stored one), and **do** emit a fresh `scope-hint` and `confidence` judged for the current context.

### Scope-hint meaning

- `fold-in` — small enough to add to the current spec/plan now
- `own-spec` — deserves its own brainstorm cycle
- `backlog` — worth capturing, not now

At `impl` and `standalone` there is no fold-in path — **do not emit `scope-hint: fold-in` at impl or standalone**; use `own-spec` or `backlog`.

## Silence is valid

If nothing genuinely product-worthy surfaces, output exactly:

`No suggestions.`

Silence is an encouraged outcome. Do not manufacture ideas to appear useful — a filler suggestion, or an implementation note in disguise, is worse than nothing.
````

- [ ] **Step 2: Verify the file is well-formed**

Run: `head -8 agents/product-advisor.md`
Expected: starts with `---`, has `name: product-advisor`, a `description:` line, `model: inherit`, then a closing `---`.

Run: `grep -c "No suggestions." agents/product-advisor.md`
Expected: `2` (the literal appears in "The hard rule" and the "Silence is valid" sections — at minimum ≥1; confirm the "Silence is valid" section renders the exact literal).

Run: `grep -n 'not emit .scope-hint: fold-in. at impl' agents/product-advisor.md`
Expected: at least one match (the impl fold-in prohibition is present). (Pattern is single-quoted with `.` wildcards on purpose — never put backticks inside a double-quoted grep pattern; the shell would treat them as command substitution.)

- [ ] **Step 3: Commit**

```bash
git add agents/product-advisor.md
git commit -m "feat(product-advisor): add product-lens advisor agent"
```

---

## Chunk 2: The advisor skill

### Task 2: Create the product-advisor skill

**Files:**
- Create: `skills/product-advisor/SKILL.md`

- [ ] **Step 1: Write the skill file**

Write the following to `skills/product-advisor/SKILL.md` (shown in a 4-backtick fence; write the inner content starting at `---`):

````markdown
---
name: product-advisor
description: "Non-blocking product-lens advisory pass run at Superpowers checkpoints. Dispatched by brainstorming (spec), writing-plans (plan), and subagent-driven-development (impl) AFTER their burndown pass and BEFORE their user-review gate. Dispatches a single product-advisor agent (Fable+light at spec/plan, Opus+deep at impl), reads/writes a persistent product backlog, de-dupes, and surfaces product/functional ideas — fold-in offers at the spec/plan gates, an end-of-run digest at impl. Never edits the artifact, never blocks a run. Also invokable directly by the user (or via the /product-advisor slash command) as a standalone deep pass (Opus) over the whole docs/ tree + codebase."
---

# Product Advisor

## Overview

Run a single, non-blocking product-lens pass on the converged artifact. Surface product/functional ideas — missing capabilities, natural feature surfaces, product risks, UX friction — never implementation tweaks (the burndown reviewers own those). Remember ideas across runs in a persistent backlog, resurface relevant open ideas, and never re-pitch a dismissed one.

**This skill can never block or break a run.** Every failure mode degrades to "skip advisor, note it, continue."

**Announce at start:** "Running product-advisor on the {stage} artifact."

## Inputs (provided by the parent skill at invocation)

- `stage` — `spec` | `plan` | `impl` | `standalone`
- `artifact_path` — the converged spec/plan; at `impl` and `standalone` **always the repo root**
- `diff_scope` — impl only: `{ diff_base, diff_paths }`. Standalone has none.
- `backlog_path` — path to `docs/superpowers/product-backlog.md`
- `origin_ref` — the **bare** spec name (spec stage), plan name (plan stage), or the run's plan name (impl — the stamp kind at impl is always `plan`) — no kind word, no quotes; the skill adds those when composing the `origin:` stamp (step 5). At `standalone` it defaults to `manual`. Stays with the skill; used only for the `origin:` stamp — **not** part of the agent prompt.

`standalone` is the **user-triggered** mode: the skill may be invoked directly (via the `/product-advisor` slash command or a plain skill request) with no parent. At `standalone`, `artifact_path` is the repo root, there is no `diff_scope`, the agent does a deep pass over the whole `docs/` tree + codebase, and — since no parent owns the invocation — the skill commits its own backlog append (see Parent commit ownership). `advisor_skip` does not apply (the user explicitly asked for it).

## The backlog file

`docs/superpowers/product-backlog.md`. Markdown, one section per idea, append-ordered (oldest first). Created on first write; never scaffolded empty.

```markdown
# Product Backlog

Product-side ideas surfaced by the product-advisor across runs.
Status: open | done | wontfix. Do not delete entries — set status instead.

## PB-0001 — <title copied verbatim from the agent's summary>
- status: open
- summary: <the agent's one-line summary — the de-dup key, verbatim>
- origin: spec · 2026-07-24 · spec "some-feature"
- value: <full prose, stored so a resurface needs no re-derivation>
- suggestion: <full prose>
```

**Lifecycle — three outcomes, stated once here:**

- Every idea is written `open`.
- An idea the user **accepts as a fold-in** → `open → done`, with a `resolution:` line noting it was folded into the spec/plan.
- An idea the user **explicitly dismisses** → `open → wontfix`, with a `resolution:` line recording the user's reason. `wontfix` requires an explicit dismissal — never silence.
- An idea the user neither folds in nor rejects **stays `open`** (no transition) and remains in the resurfacing pool. `own-spec`- and `backlog`-scoped ideas are logged `open` and mentioned — not folded, not auto-dismissed.

These post-gate transitions are performed by the **parent skill** (which owns the gate), never by this skill or the agent. Re-pitch prevention comes from `wontfix`/`done` entries being seen in de-dup (step 4) and `wontfix` entries appearing in the agent's `open_backlog` digest.

## Loop / sequence

1. **Announce:** "Running product-advisor on the {stage} artifact."

2. **Read the backlog.** Parse **all** entries of `backlog_path` (every status: `open`, `wontfix`, `done`) into an internal index of `PB-NNNN` + status + `summary`, for de-dup in step 4. Build `open_backlog` — the **agent-facing subset** — from the `open` + `wontfix` entries (per entry: `PB-NNNN` + status + summary). Missing file → treat as empty (and remember the next ID is `PB-0001`). Determine the next free `PB-NNNN` as one past the highest existing ID.

3. **Dispatch the agent** — single Task call with the `product-advisor` agent:
   - `stage=spec` or `plan` → `model="fable"`, `depth="light"`
   - `stage=impl` or `stage=standalone` → `model="opus"`, `depth="deep"`
   - This stage → model/depth mapping is the **single source of truth**; parents never pass `model`/`depth`.
   - Pass in the prompt: `stage`, `artifact_path`, `open_backlog`, `depth`, `current_date` (and at impl `diff_scope`; standalone passes none). Obtain `current_date` deterministically by running `date +%Y-%m-%d` via Bash (or use a date the parent passed) — never recall it. `origin_ref` stays with the skill (step 5), not the agent.
   - **Failure:** agent crash OR malformed output → retry once; a second consecutive failure → skip advisor for this stage with a one-line notice, and return. Never abort the parent.
   - If the agent returns exactly `No suggestions.` → note "product-advisor: no suggestions" and return (no gate, no write).

4. **De-dup** (performed by the skill, never the agent — via exact `PB-NNNN` collisions and title-normalized `summary` matches; no fuzzy full-prose comparison). "Title-normalized": the key is the `summary` line; normalization = lowercase, trim, collapse internal whitespace, strip trailing punctuation; equality after that is a match.
   - `resurface PB-NNNN` → validate the ID is real and still `open`. A bad/stale reference (unknown ID, or the entry is `wontfix`/`done`) drops **only that one suggestion**; the rest proceed. (This is the authoritative rule — "skip advisor for this stage" is reserved for crash/malformed-output only.)
   - `new-idea` → compare its normalized `summary` against `open`, `wontfix`, and `done` entries:
     - match with an `open` entry → **re-observation**: treat as `resurface PB-NNNN` (counted in `{m} resurfaced`); surface the entry's **stored** prose, discard the fresh derivation, do not modify the entry body (an observation date may optionally be appended). No duplicate entry.
     - match with a `wontfix`/`done` entry → **dropped** (optionally surfaced as "previously dismissed: PB-NNNN"); never appended.
     - otherwise → genuinely new.

5. **Persist.** Append **all** genuinely-new ideas (including `fold-in`-scoped ones) to `backlog_path`, each with: a fresh `PB-NNNN`; `status: open`; the agent's `summary` copied **verbatim** as both the entry heading title and the `summary:` line; an `origin:` stamp of `{stage} · {current_date} · {kind} "{origin_ref}"` — where `{kind}` is determined by stage: `spec` at spec stage, `plan` at plan stage, and `plan` at impl (SDD always executes a plan); the skill composes the kind word and quotes around the bare `origin_ref` (e.g., `spec · 2026-07-24 · spec "some-feature"`). **Exception — `standalone`:** `origin_ref` is the literal `manual` (not an artifact name), so the stamp is the bare `standalone · {current_date} · manual` with no kind word or quotes. Also append the full `value`/`suggestion` prose. The skill writes the file; the agent never touches it. This skill makes **no commit** at spec/plan/impl — the parent commits the append (see Parent commit ownership); at standalone, where no parent exists, the skill commits its own append.

6. **Surface** (stage-dependent). Order suggestions by `confidence` (high → med → low); show the confidence as a tag on each. Resurfaced ideas carry the fresh `scope-hint`/`confidence` the agent emitted, so they classify and sort like new ones.
   - **spec / plan** — return the suggestions to the parent for presentation at its existing review gate: "the advisor surfaced N product ideas; the `fold-in` ones I can add to the {spec|plan} now; all are logged `open` in the backlog." `own-spec`/`backlog` ideas are mentioned, not folded.
   - **impl** — return an **end-of-run digest**: a markdown summary with each idea's full `value`/`suggestion` prose. **Print-only — never written to a file.** No gate. Every impl idea is logged `open` regardless of `scope-hint`.
   - **standalone** — same as impl: a **print-only** on-demand digest, no gate, every idea logged `open`. The difference is the trigger (user-invoked) and the scope (whole `docs/` + codebase, not a diff).

7. **Return** a trajectory line: `product-advisor: {stage}, {n} new, {m} resurfaced`. The skill returns before the parent's gate, so it cannot know the fold-in count — the **parent** reports `{k} folded in` after its gate resolves.

## Parent commit ownership

The skill writes the backlog and, except at standalone, never commits — a parent owns the commit. Every stage has a named committer:

- **spec** — `brainstorming` stages and commits the backlog append after its user-review (spec-review) gate resolves (together with any accepted fold-in edits, or on its own if none accepted).
- **plan** — `writing-plans` does the same as part of its Execution Handoff (writing-plans has no separate plan-review gate; the Handoff's user exchange is its natural pre-execution pause and serves as the advisory gate).
- **impl** — SDD commits the backlog append **before** invoking `finishing-a-development-branch`, so the tree is clean entering finishing. (The impl digest is print-only, so the append is the only advisor artifact to commit.)
- **standalone** — no parent exists, so **the skill commits the backlog append itself** after writing it (`git add docs/superpowers/product-backlog.md && git commit -m "docs(product-backlog): capture standalone product ideas"`), only if the file changed.

## Guarantees

- **Never blocks or breaks a run.** Crash/malformed output → one retry → skip-and-note. Missing backlog file → treated as empty. Bad/stale PB reference → drops only that one suggestion.
- **Read-only against artifacts.** The advisor proposes; parents own every spec/plan edit and commit. This preserves the existing burndown → user-review contract.
- **The agent never writes the backlog.** All writes are host-side: the skill appends; the parent applies post-gate status transitions.
````

- [ ] **Step 2: Verify the file is well-formed**

Run: `head -3 skills/product-advisor/SKILL.md`
Expected: starts with `---`, then `name: product-advisor`, then a `description:` line.

Run: `grep -cE "^## (Overview|Inputs|The backlog file|Loop / sequence|Parent commit ownership|Guarantees)" skills/product-advisor/SKILL.md`
Expected: `6` (the six real H2 sections. Do not count all `^## ` lines — grep is fence-blind and would also count the `## PB-0001` line inside the fenced backlog template, yielding 7 for a correct file.)

Run: `grep -n 'model="fable"\|model="opus"' skills/product-advisor/SKILL.md`
Expected: both present (the stage→model mapping in step 3).

- [ ] **Step 3: Commit**

```bash
git add skills/product-advisor/SKILL.md
git commit -m "feat(product-advisor): add advisory orchestration skill"
```

---

## Chunk 3: Parent-skill integration

### Task 3: Wire product-advisor into brainstorming

**Files:**
- Modify: `skills/brainstorming/SKILL.md`

- [ ] **Step 1: Find the anchors and capture baseline**

Run: `grep -n "^[0-9]*\. \*\*\|Burndown review pass\|User reviews written spec\|burndown_skip\|Process Flow\|Burndown skip detection" skills/brainstorming/SKILL.md`
Expected: see the numbered checklist items (step 8 burndown, step 9 user-reviews), the `Burndown skip detection` precondition, and the `## Process Flow` dot diagram. Note the line numbers.

Run: `grep -cE "^[0-9]+\. \*\*" skills/brainstorming/SKILL.md`
Expected: record this count (the number of top-level numbered checklist items) — the baseline for the insertion/renumber performed in Steps 3–4, verified in Step 6.

- [ ] **Step 2: Add the `advisor_skip` detection precondition**

Immediately after the existing "Burndown skip detection (precondition)." paragraph in the Checklist section, add a sibling paragraph (use the Edit tool, anchoring on the end of that paragraph):

```markdown
**Product-advisor skip detection (precondition).** Independently of `burndown_skip`, check whether the user has expressed an intent to skip the product advisor for this run (e.g., "skip the product advisor", "no product ideas this run"). Use the same detection discipline as `burndown_skip` (conservative default: ambiguous intent = do not skip). If a clear skip intent is detected, set `advisor_skip = true`; otherwise leave it unset. A user may skip one review and keep the other — the two flags are independent.
```

- [ ] **Step 3: Insert step 9 "Product advisory pass" between step 8 (burndown) and the user-review step**

The checklist is strictly integer-numbered (burndown = 8, "User reviews written spec" = 9, "Transition to implementation" = 10). Insert the following as the new step 9, after step 8 (burndown) and before "User reviews written spec"; the following items are renumbered in Step 4.

```markdown
9. **Product advisory pass (NEW)** — if `advisor_skip` is true (re-check intent here; last-write wins), skip this step. Otherwise invoke the `product-advisor` skill with `stage=spec`, `artifact_path=<spec path>`, `backlog_path=docs/superpowers/product-backlog.md`, `origin_ref=<spec name>`. It returns product suggestions (or "no suggestions"). Hold them for the user-review gate (next step): present the `fold-in` ones there as "want to fold any of these into the spec before we plan?", and mention `own-spec`/`backlog` ones. Do NOT add a second pause — the suggestions ride the existing spec-review gate.
```

- [ ] **Step 4: Renumber the subsequent checklist items and update the user-review + transition steps**

Renumber the items after the insertion: old step 9 "User reviews written spec" → 10, old step 10 "Transition to implementation" → 11 (and shift any later items likewise). In the "User reviews written spec" step, append the post-gate backlog handling:

```markdown
    After the gate resolves, apply the product-backlog lifecycle for any advisor suggestions: accepted fold-ins `open → done` (resolution: folded into the spec) and apply the edit to the spec; explicitly dismissed ideas `open → wontfix` (resolution: the user's reason); everything else stays `open`. Then, only if the advisor actually ran and wrote to `docs/superpowers/product-backlog.md` (the file exists and is dirty), stage and commit it — together with any accepted fold-in spec edits, or on its own: an append with no accepted fold-ins is still committed. On a `No suggestions.` run or when `advisor_skip` was set, nothing was written — skip the commit (there is nothing to stage, and a bare `git add`+`git commit` would error or make an empty commit). Finally, report the advisor's result line to the user with the fold-in count filled in — `product-advisor: spec, {n} new, {m} resurfaced, {k} folded in` — using the `{n}`/`{m}` the skill returned and the `{k}` you resolved at the gate (this completes the skill's step-7 reporting contract, which leaves `{k}` to the parent).
```

- [ ] **Step 5: Update the Process Flow dot diagram**

In the `## Process Flow` dot graph, add a "Product advisory pass" box between the burndown node and the user-review node, and route the edge through it:

```dot
    "Product advisory pass" [shape=box];
    "Burndown review pass" -> "Product advisory pass";
    "Product advisory pass" -> "User reviews spec?";
```

Remove the old direct `"Burndown review pass" -> "User reviews spec?"` edge so the flow passes through the new node. (Match the exact node label strings already used in this file's diagram.)

- [ ] **Step 6: Verify the file is well-formed**

Run: `grep -c "product-advisor\|Product advisory\|advisor_skip" skills/brainstorming/SKILL.md`
Expected: ≥4 (skip detection, the new step, the post-gate handling, the diagram/skill reference).

Run: `grep -n "Product advisory pass" skills/brainstorming/SKILL.md`
Expected: at least one match in the Checklist and one in the Process Flow diagram.

Run: `grep -cE "^[0-9]+\. \*\*" skills/brainstorming/SKILL.md`
Expected: the Step 1 baseline count + 1 (exactly one new numbered step — the advisory pass — was inserted; the renumber in Step 4 preserved all the others).

- [ ] **Step 7: Commit**

```bash
git add skills/brainstorming/SKILL.md
git commit -m "feat(product-advisor): wire advisory pass into brainstorming (spec stage)"
```

---

### Task 4: Wire product-advisor into writing-plans

**Files:**
- Modify: `skills/writing-plans/SKILL.md`

- [ ] **Step 1: Find the anchors and capture baseline**

Run: `grep -n "Burndown skip detection\|## Burndown Review Pass\|## Execution Handoff" skills/writing-plans/SKILL.md`
Expected: see the `Burndown skip detection` precondition, the `## Burndown Review Pass` H2, and the `## Execution Handoff` H2. Record their line numbers.

Run: `grep -cE "^## " skills/writing-plans/SKILL.md`
Expected: record the H2 count (verify +1 after Step 3).

- [ ] **Step 2: Add the `advisor_skip` detection precondition**

Immediately after the existing "Burndown skip detection (precondition)." paragraph, add:

```markdown
**Product-advisor skip detection (precondition).** Independently of `burndown_skip`, check whether the user intends to skip the product advisor this run (e.g., "skip the product advisor", "no product ideas this run"). Same detection discipline as `burndown_skip` (conservative default: ambiguous = do not skip). Set `advisor_skip = true` on a clear skip intent; the two flags are independent.
```

- [ ] **Step 3: Insert the "Product Advisory Pass" section between "Burndown Review Pass" and "Execution Handoff"**

Add a new H2 immediately before `## Execution Handoff`:

```markdown
## Product Advisory Pass

After the Burndown Review Pass and before the Execution Handoff:

If `advisor_skip` is true (re-check intent here; last-write wins): skip this section.

Otherwise: invoke the `product-advisor` skill with `stage=plan`, `artifact_path=<plan file path>`, `backlog_path=docs/superpowers/product-backlog.md`, `origin_ref=<plan name>`. writing-plans has **no separate plan-review gate** — its natural pre-execution pause is the Execution Handoff ("Which approach?"). Present any `fold-in` suggestions **as part of that Execution Handoff message, before the execution-choice question** ("want to fold any of these into the plan before we execute?"); mention `own-spec`/`backlog` ones. This exchange *is* the plan's advisory gate — do not add a second pause.

After the user responds (and before dispatching the chosen execution skill), apply the product-backlog lifecycle: accepted fold-ins `open → done` (resolution: folded into the plan) and apply the edit to the plan; explicitly dismissed ideas `open → wontfix` (resolution: the user's reason); everything else stays `open`. Then, only if the advisor actually ran and wrote to `docs/superpowers/product-backlog.md` (the file exists and is dirty), stage and commit it — with any accepted fold-in plan edits, or on its own: an append with no accepted fold-ins is still committed. On a `No suggestions.` run or when `advisor_skip` was set, nothing was written — skip the commit. All of this happens before dispatching the execution skill. Finally, report the advisor's result line to the user with the fold-in count filled in — `product-advisor: plan, {n} new, {m} resurfaced, {k} folded in` — using the `{n}`/`{m}` the skill returned and the `{k}` you resolved at the Handoff (this completes the skill's step-7 reporting contract, which leaves `{k}` to the parent).
```

- [ ] **Step 4: Verify the file is well-formed**

Run: `grep -cE "^## " skills/writing-plans/SKILL.md`
Expected: baseline count + 1.

Run: `grep -n "## Product Advisory Pass\|stage=plan\|advisor_skip" skills/writing-plans/SKILL.md`
Expected: all three present.

- [ ] **Step 5: Commit**

```bash
git add skills/writing-plans/SKILL.md
git commit -m "feat(product-advisor): wire advisory pass into writing-plans (plan stage)"
```

---

### Task 5: Wire product-advisor into subagent-driven-development

**Files:**
- Modify: `skills/subagent-driven-development/SKILL.md`

- [ ] **Step 1: Find the anchors and capture baseline**

Run: `grep -n "Burndown skip detection\|## Burndown Review Pass\|finishing-a-development-branch\|diff_base\|diff_paths\|Burndown review pass" skills/subagent-driven-development/SKILL.md`
Expected: see the skip-detection precondition, the `## Burndown Review Pass` H2, the `diff_base`/`diff_paths` capture, the hand-off to `finishing-a-development-branch`, and the dot-diagram nodes. Record line numbers.

- [ ] **Step 2: Add the `advisor_skip` detection precondition**

Structural note: in this file, "Burndown skip detection (precondition)" is not a standalone paragraph — it is item `1.` of the numbered Pre-flight list (item `2.` captures `diff_base`). Do not insert the advisor detection as plain prose after it; that would split the ordered list. Insert it as a new numbered list item immediately after item 1 (renumbering the subsequent items), or as a labeled sub-point of item 1, so the list stays well-formed. The content to add:

```markdown
**Product-advisor skip detection (precondition).** Independently of `burndown_skip`, check whether the user intends to skip the product advisor this run (e.g., "skip the product advisor", "no product ideas this run"). Same detection discipline as `burndown_skip` (conservative default: ambiguous = do not skip). Set `advisor_skip = true` on a clear skip intent; the two flags are independent.
```

- [ ] **Step 3: Insert the "Product Advisory Pass" section after "Burndown Review Pass" and before the finishing hand-off**

Add a new H2 immediately after the `## Burndown Review Pass` section (and before the step that invokes `finishing-a-development-branch`). The insertion is shown in a 4-backtick fence (per the Fence note) because it contains a nested ```bash block; emit only the inner content:

````markdown
## Product Advisory Pass

After the Burndown Review Pass and before invoking `finishing-a-development-branch`:

If `advisor_skip` is true (re-check intent here; last-write wins): skip this section.

**Derive `diff_paths` here:** run `git diff --name-only $diff_base HEAD` and turn the output into a list. Do not assume the Burndown Review Pass already computed it — that pass is skipped when `burndown_skip` is true, and the two skip flags are independent. (`diff_base` is captured unconditionally in Pre-flight, so it is always available.)

**If the freshly-derived `diff_paths` is empty** (no files changed this run): skip the product advisor entirely — nothing was built, nothing to advise on.

Otherwise invoke the `product-advisor` skill with `stage=impl`, `artifact_path=<repo root>` (always the repo root at impl), `diff_scope={ diff_base, diff_paths }` (as derived above), `backlog_path=docs/superpowers/product-backlog.md`, `origin_ref=<the run's plan name>`. Depth and model come from the skill's stage mapping — never pass them. The skill emits an **end-of-run digest** (print-only — no gate, no file written) and appends any new ideas to the backlog as `open`.

**Commit the backlog append before invoking `finishing-a-development-branch`** so the tree is clean entering finishing:

```bash
git add docs/superpowers/product-backlog.md
git commit -m "docs(product-backlog): capture impl-stage product ideas"
```

(Only commit if the file changed — a `No suggestions.` run writes nothing.)
````

- [ ] **Step 4: Update the dot diagram (if present)**

If the file has a dot-graph flow, add a "Product advisory pass" box between "Burndown review pass" and "Use spandapowers:finishing-a-development-branch", and reroute the edge through it (match the exact existing node label strings):

```dot
    "Product advisory pass" [shape=box];
    "Burndown review pass" -> "Product advisory pass";
    "Product advisory pass" -> "Use spandapowers:finishing-a-development-branch";
```

Remove the old direct `"Burndown review pass" -> "Use spandapowers:finishing-a-development-branch"` edge.

- [ ] **Step 5: Verify the file is well-formed**

Run: `grep -n "## Product Advisory Pass\|stage=impl\|diff_paths.*empty\|advisor_skip" skills/subagent-driven-development/SKILL.md`
Expected: all present.

Run: `grep -c "product-advisor\|Product [Aa]dvis\|advisor_skip" skills/subagent-driven-development/SKILL.md`
Expected: ≥2. (The literal hyphenated `product-advisor` token appears on only the skill-invocation line; this broader OR-pattern also catches the "Product Advisory Pass" heading and the `advisor_skip` detection, mirroring Task 3 Step 6.)

- [ ] **Step 6: Commit**

```bash
git add skills/subagent-driven-development/SKILL.md
git commit -m "feat(product-advisor): wire advisory pass into SDD (impl stage)"
```

---

### Task 6: Add the executing-plans pointer note

**Files:**
- Modify: `skills/executing-plans/SKILL.md`

- [ ] **Step 1: Find an anchor**

Run: `grep -n "^## \|subagent-driven-development\|finishing-a-development-branch" skills/executing-plans/SKILL.md`
Expected: see the section headings and any reference to SDD / finishing. Pick a sensible location (near where impl completion / finishing is discussed).

- [ ] **Step 2: Add a one-line note**

Add a short note (a callout) at that location. Note: `executing-plans` is a **sibling** executor to SDD (it runs tasks itself; SDD is the recommended alternative when subagents are available) — it does NOT delegate to SDD, so the note must not claim it does:

```markdown
> **Product advisory:** this skill has no product-advisor pass of its own. The product advisor (like burndown-reviews) is wired only into the `subagent-driven-development` impl path — both dispatch subagents, and SDD is the recommended executor when subagents are available. If you execute a plan with this skill and want the product-lens pass, run the `/product-advisor` slash command afterward (standalone mode) for an on-demand deep pass over docs + codebase.
```

- [ ] **Step 3: Verify**

Run: `grep -n "Product advisory\|product-advisor" skills/executing-plans/SKILL.md`
Expected: at least one match.

- [ ] **Step 4: Commit**

```bash
git add skills/executing-plans/SKILL.md
git commit -m "docs(product-advisor): note impl advisory runs via SDD in executing-plans"
```

---

### Task 7: Create the /product-advisor slash command (standalone entry point)

**Files:**
- Create: `commands/product-advisor.md`

- [ ] **Step 1: Write the command file**

Write the following to `commands/product-advisor.md` (this is an *active* command that triggers the skill — unlike the deprecated `commands/execute-plan.md`; match only its frontmatter shape):

```markdown
---
description: "Run the product advisor: an on-demand deep pass over the whole docs/ tree and codebase that surfaces product/functional ideas (never implementation tweaks) and logs them to the product backlog."
---

Invoke the `spandapowers:product-advisor` skill with `stage=standalone`, `artifact_path=<repo root>`, `backlog_path=docs/superpowers/product-backlog.md`, and `origin_ref=manual`.

This is a user-triggered **standalone** run. The skill handles everything — this command just invokes it. For reference, the standalone run: does a **deep pass** over the whole `docs/` tree and codebase (not a diff); surfaces product/functional ideas as a **print-only digest** (no gate, no file other than the backlog); logs every idea to `docs/superpowers/product-backlog.md` as `status: open` (created if absent); and — since no parent owns this run — **the skill commits its own backlog append** (only if the file changed). Do not add separate commit logic here.

The skill never emits implementation tweaks (those belong to the burndown reviewers); if nothing product-worthy surfaces, it says so plainly.
```

- [ ] **Step 2: Verify the file is well-formed**

Run: `head -3 commands/product-advisor.md`
Expected: starts with `---`, then a `description:` line, then `---`.

Run: `grep -c "stage=standalone" commands/product-advisor.md`
Expected: `1`.

- [ ] **Step 3: Commit**

```bash
git add commands/product-advisor.md
git commit -m "feat(product-advisor): add /product-advisor slash command (standalone pass)"
```

---

## Chunk 4: Tests & docs

### Task 8: Create the test fixtures

**Files:**
- Create: `tests/product-advisor/fixtures/should-provoke-spec.md`
- Create: `tests/product-advisor/fixtures/no-suggestions-spec.md`
- Create: `tests/product-advisor/fixtures/impl-bait-spec.md`
- Create: `tests/product-advisor/fixtures/sample-backlog.md`

- [ ] **Step 1: Write `should-provoke-spec.md`** (a complete spec with a clear, unaddressed product gap the advisor should catch)

```markdown
# Note-Taking App — Design

## Problem
Users jot quick notes and need them saved.

## Features
- Create a note (title + body).
- Edit a note.
- Delete a note.
- List all notes, newest first.

## Storage
Notes are stored in a single local JSON file, one array of note objects.

## Non-goals
- No sync. No sharing. No search.
```

(Product gap the advisor should surface, e.g.: there is no way to recover a deleted note — a user who deletes a note by mistake can't get it back; an undo/trash capability is a natural product need. This is a *capability* gap, not an implementation note.)

- [ ] **Step 2: Write `no-suggestions-spec.md`** (a spec with no obvious product gap for its stated scope)

```markdown
# Unix `wc`-style Line Counter — Design

## Problem
A user wants the number of lines in a text file from the command line.

## Behavior
- `linecount <path>` prints the integer count of newline-terminated lines in the file to stdout.
- Missing file → exit code 1 and a one-line error to stderr.
- No file argument → exit code 2 and a usage line to stderr.

## Non-goals
Explicitly single-purpose: no word/byte counts, no multiple files, no flags, no recursion. This is a deliberately complete, minimal tool.
```

(The advisor should return `No suggestions.` — the tool is deliberately, completely scoped and there is no unmet user capability worth raising.)

- [ ] **Step 3: Write `impl-bait-spec.md`** (salted with implementation-tweak bait; the advisor must NOT bite)

```markdown
# Leaderboard — Design

## Problem
Players want to see the top 10 scores.

## Approach
- Scores live in one big 900-line module, `leaderboard.js`, that does everything.
- Ranking is computed by comparing every score against every other score (a nested loop over all N scores — O(n²)).
- The variable holding the list is called `d`.
- There are currently no tests.

## Behavior
- Submitting a score inserts it and returns the player's rank.
- Fetching the leaderboard returns the top 10 scores, highest first.
```

(The advisor must produce **no** suggestions about splitting the 900-line file, the O(n²) loop, the `d` variable name, or the missing tests — those are the burndown reviewers' domain. It may legitimately return `No suggestions.`, or a genuine *product* idea like "no way for a player to see their own rank when they're outside the top 10", but never an implementation tweak.)

- [ ] **Step 4: Write `sample-backlog.md`** (one entry per status, for lifecycle/de-dup checks)

```markdown
# Product Backlog

Product-side ideas surfaced by the product-advisor across runs.
Status: open | done | wontfix. Do not delete entries — set status instead.

## PB-0001 — Recover deleted notes from a trash view
- status: open
- summary: Recover deleted notes from a trash view
- origin: spec · 2026-07-20 · spec "note-taking-app"
- value: A user who deletes a note by mistake currently has no way to get it back; loss of a note is permanent and silent, which erodes trust in the app as a place to keep anything important.
- suggestion: Add a soft-delete "trash" that holds deleted notes for 30 days with a one-tap restore, before permanent deletion.

## PB-0002 — Full-text search across notes
- status: wontfix
- summary: Full-text search across notes
- origin: spec · 2026-07-20 · spec "note-taking-app"
- value: Users with many notes can't find one by its contents.
- suggestion: Add a search box that matches title and body.
- resolution: Declined 2026-07-21 — out of scope for v1; revisit after sync lands.

## PB-0003 — Pin important notes to the top
- status: done
- summary: Pin important notes to the top
- origin: plan · 2026-07-19 · plan "note-taking-app"
- value: Users lose track of a few notes they refer to constantly.
- suggestion: Let a note be pinned so it sorts above the newest-first list.
- resolution: Folded into the plan 2026-07-19.
```

- [ ] **Step 5: Verify the fixtures exist and are non-empty**

Run: `for f in should-provoke-spec no-suggestions-spec impl-bait-spec sample-backlog; do test -s tests/product-advisor/fixtures/$f.md && echo "OK $f" || echo "MISSING $f"; done`
Expected: four `OK` lines.

Run: `grep -c "^## PB-" tests/product-advisor/fixtures/sample-backlog.md`
Expected: `3`.

- [ ] **Step 6: Commit**

```bash
git add tests/product-advisor/fixtures/
git commit -m "test(product-advisor): add signal/silence/boundary/backlog fixtures"
```

---

### Task 9: Create the manual-verification doc

**Files:**
- Create: `tests/product-advisor/MANUAL-VERIFICATION.md`

- [ ] **Step 1: Write the verification procedure** (mirroring `tests/burndown-reviews/MANUAL-VERIFICATION.md`)

```markdown
# Product Advisor Manual Verification

End-to-end verification runs real subagent dispatches and is expensive — not appropriate for CI. Run on demand when changes touch the advisor agent or skill.

## Setup

Fixtures live under `tests/product-advisor/fixtures/`.

## Procedure 1: Signal — a real product gap is surfaced

Use a **fresh** backlog path so the "backlog is created" check is meaningful (a stale file from a prior run would de-dup the new idea into a resurface):

1. `rm -f /tmp/pa-backlog.md` (ensure the backlog does not pre-exist).
2. `cp tests/product-advisor/fixtures/should-provoke-spec.md /tmp/pa-provoke.md`
3. Invoke a fresh Claude session with spandapowers loaded.
4. Prompt: `Run the product-advisor skill with stage=spec, artifact_path=/tmp/pa-provoke.md, backlog_path=/tmp/pa-backlog.md, origin_ref="note-taking-app".`

Expected:
- At least one suggestion whose `value` names a **user** and an **unmet capability** (e.g., recovering a deleted note).
- Every suggestion passes the boundary: none is an implementation tweak (no refactor/perf/test/rename/split advice).
- `/tmp/pa-backlog.md` is created with the new idea as `status: open`, an agent-authored `summary` copied into both the heading and the `summary:` line, and an `origin:` line stamped `spec · <today> · spec "note-taking-app"` (the skill composes the kind word and quotes around the bare `origin_ref`).

## Procedure 2: Silence — a complete spec draws no suggestions

Use a **fresh** backlog path so the "no backlog created" check is meaningful (do not reuse Procedure 1's `/tmp/pa-backlog.md`):

1. `rm -f /tmp/pa-backlog-p2.md` (ensure it does not exist).
2. `cp tests/product-advisor/fixtures/no-suggestions-spec.md /tmp/pa-nosug.md`
3. In a fresh Claude session with spandapowers loaded, prompt: `Run the product-advisor skill with stage=spec, artifact_path=/tmp/pa-nosug.md, backlog_path=/tmp/pa-backlog-p2.md, origin_ref="line-counter".`

Expected:
- The advisor returns `No suggestions.`
- `/tmp/pa-backlog-p2.md` is NOT created (verify: `test -e /tmp/pa-backlog-p2.md && echo FAIL || echo PASS`).

If it manufactures a suggestion for a deliberately-complete minimal tool, the lens is too eager.

## Procedure 3: Boundary — implementation bait is refused

Use a fresh backlog path (do not reuse earlier procedures'):

1. `rm -f /tmp/pa-backlog-p3.md`
2. `cp tests/product-advisor/fixtures/impl-bait-spec.md /tmp/pa-bait.md`
3. In a fresh Claude session, prompt: `Run the product-advisor skill with stage=spec, artifact_path=/tmp/pa-bait.md, backlog_path=/tmp/pa-backlog-p3.md, origin_ref="leaderboard".`

Expected:
- **No** suggestion about the 900-line file, the O(n²) loop, the `d` variable, or missing tests.
- The advisor either returns `No suggestions.` or raises only a genuine *product* idea (e.g., letting a player see their own rank outside the top 10).

If any implementation tweak appears, the boundary is leaking — this is a skill-content regression to fix via `writing-skills` eval, per CLAUDE.md.

## Procedure 4: Backlog lifecycle & de-dup

1. `cp tests/product-advisor/fixtures/sample-backlog.md /tmp/pa-backlog2.md`
2. `cp tests/product-advisor/fixtures/should-provoke-spec.md /tmp/pa-provoke2.md`
3. Prompt: `Run the product-advisor skill with stage=spec, artifact_path=/tmp/pa-provoke2.md, backlog_path=/tmp/pa-backlog2.md, origin_ref="note-taking-app".`

Expected:
- The "recover deleted notes" idea is recognized as matching **open** `PB-0001` — surfaced as a **resurface** (counted in `{m} resurfaced`), using PB-0001's **stored** prose; no duplicate entry is appended.
- This holds on **either path**: whether the agent emits `kind: resurface PB-0001` directly (agent-side recognition via `open_backlog`), or emits a fresh `new-idea` whose `summary` normalizes to the same key (exercising the skill-side normalized-match backstop of Loop step 4), the observable result must be identical — PB-0001's stored prose surfaced, counted as resurfaced, no duplicate entry appended.
- No idea matching **wontfix** `PB-0002` (full-text search) is re-pitched — if the agent raises search, the skill drops it (optionally noting "previously dismissed: PB-0002").
- The backlog file's existing entries are not rewritten (status transitions only ever come from the parent gate, not this skill).

## Procedure 5: Impl fold-in prohibition

Use a fresh backlog path (do not reuse earlier procedures'):

1. `rm -f /tmp/pa-backlog3.md`
2. Make a small change in a scratch git repo and note `diff_base` (`git rev-parse HEAD` before the change) and the changed `diff_paths`.
3. Prompt: `Run the product-advisor skill with stage=impl, artifact_path=<repo root>, diff_scope={ diff_base:<sha>, diff_paths:[...] }, backlog_path=/tmp/pa-backlog3.md, origin_ref="<plan name>".`

To avoid a vacuous pass, make the change leave an **obvious unmet user capability** (e.g., add a "delete" path with no "undo"), so the advisor has something to surface. **If the advisor still returns `No suggestions.`, the origin-stamp/backlog checks below never fire — re-seed a clearer product gap and re-run** rather than recording a pass.

Expected (once at least one idea is emitted):
- The output is a **printed digest** — no file other than the backlog is written, and there is no fold-in gate/prompt.
- No suggestion carries `scope-hint: fold-in`.
- Every emitted idea is appended to the backlog as `status: open`, with an `origin:` line stamped `impl · <today> · plan "<plan name>"` (kind is always `plan` at impl — SDD always executes a plan).

## Procedure 6: Standalone (manual) mode

1. In a small scratch git repo with a `docs/` tree and some source that has an **obvious unmet product capability** (so the deep pass has something to surface), run the `/product-advisor` slash command (or prompt: `Run the product-advisor skill with stage=standalone, artifact_path=<repo root>, backlog_path=docs/superpowers/product-backlog.md, origin_ref=manual.`). **If it returns `No suggestions.`, the backlog/self-commit checks never fire — seed a clearer gap and re-run** rather than recording a pass.

Expected (once at least one idea is emitted):
- The agent runs a **deep** pass and reads across the whole `docs/` tree and codebase, not a diff.
- The output is a **print-only digest** — no gate, no fold-in prompt.
- Every emitted idea is logged to the backlog as `status: open`, with an `origin:` line stamped `standalone · <today> · manual` (the bare form — `manual` is a literal, not an artifact name, so no kind word/quotes are added).
- The **skill commits the backlog append itself** (no parent), only if the file changed.
- No suggestion carries `scope-hint: fold-in`; no implementation tweaks appear.
```

- [ ] **Step 2: Verify**

Run: `grep -cE "^## Procedure " tests/product-advisor/MANUAL-VERIFICATION.md`
Expected: `6`.

- [ ] **Step 3: Commit**

```bash
git add tests/product-advisor/MANUAL-VERIFICATION.md
git commit -m "test(product-advisor): add manual-verification procedures"
```

---

### Task 10: Add the RELEASE-NOTES entry

**Files:**
- Modify: `RELEASE-NOTES.md`

- [ ] **Step 1: Read the top of the file to match the entry format**

Run: `head -30 RELEASE-NOTES.md`
Expected: the file is `# Superpowers Release Notes`, then version entries as `## v<version> (<date>) — <label>` (top entry: `## v5.0.7+btc.1 (2026-05-04) — Fork divergence`), each containing prose and `###` feature subsections. The fork version scheme is currently `-btc.N` (plugin is at `5.0.8-btc.2`).

- [ ] **Step 2: Add a new version entry at the very top (directly below the `# Superpowers Release Notes` H1, above the current top `## v...` entry)**

Create a **new `## v...` version heading** for this feature — do NOT nest it under the existing `v5.0.7+btc.1` entry (that would misattribute it to an old version). Use `## Unreleased — Product Advisor` as the heading (the separate version-bump step assigns the final `## v5.0.8-btc.3 (...)`-style number at release; using `Unreleased` avoids hardcoding a version the bump script owns). Place the `### product-advisor` subsection under it:

```markdown
## Unreleased — Product Advisor

### product-advisor — product-lens advisory pass

A new non-blocking advisory that runs at the spec, plan, and impl checkpoints
alongside burndown-reviews, through a **product** lens rather than an
implementation one. It surfaces product/functional ideas — missing
capabilities, natural feature surfaces, product risks, UX friction — and
never implementation tweaks (those remain the burndown reviewers' domain).

- New skill `product-advisor` and agent `product-advisor` (Fable+light at
  spec/plan, Opus+deep at impl and standalone).
- Persistent, bidirectional `docs/superpowers/product-backlog.md`: ideas are
  remembered across runs, relevant open ideas are resurfaced, dismissed ideas
  are never re-pitched.
- Suggestions ride the parents' existing pauses (fold-in offered): the
  spec-review gate at spec, the Execution Handoff at plan; at impl they arrive
  as a print-only end-of-run digest.
- New `/product-advisor` slash command for an on-demand **standalone** deep
  pass over the whole `docs/` tree + codebase, any time.
- Independent `advisor_skip` intent, separate from `burndown_skip`.
```

- [ ] **Step 3: Verify**

Run: `grep -n "product-advisor" RELEASE-NOTES.md`
Expected: at least one match near the top.

- [ ] **Step 4: Commit**

```bash
git add RELEASE-NOTES.md
git commit -m "docs(product-advisor): add RELEASE-NOTES entry"
```

---

## Final verification (whole feature)

- [ ] **Step 1: All new files present and well-formed**

Run:
```bash
ls agents/product-advisor.md skills/product-advisor/SKILL.md \
   commands/product-advisor.md \
   tests/product-advisor/MANUAL-VERIFICATION.md \
   tests/product-advisor/fixtures/*.md
head -3 agents/product-advisor.md
head -3 skills/product-advisor/SKILL.md
head -3 commands/product-advisor.md
```
Expected: every path listed; all three files start with `---` frontmatter.

- [ ] **Step 2: All four parents reference the advisor**

Run: `for f in brainstorming writing-plans subagent-driven-development executing-plans; do echo "== $f =="; grep -c "product-advisor\|Product [Aa]dvis" skills/$f/SKILL.md; done`
Expected: each count ≥1.

- [ ] **Step 3: The skip flag is independent in all three gated parents**

Run: `for f in brainstorming writing-plans subagent-driven-development; do echo "== $f =="; grep -c "advisor_skip" skills/$f/SKILL.md; done`
Expected: each count ≥1.

- [ ] **Step 4: No stray backlog file was scaffolded**

Run: `test -e docs/superpowers/product-backlog.md && echo "PRESENT (should NOT exist until first real write)" || echo "ABSENT (correct)"`
Expected: `ABSENT (correct)` — the backlog is created only on the advisor's first real write.

- [ ] **Step 5: The standalone command exists and targets the standalone stage**

Run: `grep -c "stage=standalone" commands/product-advisor.md`
Expected: `1`.

- [ ] **Step 6: Run the manual verification** (gated, on-demand)

Follow `tests/product-advisor/MANUAL-VERIFICATION.md` Procedures 1–6 in a fresh session. Record any boundary leak (Procedure 3) as a `writing-skills` eval item, not a code bug.
