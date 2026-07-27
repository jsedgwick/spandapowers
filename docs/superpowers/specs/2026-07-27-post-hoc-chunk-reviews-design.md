# Post-hoc chunk reviews — design

Date: 2026-07-27
Status: approved design, not yet implemented

## Problem

Burndown reviews produce good artifacts, but they are expensive and — more importantly — they
are **blocking**. One burndown is `rounds × 3 + 2` subagent dispatches; at the shipped default of
`burndown.rounds: 7` that is 23 dispatches per stage, and the pass runs at up to three stages per
feature cycle (~69 dispatches). Every one of those runs sits between the developer and their next
step: `brainstorming`, `writing-plans`, and `subagent-driven-development` each run a burndown
immediately before their user-review gate.

The critical-path cost is the primary complaint. Total spend is a secondary concern, addressed
here by keeping chunk reviews narrow and cheap per run rather than by reducing what a burndown
does.

There is also a coverage gap that no amount of tuning fixes. Every existing burndown stage is
**diff-scoped or artifact-scoped**: spec vs. its context file, plan vs. the spec, working-tree
diff vs. the plan. A diff-scoped reviewer structurally cannot see problems that live in the
*accumulation* — a subsystem that grew across ten cycles where every individual diff was correct
and the thing they add up to is incoherent. Nothing in the current design ever looks at a
subsystem as a whole.

## Solution

A new top-level skill, `spandapowers:chunk-reviews`, that runs a burndown loop over a named,
charter-anchored region of the codebase — unattended, in an isolated worktree, on demand.
Chunks are auto-discovered and cataloged, so the run can be self-directing ("burn down everything
stale") rather than requiring the developer to pick a target.

The latency win comes from **relocation, not reduction**: the review still costs what it costs,
but it happens when the developer is not waiting on it.

## Non-goals

- **Does not change any stage-burndown default.** `burndown.stages` stays `spec,plan,impl`.
  A developer who wants the critical-path win turns off `impl` themselves. This design adds a
  capability and a debt ledger; it does not silently re-posture anyone's review policy.
- **Is not a general code reviewer.** That is `spandapowers:code-reviewer`. Chunk-review findings
  must anchor to a stated element of the charter (see "The anti-slop guard").
- **Does not resolve escalations autonomously.** Findings the orchestrator cannot confidently
  judge come back as a report, never as edits.
- **Does not rewrite approved charters.** Re-cataloging proposes changes; it never silently
  edits a charter the developer approved.

---

## 1. Shape and entry point

`spandapowers:chunk-reviews` is a **top-level skill**, a peer of `brainstorming` /
`writing-plans` / `subagent-driven-development`, never dispatched by them. It is invoked
directly:

| invocation | behavior |
|---|---|
| `/spandapowers:chunk-review` (no args) | print the catalog with staleness; **zero dispatches** |
| `/spandapowers:chunk-review catalog` | run or re-run auto-discovery |
| `/spandapowers:chunk-review <name>` | review one chunk |
| `/spandapowers:chunk-review --stale` | review every stale chunk, in staleness order |

Plain-language equivalents ("review the burndown subsystem", "what's stale?") resolve to the
same behaviors, for harnesses without slash commands.

Being top-level, it **owns run-start config resolution**: both config sections across all three
layers in precedence order `user > project > shipped`, with the same per-row fallback, the same
one-line warning on an unparseable row in an optional layer, the same fatal treatment of a bad
row in the shipped layer, and the same `reviewer-a == reviewer-b` collapsed-pair warning. It
holds the result as `resolved_config` for the whole run and forwards it to `burndown-reviews`,
`product-advisor`, and any `delegating-research-spikes` dispatch. Nothing re-reads config
mid-run.

### Extend `burndown-reviews`, do not fork it

The chunk loop is implemented as a **fourth stage, `chunk`, inside the existing
`burndown-reviews` skill** rather than as a parallel loop.

Rationale: the machinery that would otherwise be duplicated is substantial and heavily tuned —
round-by-round merge rules, severity adjacency, deferred-ID survival, the non-progress
short-circuit, the inventory pass, the trajectory report. Forking it means every future fix
lands twice or, realistically, once. The chunk mode's divergences are real but localized to
three named places: the predecessor input, step D (the disagreement pause), and step F (the
fixer dispatch, which gains a verification step). Everything else is identical.

The accepted cost: `burndown-reviews` is already a dense skill file and this makes it denser.
That is judged the better trade against two diverging copies.

### `stage=chunk` bypasses the stage gate

`burndown.stages` (`spec,plan,impl`) exists to control which points **in a feature cycle** run a
burndown. A chunk review is not a cycle stage — it is a thing the developer asked for by name,
on demand. Gating it behind that key would mean a developer who set `burndown.stages: spec` to
move fast silently cannot run the chunk reviews that were meant to be how they catch up.

Therefore `stage=chunk` **bypasses the stage gate entirely**. Invocation is the intent.
`burndown_intent` is likewise irrelevant at this stage and is not consulted: the developer
invoked the skill.

The same reasoning applies to `advisor.stages` for the chunk-stage advisor pass (§6).

---

## 2. Auto-discovery and the catalog

### Discovery signals

The cataloging pass is **one `research-delegate` dispatch**. It reads broadly and returns a
proposed catalog. It combines four signals:

1. **Directory structure** — the skeleton. On its own it is wrong: `skills/burndown-reviews/` is
   not the burndown chunk.
2. **Git co-change coupling** — files that historically land in the same commit belong together.
   Derived from a single `git log --name-only` pass at no dispatch cost. This is the signal that
   finds real boundaries: `skills/burndown-reviews/` + `agents/burndown-reviewer.md` +
   `agents/burndown-fixer.md` + `docs/superpowers/specs/2026-05-04-burndown-reviews-design.md` +
   `tests/burndown-reviews/` change together and *are* one chunk, despite living in five
   directories. Structure alone would never see that.
3. **Governing specs** — each spec in `docs/superpowers/specs/` maps to the files its cycle
   touched, giving a feature-area partition to cross-check against.
4. **A size budget** — anything too large to review in one reviewer context is split. A chunk
   covering 40% of the repo is useless.

### Coverage is a partition

**Every tracked file belongs to exactly one chunk**, with an explicit `unassigned` bucket for
files that match none.

Overlapping chunks would mean the same file reviewed twice and, worse, two fixers editing it in
separate runs under conflicting charters. Without a required partition, "what does no chunk
cover?" is unanswerable, producing blind spots that cannot be named. With it, coverage is
auditable and `unassigned` is a visible, shrinking to-do rather than a silent gap.

Discovery that cannot place a file does not invent a chunk for it — it puts it in `unassigned`.

### Catalog files

| path | nature |
|---|---|
| `docs/superpowers/chunks/<name>.md` | the durable per-chunk charter (§3). Developer-approved; never silently rewritten. |
| `docs/superpowers/chunks/INDEX.md` | **generated, never hand-edited.** Every chunk with globs, one-line purpose, last-reviewed SHA, commits-since, plus the `unassigned` list. |

`INDEX.md` is derived from the charters plus `git log`, so it cannot drift from them. Printing it
costs zero dispatches — the same posture as `/spandapowers:config`.

### Approval and re-cataloging

The developer approves the catalog once — names, globs, coverage — **in the main tree at kickoff,
before any worktree is cut**, and it is committed there. Re-cataloging later **diffs against the
existing catalog** and proposes additions, splits, and merges. It never rewrites an approved
charter. Files that appear and match no chunk land in `unassigned` and are flagged.

---

## 3. The charter

`docs/superpowers/chunks/<name>.md`:

```markdown
# <name>

- paths: <glob>, <glob>, …
- verify: <command> | none
- setup: <command>            # optional; run before verify in a fresh worktree
- governing specs: <path>, …

## Purpose
<what this chunk is for>

## Invariants
<things that must stay true>

## Non-goals
<what this chunk deliberately does not do>

## Review history
- 2026-07-27 · base a1b2c3d · converged r2 · 0 unresolved
```

### Generation

The first review of a chunk generates its charter: the orchestrator resolves the globs, reads the
code, derives governing specs from `git log` over those paths cross-referenced against
`docs/superpowers/specs/`, drafts the charter, and presents it for approval.

**This is the only prompt in the entire run, and it fires at kickoff — before the developer walks
away.** On approval it is written and committed in the main tree. Every later review of that
chunk reads it and prompts nothing.

Charter generation for chunks proposed by discovery happens as part of the catalog approval, so a
cataloged repo has charters for every chunk before the first review runs.

### The anti-slop guard

This is the failure mode the charter exists to prevent. Without an anchor, chunk-scoped reviewers
drift into generic code review — "this file is long", "add tests here", "consider extracting a
helper" — which is both what `code-reviewer` already does and what `burndown-reviewer` is
deliberately not for.

`burndown-reviewer` gets a **chunk-stage branch** in its instructions requiring every finding to
anchor to a stated element of the charter:

- a violated **invariant**
- a drift from stated **purpose**
- an encroachment on a stated **non-goal**
- an incoherence **across files** that each look correct individually

A finding that cannot be tied to one of those four is out of scope and must not be returned.

---

## 4. The unattended loop

`stage=chunk` inputs to `burndown-reviews`:

- `artifact_path` — the worktree root
- `predecessor` — `{ charter_path, chunk_paths, chunk_base }`
- `stage` — `chunk`
- `resolved_config`

### Preconditions

Run inside an isolated git worktree, created via `spandapowers:using-git-worktrees` on a
dedicated branch cut from `HEAD`. Record `chunk_base = HEAD`.

The worktree is what makes per-round revert safe. A fresh worktree at `HEAD` is **clean by
construction**, so `git reset --hard` plus a scoped `git clean` can never reach the developer's
main tree. The main tree stays untouched and usable throughout, and an abandoned or crashed run
leaves zero residue in it.

If the charter declares a `verify` command, run any declared `setup` and then the baseline verify
in the worktree before round 1.

### Round mechanics

Steps A, C, E, and F-bis are **mechanically unchanged** from the existing loop — step A dispatches
the two reviewers exactly as before, differing only in that the predecessor it hands them is the
charter rather than a spec, plan, or diff base. Two steps change behavior and one is new.

**Step D — no pause, ever.** Escalated findings are neither fixed nor dropped. They accumulate
into an `unresolved[]` list carried to the final report, each with the reviewer's claim, why the
orchestrator could not verify it, and a recommendation. Acting on uncertainty while the developer
is away is wrong; discarding the information is also wrong; deferring it costs nothing.

The high-escalation-rate edge case likewise does not pause. It writes a calibration warning line
into the report (e.g. "round 2 escalated 8 of 11 findings — reviewer calibration may be off").

These are the only two pause points in the existing loop. Removing both is what makes the run
genuinely walk-away.

**Step F-verify (new) — the safety gate.** After each fixer dispatch:

| charter state | gate |
|---|---|
| `verify` command declared, baseline green | run the command. Green-before → red-after means the round regressed. Revert it. |
| `verify: none` | one extra `burndown-reviewer` dispatch in **verify mode**, given the charter, the applied `fix_list`, and the round's diff. It answers one question: did these edits do what the findings asked without violating a stated invariant? "Regressed" → revert the round. |
| `verify` declared but baseline **red** | a failing suite cannot function as a gate. Report this prominently and fall back to the verify dispatch for the whole run, rather than reporting a false red on every round. |
| `setup` declared and it **fails** | same fallback as a red baseline — degrade to the verify dispatch. A fresh worktree lacks `node_modules`, `.env`, and build artifacts; a setup failure is an environment problem, not a code problem, and must not be reported as one. |

A reverted round is **not fatal**. Its findings carry forward as deferred and the loop continues
to the next round.

Commit and revert are part of this step. Each accepted round commits on the branch
(`chunk-review(<name>) r{N}: …`). A rejected round is `git reset --hard HEAD` plus a `git clean`
scoped to the chunk globs — safe because of the worktree isolation and the per-round commits.

**The fixer is scoped to `chunk_paths`.** It may not edit a file outside the chunk's globs. If a
finding requires one, the fixer defers it and the orchestrator surfaces it in `unresolved[]` naming
the chunk that owns the file. This is what the partition requirement (§2) buys: because chunks do
not overlap, two chunk reviews can never contend for the same file, which is what makes the
sequential sweep below safe on a single branch.

### Termination and finishing

The inventory pass at round `chunk_rounds + 1` is unchanged. After it, the advisor pass runs
(§6), then the report is emitted.

The developer returns to a branch with N round commits. Merging is a normal
`spandapowers:finishing-a-development-branch` call. The branch exists for revert mechanics, not
to force a diff review — the gate is what earns the option to merge without reading it — but the
option to look is free.

### The `--stale` sweep

A sweep uses **one worktree and one branch for the whole run**, reviewing chunks sequentially in
staleness order. It does not create a worktree per chunk: the partition guarantee plus the
fixer's `chunk_paths` scoping means sequential chunks cannot contend, and one branch means one
merge decision instead of ten.

Each chunk's rounds commit under its own `chunk-review(<name>) r{N}` messages, so a single bad
chunk's commits can be dropped without discarding the sweep.

**A chunk that aborts does not stop the sweep.** Its abort is recorded, its ledger line is *not*
written (leaving it correctly stale), and the sweep proceeds to the next chunk. The report names
every aborted chunk.

Before starting, a sweep **reports its projected dispatch count** — chunks × per-chunk cost, split
by gated and gateless — and gets confirmation. This is the one place the spend is large enough
that a surprise would be unacceptable, and the confirmation lands at kickoff, before the developer
walks away.

---

## 5. The review-debt ledger

Each review appends one line to its charter's `## Review history`: date, `chunk_base` SHA,
outcome, rounds run, unresolved count.

Staleness is then a pure computation: `git log <last-reviewed-sha>..HEAD -- <globs>`. That is
what makes the zero-dispatch catalog print, and `--stale` ordering, possible.

**The ledger line is written in the worktree, on the branch.** Merge the branch and the ledger
lands with it; discard the branch and it does not — so a discarded review correctly leaves the
chunk still showing as stale. Review debt is marked paid only if the work actually landed. This
is deliberate, not incidental.

A chunk with no `## Review history` entries is maximally stale and sorts first under `--stale`.

---

## 6. Advisor pass

After the inventory pass converges, `product-advisor` runs at **deep** depth scoped to the chunk:

- `stage=chunk`, `artifact_path=<worktree root>`
- `chunk_scope = { chunk_paths, charter_path }`
- `backlog_path=docs/superpowers/product-backlog.md`
- `origin_ref = chunk:<name>`
- `resolved_config`

It is **digest-only with no gate** — it appends `open` ideas to the backlog and prints a digest,
exactly as it does at SDD's impl stage. That is what keeps it walk-away safe. Those ideas are
decided the next time the developer hits any spec or plan gate, through the existing resurface
mechanism; no new decision surface is introduced.

The backlog append commits on the branch and travels with the merge, consistent with the ledger.

As established in §1, `stage=chunk` bypasses `advisor.stages` for the same reason it bypasses
`burndown.stages`.

---

## 7. Configuration

One new key in the `## limits` table:

| key | value | recognized values |
|---|---|---|
| `burndown.chunk_rounds` | `3` | an integer >= 1 |

Default 3, not 7. At 7 a gateless chunk review would be 30 dispatches — *more* than an
impl-stage burndown, which would undercut the entire purpose. Reviewers converge on
findings-per-round quickly, and a chunk review is cheap to simply run again.

**No new model roles.** Chunk reviews reuse `reviewer-a`, `reviewer-b`, `fixer`, `advisor`, and
`research-delegate` (for the discovery dispatch) as configured.

`/spandapowers:config` gains `burndown.chunk_rounds` in its merged table and in its
dispatches-implied projection.

---

## 8. Cost

| operation | dispatches |
|---|---|
| Catalog print (`INDEX.md`) | **0** |
| Auto-discovery / re-catalog | 1 |
| One chunk, declared gate, 3 rounds | 3×3 + 2 inventory + 1 advisor = **12** |
| One chunk, gateless (4-dispatch rounds) | 3×4 + 2 + 1 = **15** |
| Full stale sweep, ~8–10 chunks | **~100–150** |
| *(for comparison)* current impl-stage burndown | 23 |
| *(for comparison)* current full feature cycle | ~69 |

A full sweep is genuinely expensive — comparable to two feature cycles. It is bounded and
predictable rather than open-ended, it runs unattended, and none of it is on the critical path.

Being top-level, a chunk-review run closes with the standard **run-close spend report**: by pass
(discovery, burndown, advisor), the per-role table for the roles this skill dispatches, rounds
actually run versus `burndown.chunk_rounds`, and which passes were skipped and why. No cost
figure is computed — the usage block carries no model attribution, so a currency figure could
only be guessed.

---

## 9. Report

On termination the run emits:

1. The **trajectory report** from `burndown-reviews` — its thirteen columns plus the per-role
   table, unchanged.
2. A **reverted-rounds** section: which rounds the gate rejected, and on what evidence.
3. The **`unresolved[]` list** — every escalated finding the orchestrator could not confidently
   judge, with claim, uncertainty, and recommendation. This is the only thing the developer must
   act on manually.
4. Any **calibration warning** from the high-escalation-rate check.
5. The **advisor digest**.
6. The **run-close spend report**.

---

## Open risks

- **Charter quality determines finding quality.** A vague charter yields vague findings. The
  approval prompt at kickoff is the control, and it is the one place the developer's attention is
  genuinely required.
- **The verify-mode dispatch is a model judgment, not a green suite.** For gateless chunks the
  gate is weaker than for tested ones. This is a known and accepted weakening; it is non-zero,
  which is the bar it had to clear.
- **A full stale sweep is a large, unattended spend.** Mitigated by the projected-dispatch-count
  confirmation at kickoff (§4), but the projection is a ceiling, not a forecast — early
  convergence means real spend is usually lower, and the report should say so rather than letting
  the ceiling read as the expected cost.
