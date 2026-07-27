# Post-hoc chunk reviews — design

Date: 2026-07-27
Status: approved design, not yet implemented

## Problem

Burndown reviews produce good artifacts, but they are expensive and — more importantly —
**blocking**. One burndown is `rounds × 3 + 2` subagent dispatches; at the shipped
`burndown.rounds: 7` that is 23 per stage, at up to three stages per feature cycle (~69). Every one
sits between the developer and their next step: `brainstorming`, `writing-plans` and
`subagent-driven-development` each run one immediately before their user-review gate. The
critical-path cost is the primary complaint; total spend is secondary, addressed here by keeping
chunk reviews narrow and cheap per run rather than by reducing what a burndown does.

There is also a coverage gap no amount of tuning fixes. Every existing burndown stage is
**diff-scoped or artifact-scoped**: spec vs. its context file, plan vs. the spec, working-tree diff
vs. the plan. A diff-scoped reviewer structurally cannot see problems that live in the
*accumulation* — a subsystem grown across ten cycles where every individual diff was correct and the
thing they add up to is incoherent. Nothing in the current design ever looks at a subsystem whole.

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
  edits a charter the developer approved. Splits and merges do not rewrite charters either —
  they *retire* them and propose successors, under the same approval (§2).

---

## 1. Shape and entry point

`spandapowers:chunk-reviews` is a **top-level skill**, a peer of `brainstorming` /
`writing-plans` / `subagent-driven-development`, never dispatched by them. It is invoked
directly:

| invocation | behavior |
|---|---|
| `/spandapowers:chunk-reviews` (no args) | print the catalog with staleness; **zero dispatches** |
| `/spandapowers:chunk-reviews catalog` | run or re-run auto-discovery |
| `/spandapowers:chunk-reviews <name>` | review one chunk |
| `/spandapowers:chunk-reviews --stale` | review every stale chunk, in staleness order |
| `/spandapowers:chunk-reviews --stale <N>` | review the **N stalest** chunks and stop |
| `/spandapowers:chunk-reviews --stale --max-dispatches <D>` | take chunks in staleness order until the next one would exceed `D` |

**The bound is a cut across a list the run already sorts and prices.** §4 defines a total order
over stale chunks and computes a per-chunk projected cost from the baseline matrix *before* asking
for confirmation, so `--stale <N>` and `--max-dispatches <D>` add no new machinery — they truncate
an ordered, costed list. `--stale` with no bound is the whole list.

This exists because all-or-nothing is the wrong shape for the mode that costs the most. A developer
looking at nine stale chunks and a three-figure confirmation has, without a bound, only two real
options: pay for all nine, or name chunks one at a time across nine invocations, re-deriving the
order by hand and re-cutting a worktree each time. The likely outcome of that choice is **no
review at all**, when the three stalest would have delivered most of the value. A bound makes debt
paydown incremental rather than a single expensive event, which is what turns a chunk review from
a thing done once at catalog time into a routine.

**One name, everywhere: `chunk-reviews`, plural** — `skills/chunk-reviews/`,
`commands/chunk-reviews.md`, `/spandapowers:chunk-reviews`, matching the repo's existing
`product-advisor` pairing and its sibling loop `burndown-reviews`. The singular survives only in
the per-round commit message `chunk-review(<name>) r{N}`, where it is a conventional-commit scope
rather than a skill reference — and where §4's staleness predicate depends on it.

Plain-language equivalents ("review the burndown subsystem", "what's stale?") resolve to the same
behaviors, for harnesses without slash commands.

**`<name>` must already be in the approved catalog.** It is a lookup, not a definition: if
`docs/superpowers/chunks/<name>.md` does not exist the run stops with `no such chunk: <name> — run
/spandapowers:chunk-reviews catalog first` and dispatches nothing. There is nowhere else for its
globs to come from and no way to check them against the partition invariant (§2) without the rest
of the catalog in hand. Naming a chunk is a cataloging operation, and cataloging is what carries
the developer's approval.

Being top-level, it **owns run-start config resolution** — both sections, all three layers,
`user > project > shipped`, by the standard rules (per-row fallback, one-line warning on an
unparseable optional row, fatal on a bad shipped row, collapsed-pair warning). It holds the result
as `resolved_config` and forwards it to `burndown-reviews` and `product-advisor`; nothing re-reads
config mid-run. The discovery dispatch takes only its model from it (§2).

### Extend `burndown-reviews`, do not fork it

The chunk loop is implemented as a **fourth stage, `chunk`, inside the existing
`burndown-reviews` skill** rather than as a parallel loop.

Rationale: the machinery that would otherwise be duplicated is substantial and heavily tuned —
round-by-round merge rules, severity adjacency, deferred-ID survival, the non-progress short-circuit,
the inventory pass, the trajectory report. Forking means every future fix lands twice or,
realistically, once. The divergences, in full — §4 is the normative text for each:

| # | divergence |
|---|---|
| 1 | The **stage gate is bypassed** and `burndown_intent` is not consulted (§1 below). |
| 2 | **`burndown.rounds` resolves to `burndown.chunk_rounds`** (rule below). |
| 3 | The **predecessor input** is `{ charter_path, chunk_paths, fixer_writable_paths, chunk_base }`. |
| 4 | The **hash domain** is the chunk's globs, not one artifact file (§4). |
| 5 | `burndown-reviewer` gains a **chunk-stage anchoring branch**, a **cross-file location form** (both §3) and a **verify mode** (§4). |
| 6 | **Step B** loses its high-escalation-rate pause at **both** occurrences (it becomes a report line) and gains a `rejected_fixes[]` consult before it verdicts (§4). |
| 7 | **Step C** gains a match rule for cross-file locations (§4). |
| 8 | **Step D** never pauses; escalations accumulate into `unresolved[]` (§4). |
| 9 | **Step E**'s early-clean path no longer returns early (§4). |
| 10 | **Step F**'s fixer is path-scoped to `chunk_paths` minus a read-only set (§2, §4). |
| 11 | **Step F-verify is new**: a per-round safety gate, plus per-round commit and revert (§4). |
| 12 | **Step F-bis** skips reverted rounds and gains a consecutive-revert abort (§4). |
| 13 | The inventory pass's **non-convergence prompt becomes a report line**, its **return label reflects `unresolved[]`**, and the "run more rounds" voice tunable is unavailable (§4). |

That is more than a handful, and it is the honest count — still one loop's worth of divergence
against six shared subsystems, which is why extension beats forking.

**Deliberately *not* on that list:** the advisor pass, the ledger line, the `INDEX.md` row and
their commit. Those belong to the parent, and §4 § Termination and finishing states why.

`skills/burndown-reviews/SKILL.md` carries every divergence above and needs five edits of its own,
each because the file states a closed contract that `stage=chunk` violates — the same defect §4
catches in the two agents it dispatches:

- **§ Inputs' `stage` enum admits `chunk`.** Closed at `spec | plan | impl` today, so every
  per-stage branch beneath it is undefined for a fourth value.
- **§ Inputs' `predecessor` shapes gain the chunk shape** (§4). The three documented shapes are a
  context path, a spec path and `{ plan_path, diff_base, diff_paths }`; none carries a charter.
- **§ Configuration records the `burndown.rounds` → `burndown.chunk_rounds` resolution.** It
  enumerates the keys the skill reads and asserts they are never defaulted inline, so a substitution
  it does not name has nowhere to be true.
- **§ Loop execution's stage-gate table gains a `chunk` carve-out.** Divergence #1 is the most
  foundational of the thirteen and today has nowhere to be true: that table is a closed two-input
  decision over `burndown.stages` × `burndown_intent` with no bypass row, so a fourth stage falls
  into one of its six cells. The carve-out reads: at `stage=chunk` the table is not consulted at
  all and the gate is skipped — the exact analogue of `product-advisor`'s `standalone` carve-out,
  which §6 extends to chunk for the same reason.
- **§ Inputs' `burndown_intent` bullet, § Overview's artifact list, and the Announce
  instruction.** `burndown_intent` is declared unconditionally "supplied by the invoking parent",
  which §4 contradicts — at chunk it is neither passed nor consulted, so the bullet needs that
  exception stated. § Overview describes the subject as "an artifact (spec, plan, or working
  tree)", which a chunk's glob set is none of. And the Announce line fires "only after the stage
  gate passes", a precondition that is vacuous once the gate is bypassed; at chunk the
  announcement is unconditional.

**Every file that gets body edits also gets its frontmatter `description` amended — stated once
here, binding on §1, §4, §6 and §7 alike.** A description is the selection surface a harness
matches against, not inert prose, and three of them enumerate exactly the closed stage set the body
edits are opening: `agents/burndown-reviewer.md` ("spec, plan, or impl"),
`agents/product-advisor.md` ("spec, plan, impl, or standalone", plus "deep at impl and
standalone"), and `skills/product-advisor/SKILL.md` ("light at spec/plan, deep at impl"). §7
already applies this standard to `commands/config.md` by name; it is the same standard everywhere,
and the per-file lists below do not repeat it.

The two agent definitions it dispatches, `agents/burndown-reviewer.md` and
`agents/burndown-fixer.md`, need edits of their own; those are in §4. The accepted cost is that an
already-dense skill file gets denser — the better trade against two diverging copies.

### `burndown.rounds` resolves to `burndown.chunk_rounds`

At `stage=chunk`, **every** read of `burndown.rounds` inside `burndown-reviews` resolves to
`burndown.chunk_rounds` instead. There is no second loop bound and no place the two coexist.

Every derived number follows automatically: the burn loop runs 1 through `chunk_rounds`; the
inventory pass is `chunk_rounds + 1`; finding IDs stamp against those round numbers; and the
non-convergence text's `N` is the actual last round (written into the report rather than asked —
§4). At shipped defaults, an inventory pass at r4, not r8.

### `stage=chunk` bypasses the stage gate

`burndown.stages` exists to control which points **in a feature cycle** run a burndown. A chunk
review is not a cycle stage — it is a thing the developer asked for by name, on demand — and gating
it behind that key would mean a developer who set `burndown.stages: spec` to move fast silently
cannot run the chunk reviews meant to be how they catch up.

Therefore `stage=chunk` **bypasses the stage gate entirely**; invocation is the intent, and
`burndown_intent` is likewise not consulted. The same reasoning applies to `advisor.stages` for the
chunk-stage advisor pass (§6).

---

## 2. Auto-discovery and the catalog

### Discovery signals

The cataloging pass is **one direct `Task` dispatch** — a `general-purpose` agent on the model
configured for the `research-delegate` role. It reads broadly and returns a proposed catalog.

**It does not go through `delegating-research-spikes`.** `research-delegate` is a *model role* in
the config's `## models` table, not an agent and not that skill. Routing discovery through the
spike skill would buy a spike spec, its own burndown, and a user approval gate that lands mid-run
— three things this pass does not want, at a cost far above the one dispatch budgeted here, and
the gate would break the walk-away constraint. One dispatch means one dispatch.

It combines four signals:

1. **Directory structure** — the skeleton. On its own it is wrong: `skills/burndown-reviews/` is
   not the burndown chunk.
2. **Git co-change coupling** — files that historically land in the same commit belong together,
   from a single `git log --name-only` pass at no dispatch cost. This is the signal that finds real
   boundaries: `skills/burndown-reviews/`, the two burndown agents, that subsystem's design spec
   and `tests/burndown-reviews/` change together and *are* one chunk despite living in five
   directories. Structure alone would never see that.
3. **Governing specs** — each spec in `docs/superpowers/specs/` maps to the files its cycle
   touched, giving a feature-area partition to cross-check against.
4. **A size budget the discovery agent can actually evaluate.** "Too large for one reviewer
   context" is not a measurement, and chunk count is what §8's cost model rests on, so the budget
   is numeric: **target ≤ 30 tracked files or ≤ 250 KB per chunk; hard cap 60 files or 500 KB**,
   above which the chunk must be split. The corresponding **target chunk count is one per 15–25
   tracked files** — 8–12 for this repo's ~200, the range §8 prices. Discovery reports each
   proposed chunk's file count and byte total in the approval prompt. The numbers are approximate
   on purpose: they exist so two implementers produce comparable catalogs.

### Coverage is a partition

**Every tracked file belongs to exactly one chunk**, with an explicit `unassigned` bucket for
files that match none — except for the excluded set below, which is outside the partition
entirely.

Overlapping chunks would mean the same file reviewed twice and, worse, two fixers editing it in
separate runs under conflicting charters. Without a partition, "what does no chunk cover?" is
unanswerable. With it, coverage is auditable and `unassigned` is a visible, shrinking to-do rather
than a silent gap. Discovery that cannot place a file does not invent a chunk for it — it puts it
in `unassigned`.

**One glob dialect, named once, used by every consumer.** A charter's `paths:` strings are **git
pathspecs with `:(glob)` magic**: matched against repo-relative paths, `*` never crossing `/` and
`**` crossing it. The `paths:` line is **split on commas**, each element trimmed of surrounding
whitespace, and an element containing a literal comma is double-quoted. Every consumer uses that
one matcher over that one splitting — discovery, the file-level partition, the disjointness check
below, §4's staleness `git log … -- <globs>`, §4's hash domain, and the fixer's path scoping.
Pinning it is not pedantry: `git log`'s default pathspec has `*` crossing `/`, so without a named
dialect the same string means one thing to the staleness predicate and another to the partition,
and a catalog that passes the disjointness check filters `git log` differently.

**Leading-wildcard globs are rejected by explicit rule.** A pattern whose first path segment
contains a wildcard — `**/*.test.js`, `*.md` — is refused at catalog time, naming the pattern and
the chunk, because it can match at any depth anywhere in the tree and therefore overlaps every
other chunk by construction. Stating it as a rule matters because such a glob is *also* rejected
as an accident of the prefix procedure below (its literal prefix is empty, and the empty string is
a prefix of everything), and a rejection nobody can explain reads as a bug in the check.

**Disjointness is checked over globs, not only over files.** A file-level check is necessary and
not sufficient: two chunks can hold overlapping glob patterns that no currently-tracked file
happens to match, and the overlap stays invisible until a file lands in it — including a file a
fixer creates, since §4's hash domain admits new in-glob files with no re-catalog. Discovery must
therefore verify that **no two chunks' glob sets can match a common path**, before the file-level
partition is computed, by a stated procedure rather than by judgement: normalize each glob to its
**literal prefix** (everything up to its first wildcard) plus a wildcard tail, and treat two globs
as overlapping if either literal prefix is a prefix of the other. Reject the catalog on any
overlap, and on any glob the normalization cannot handle. Erring toward rejection costs one
re-catalog; accepting an overlap costs the invariant.

If a file matching two chunks' globs is nonetheless observed at run start, the run **stops**, naming
the file and both chunks and directing the developer to re-catalog. It is not resolved by picking a
chunk: §4's fixer scoping and its no-contention guarantee rest on this invariant, and silently
assigning the file would leave that guarantee quietly false.

#### Excluded from the partition

A total partition over *every* tracked file would sweep this system's own control plane into some
chunk's globs, and a `chunk_paths`-scoped fixer could then rewrite an approved charter or the
generated index — violating two stated non-goals. So the partition is over tracked files **minus**
this set:

| path | disposition |
|---|---|
| `docs/superpowers/chunks/**` | Charters are developer-approved input; `INDEX.md` is generated. Neither is review subject matter, neither may ever be a fixer target. Discovery must not propose a chunk matching these paths, and they are not listed in `unassigned`. |
| `docs/superpowers/product-backlog.md` | `product-advisor` owns every write to it (§6); a fixer editing it would corrupt the de-dup index. |

Two further paths are **inside** the partition but **never fixer-writable**:

| path | disposition |
|---|---|
| `docs/superpowers/specs/**` | assigned to the chunk whose code each spec governs, so a reviewer can see spec-vs-code drift — a real incoherence and exactly what this design exists to catch. But a spec is an approved design record and the predecessor input every other burndown stage depends on; an unattended fixer must not rewrite one. A finding requiring a spec edit surfaces in `unresolved[]`. |
| `docs/superpowers/plans/**` | same reasoning: assigned for visibility, read-only to the fixer. |

This gives the fixer two path sets, both derived from the charter and both used in §4:
`chunk_paths` (what the reviewers see) and `fixer_writable_paths` = `chunk_paths` minus the
read-only set (what the fixer may edit).

#### Chunk names

A chunk name is **lowercase kebab-case** — `[a-z0-9]+(-[a-z0-9]+)*` — because it appears in a
filename, a commit message and the advisor's `origin:` stamp, and needs a character set safe in
all three.

`index`, `unassigned`, `catalog` and `stale` are **reserved**: `index` collides with the generated
`INDEX.md` in the same directory; `unassigned` is the bucket name; `catalog` is a bare-word
subcommand in §1's grammar, so a chunk so named would be unreachable; `stale` guards defensively
against a bare `--stale`. Discovery rejects all four, as it rejects any name failing the pattern.

### Catalog files

| path | nature |
|---|---|
| `docs/superpowers/chunks/<name>.md` | the durable per-chunk charter (§3). Developer-approved; never silently rewritten. |
| `docs/superpowers/chunks/INDEX.md` | **generated, never hand-edited.** Every chunk with globs, one-line purpose, last-reviewed SHA and date, plus the `unassigned` list. |

**`INDEX.md` stores no staleness figure.** It carries only what the charters carry — globs, the
one-line purpose, and the last-reviewed SHA and date copied from each `## Review history`. A stored
`commits-since` would be wrong one commit after it was written; the point of recording a SHA is that
the count is recoverable from it, and **commits-since is therefore computed at print time**, per
chunk, by §4's staleness predicate. That is what makes the derived-from-charters claim true:
`INDEX.md` holds no independently-mutable state, so it cannot drift.

**The print never writes.** With no args the skill reads `INDEX.md` and the charters, runs
`git log` and prints; it regenerates and commits nothing. A read-only command that writes is a
trap, and a zero-dispatch print that dirties the developer's tree is worse than no print.
`INDEX.md` is rewritten at exactly two moments, each already owning a commit: the cataloging pass
writes it in the main tree at approval, and each chunk review rewrites its own row on the branch
alongside the ledger line (§5). A print that finds it missing or inconsistent with the charters
says so and names `catalog` as the fix. Printing costs zero dispatches — the same posture as
`/spandapowers:config`.

### Approval and re-cataloging

The developer approves the catalog once, **in the main tree at kickoff, before any worktree is
cut**, and it is committed there.

**That commit is path-scoped** — `git add docs/superpowers/chunks/` and nothing else — so a dirty
main tree at kickoff is **tolerated, not a precondition failure**. The run never stages the
developer's unrelated work in flight. This and the gitignore remediation below are the only
main-tree writes the run performs, at kickoff or ever.

**The gitignore remediation is path-scoped too, and `chunk-reviews` performs it rather than
delegating it.** `using-git-worktrees`' own remediation reads only "Add appropriate line to
.gitignore / Commit the change" — no scoping — so an unscoped `git commit -a` there would stage
the in-flight work a dirty main tree was just declared safe to hold, defeating the rule the
paragraph above exists to state. So before invoking that skill, `chunk-reviews` runs
`git check-ignore` on the directory it is about to pass as `$LOCATION` (§3) and, on a miss, appends
the line and commits it with `git add .gitignore` and nothing else. The skill's own remediation is
then reached with the directory already ignored and is a no-op, so this costs no edit to that
file.

**The approval covers full charter content, not just the boundaries.** The single prompt presents
each proposed chunk's name, globs and coverage *and* its complete drafted charter body, for every
chunk in the catalog. That is what makes "Developer-approved" true above, and what lets a `--stale`
sweep run unattended across ten chunks the developer has never individually opened: no chunk is
left drafted-but-unapproved for its first review to resolve, which would stop the first sweep at
every chunk to ask. The cost is a heavier kickoff prompt, and that is the right place for it — the
developer is present, and charter quality is the single largest determinant of finding quality
(see Open risks).

Re-cataloging later **diffs against the existing catalog** and proposes additions, splits, and
merges. Files that appear and match no chunk land in `unassigned` and are flagged.

#### Splits and merges retire charters; they do not rewrite them

A split supersedes one charter and a merge combines two, so "proposes splits and merges" and
"never rewrites an approved charter" coexist only under one definition. A **split** of `foo` into
`foo-core` and `foo-cli` is a retirement plus two new charters: presented and approved exactly like
an addition, and on approval the successors are written and `foo.md` deleted in the same commit, so
git holds the old charter and nothing is edited in place. A **merge** is the same operation with
the arrows reversed.

**Ledger inheritance is stated, not left to chance** — `## Review history` is the sole staleness
input, and a successor with an empty history would read as never-reviewed, sending the next sweep to
re-review work just done:

- **Split:** each child's history opens with the parent's most recent entry, copied verbatim and
  annotated `(inherited from foo)`. Both children correctly start at the parent's last-reviewed SHA
  — that commit really did cover both glob sets.
- **Merge:** the successor inherits the **oldest** last-reviewed SHA among its inputs, annotated
  with which input it came from. The newest would silently mark the less-reviewed half fresh; the
  oldest over-reports staleness, costing one review and hiding none.
- Older entries are not copied — they are in git, and staleness needs only the most recent line.

---

## 3. The charter

`docs/superpowers/chunks/<name>.md`:

```markdown
# <name>

- paths: <glob>, <glob>, …   # git pathspecs, :(glob) semantics; comma-split (§2)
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

**Charters are drafted inside the cataloging pass. There is no review-time generation path.** For
each chunk it proposes, the discovery agent resolves the globs, reads the code, derives governing
specs from `git log` over those paths cross-referenced against `docs/superpowers/specs/`, and
drafts the complete charter body. Every charter goes into the single kickoff approval batch (§2);
on approval all are written and committed in the main tree alongside `INDEX.md`.

A review therefore **reads** an approved charter and prompts nothing — not just every *later*
review, but every review there is; §1 enforces the same rule from the other side. A mid-run approval
path would break the walk-away constraint at the first chunk of the first sweep.

### Every prompt in the run, and where it fires

**All prompts fire at kickoff, before the developer walks away; once the loop starts, nothing
asks.** There are three, one of which usually does not fire at all:

| # | prompt | when |
|---|---|---|
| 1 | worktree directory selection | only if unresolvable (see below); asked in the same kickoff batch as #2 |
| 2 | catalog + charter approval (§2) | first run, or any re-catalog |
| 3 | projected dispatch count confirmation (§4) | `--stale` sweeps only |

Two of `using-git-worktrees`' own interaction points would otherwise fire *after* kickoff: its
§ Directory Selection step 3 ("Ask User"), and its § Creation Steps step 4 baseline, whose failure
branch asks whether to proceed and which that skill's Red Flags name twice ("Skip baseline test
verification", "Proceed with failing tests without asking"). Each is **relocated or substituted**,
and the two together are the **two named edits to `skills/using-git-worktrees/SKILL.md`** this
design needs — neither point has a caller-supplied carrier today, which is the whole difficulty:

**The directory prompt is pre-resolved, which takes one named edit to
`skills/using-git-worktrees/SKILL.md`.** That skill's caller contract exposes only `$BRANCH_NAME`
and `$BRANCH_SHORTNAME`; `$LOCATION` is an internal of its Create Worktree step, so "the answer is
passed in" has no carrier today — and the branch that matters is exactly the one where nothing
resolves and its step 3 asks, mid-run. The edit has three parts: add an optional caller-set
**`$LOCATION`** to § Integration's caller contract; scope § Directory Selection's priority order to
apply **only when it is unset**; and give § Create Worktree's `case $LOCATION` a **default arm**
taking the value as a literal directory. The default arm is not bookkeeping — that `case` has
exactly two arms today, so a CLAUDE.md preference, which may be any path, falls through both and
leaves `path` unset, failing as `git worktree add "" "$BRANCH_NAME"` mid-run. Optional and
unset-defaulted leaves every existing caller byte-identical.

With that in place `chunk-reviews` runs the same priority order itself before invoking the skill —
`.worktrees/`, `worktrees/`, then a CLAUDE.md preference — and passes the winner as `$LOCATION`. If
none resolves the question is asked at kickoff, batched with the catalog approval. Asked earlier,
or not at all; never mid-run. Per the same contract it passes `$BRANCH_SHORTNAME`
(`chunk-review-<name>`, or `chunk-sweep` for a sweep) with `$BRANCH_NAME` unset, and never composes
a branch name itself.

**The charter's `setup` + `verify` *is* the baseline verification, and substituting it takes a
second named edit to `skills/using-git-worktrees/SKILL.md`.** That skill's step 4 exists to prove
the worktree starts clean, and its examples (`npm test`, `cargo test`, `pytest`) are placeholders
for a project-appropriate command. At `stage=chunk` the project-appropriate command is the one the
developer approved in the charter, scoped to the chunk — a strictly better baseline than a
repo-wide suite, and in this repo the only one available at all, since there is no universal test
runner.

**But "the project-appropriate command is passed in" has no carrier today either**, exactly as
`$LOCATION` had none. § Creation Steps 3 and 4 auto-detect and run `npm install` and `npm test`
with no caller input at all, and step 4's failure branch is the literal instruction "Report
failures, ask whether to proceed or investigate" — a prompt, fired mid-run. That is not a
hypothetical here: this repo's `package.json` declares no `scripts` block, so `npm test` exits
non-zero in every worktree cut from it, firing that prompt on the first chunk of the first sweep.
So the second edit has three parts: add optional caller-set **`$SETUP_CMD`** and **`$VERIFY_CMD`**
to § Integration's caller contract; have steps 3 and 4 run those commands **in place of** their
auto-detection whenever set, with the literal value `none` meaning "run nothing at this step"; and
add an optional caller-set **`$ON_VERIFY_FAIL=return`** which makes step 4 report the failure and
hand it back to the caller instead of asking. That flag is what scopes the two Red Flags the
paragraph above named — "Skip baseline test verification" and "Proceed with failing tests without
asking" now govern the unset default, and the set case is neither skipping nor proceeding
silently. Unset, every existing caller is byte-identical.

`chunk-reviews` therefore passes `$SETUP_CMD` = the charter's `setup` (or `none`), `$VERIFY_CMD` =
the charter's `verify` (or `none`), and `$ON_VERIFY_FAIL=return`. Two substitutions follow, and the
honest framing is substitution, not "nothing is skipped":

- **The failure branch is answered in advance.** That skill reports failures and asks whether to
  proceed; there is nobody to ask, so `$ON_VERIFY_FAIL=return` routes the result back and §4's
  declared degradation path replaces the question — a red baseline or a failing `setup` is reported
  prominently and degrades the round gate to the verify dispatch for the whole run. The failure is
  neither hidden nor silently proceeded past, and it changes the run's behavior, which is what the
  ask was for.
- **A `verify: none` chunk has no baseline command, so that Red Flag is met by substitute, not
  satisfied.** In this repo that is the *common* case, not an edge one. The round-1 verify dispatch
  is the substitute: it asks a model the question a suite would have answered, and it is the gate
  from round 1. Naming that substitution — rather than claiming nothing is skipped — is the
  reconciliation, and it is why gateless chunks get a gate at all (§4).

### The anti-slop guard

This is the failure mode the charter exists to prevent: without an anchor, chunk-scoped reviewers
drift into generic code review — "this file is long", "add tests here" — which is what
`code-reviewer` already does and what `burndown-reviewer` is deliberately not for.

`burndown-reviewer` gets a **chunk-stage branch** requiring every finding to anchor to a stated
element of the charter: a violated **invariant**, a drift from stated **purpose**, an encroachment
on a stated **non-goal**, or an incoherence **across files** that each look correct individually. A
finding tied to none of those four is out of scope and must not be returned.

**The fourth anchor needs a location form the others do not.** `burndown-reviewer` anchors a code
finding to one file plus one line, and step C matches by overlapping line range — neither of which
expresses "these four files disagree with each other". Since that anchor is why this design exists,
the chunk-stage branch also extends the location shape:

```
location: { file: <primary anchor path>, line: <line in that file>, also: [<path>, …] }
```

- `file` + `line` is the **primary anchor** — where a fixer would start, or the file whose content
  most directly evidences the incoherence. Always populated, so every existing consumer of
  `location.file` keeps working.
- `also` lists the other participating paths; empty for the first three anchor types.

Step C's match rule and the fixer's handling of these findings are in §4.

---

## 4. The unattended loop

`stage=chunk` inputs to `burndown-reviews`:

- `artifact_path` — the worktree root
- `predecessor` — `{ charter_path, chunk_paths, fixer_writable_paths, chunk_base }`
- `stage` — `chunk`
- `resolved_config`

`burndown_intent` is not passed and not consulted (§1).

**`charter_path` is an absolute path rooted in the worktree**, never repo-relative — a relative
path resolves against the orchestrator's cwd, which is the main tree, so the loop would read a
pre-kickoff charter and any write against it would land outside the branch. §6's `backlog_path`
carries the same rule for the same reason. `chunk_paths` and `fixer_writable_paths` stay
repo-relative, because repo-relative is what §2's pathspec matcher consumes; they are matched
inside the worktree.

### Preconditions

Run inside an isolated git worktree, created via `spandapowers:using-git-worktrees` on a
dedicated branch, per the prompt-reconciliation rules in §3.

**The branch is cut from the main tree's `HEAD`** — that is the start-point handed to the skill's
claim sub-step, and the worktree is checked out there. It has to be `HEAD` and not the merge-base:
the catalog commit §2 just made sits on the main tree's current branch, so a worktree cut from the
merge-base would not contain `docs/superpowers/chunks/` at all, `charter_path` would not resolve,
and the ledger and `INDEX.md` writes would have no file to append to. `chunk_base` below is a
*recorded SHA*, never the checkout point.

**`chunk_base` is recorded once per run, not once per chunk, and it is a merge-base**: at worktree
creation, `git merge-base HEAD <default-branch>` against the *main tree's* `HEAD`, used as
`chunk_base` for every chunk in the run.

Two hazards are closed here, and the ledger needs both closed. **The value is per-run even though
the name is per-chunk:** a sweep shares one branch, so by chunk N+1 the worktree's `HEAD` is the
branch tip carrying chunk N's round commits, and recording that would write a branch-only SHA into
the ledger. **The main tree's own `HEAD` is not safe either** — it is whatever branch the developer
is sitting on, frequently not the default branch, and a run launched from a feature branch later
squash-merged records a SHA with no path to the default branch at all. The merge-base is reachable
from the default branch **by construction**, the one property the ledger needs.

The cost is that a run launched from a feature branch records a base older than the tree it
reviewed, so the chunk re-reads stale by that branch's own commits — the same direction of error as
merge ledger inheritance (§2), costing one review and hiding none. The run says so in one line when
`chunk_base != HEAD`.

The worktree is what makes per-round revert safe. A fresh worktree at that starting tree is **clean
by construction**, so `git reset --hard` plus a scoped `git clean` can never reach the
developer's main tree. **Once round 1 begins the main tree is untouched**, stays usable
throughout, and an abandoned or crashed run leaves no residue in it.

Kickoff is the deliberate exception, and it is bounded to the two path-scoped main-tree writes §2
enumerates — which is also why a dirty main tree at kickoff is tolerated there.

**`setup` and the baseline verify run once, before round 1** — not per round. **`setup` runs
whenever the charter declares one, independently of `verify`:** a `verify: none` chunk can still
need `npm install` before a fixer's edits mean anything, and conditioning setup on verify would
leave that chunk reviewed in a half-built tree. If a `verify` command is also declared, the
baseline verify runs after `setup`. **This is the moment that binds the chunk's gate mode** (see
the F-verify table below), for the whole chunk, and it is not re-evaluated afterwards. Nothing
earlier binds it: a sweep's run-start baseline matrix only *projects* it (§ Confirmation).

In a sweep that matrix has already run every participating chunk's `setup` and `verify` against
the untouched starting tree, in this same worktree. At a chunk's turn its **`setup` is not re-run** —
the matrix's run stands, so no charter is required to declare an idempotent `setup` — but its
**baseline `verify` is**, because the tree now carries earlier chunks' commits and comparing the
two results is exactly how a cross-chunk regression is detected.

### Round mechanics

**Step A — unchanged** except that the predecessor it hands the two reviewers is the charter
rather than a spec, plan, or diff base.

**Step B — judgment unchanged; its pause becomes a report line, and it gains one pre-check.** (The
pre-check is the `rejected_fixes[]` consult under step F's two-strikes rule below; everything in
this paragraph is about the pause.) The three verdicts, the
override-retires-a-deferred-ID rule and everything else about judging findings are untouched; step
B is what produces the verdicts that feed `unresolved[]`. What changes is the **high-escalation-rate
pause embedded in it** — fired in step B after judgment and restated after the inventory pass, and
**both occurrences** are edited. Instead of pausing to offer three options it writes a calibration
warning into the report ("round 2 escalated 8 of 11 findings — reviewer calibration may be off")
and continues, which is option (c) of the three.

**Step C — unchanged except for cross-file findings.** The chunk-stage location form (§3) needs a
match rule, since "overlapping line range" is undefined when a finding names four files:

- Two code findings match on location if their **primary anchors** are the same file with
  overlapping line ranges — the existing rule, unchanged — **or** if their full path sets
  (`{file} ∪ also`) intersect in **more than one** path. Requiring two shared paths keeps every
  finding that happens to mention a widely-touched file from collapsing into one.
- Merged location = the union of the path sets; the primary anchor comes from the finding whose ID
  survives (the older one, per the existing rule). Severity adjacency, list independence and the
  fix-list-vs-disagreement-list match keys are unchanged.

**Step D — no pause, ever.** Escalated findings are neither fixed nor dropped. They accumulate
into an `unresolved[]` list carried to the final report. Acting on uncertainty while the
developer is away is wrong; discarding the information is also wrong; deferring it costs nothing.

**`unresolved[]` is a mixed list, and every entry carries a `reason`.** Step D is not its only
producer: step F routes path-scope refusals into it, and the rejected-fix rule routes
twice-reverted findings. Those are different populations with different available fields and
different merge behavior, so the entry shape discriminates:

| `reason` | produced by | fields it must carry | cross-round merge |
|---|---|---|---|
| `escalated` | step D | claim, why the orchestrator could not verify it, recommendation, the rounds it fired in | **yes** — the rule below |
| `out-of-scope-path` | step F | claim, the offending path(s), the chunk that owns each | **yes** — keyed on offending path set + claim similarity, never on finding ID |
| `read-only-path` | step F | claim, the offending path(s), why the path is read-only (§2) | same |
| `two-strikes` | the rejected-fix rule (step F) | claim, the location/path set the exclusion keys on, both `rejected_fixes[]` records | terminal, and never retired — but **matched** on location + claim similarity each round, to absorb the re-emitted finding and keep it out of `fix_list` |

§9 item 4's field list is the `escalated` row specifically; the other three carry the fields named
here instead.

**Path refusals cannot be deduped on finding ID, so they are deduped on path set plus claim.** A
refusal returns in `refused_out_of_scope`, distinct from `deferred`, and never reaches
`deferred_findings` — so it leaves the loop's state entirely, and next round both reviewers re-flag
the issue as fresh findings with fresh IDs (`a-r3-1` ≠ `a-r2-4`). An ID-keyed dedup can therefore
never fire, and one refusal would yield one report entry per remaining round, in the list §9 calls
the only things the developer must act on manually. The key is instead the **offending path set plus
claim similarity**, and the surviving entry carries the rounds it fired in, as an `escalated` entry
does. That is a dedup key only, not the `escalated` merge below — a refusal has no uncertainty or
recommendation to merge.

**Escalated entries are merged across rounds, not appended blindly.** An escalated finding is never
passed to the fixer, so the issue is still there next round and both reviewers will re-flag it —
re-escalation is the expected case, not an anomaly, and must not produce three report lines for one
issue. They merge under step C's **disagreement-list** rules (location match plus severity
adjacency, on `claim` similarity), retain the older ID, and carry the rounds they fired in as
`[escalated r2, r3]`.

**An `escalated` entry is retired when a later round settles it** — scoped to that `reason` and no
other. A later step B **Accept** or **Override** matching one under that same merge rule removes it
from the list, the direct analogue of the base loop's "an Override verdict on a deferred finding
retires its ID". A `two-strikes` entry is never retired this way; a path refusal is deduped, not
retired. An Accept the gate keeps is noted `[escalated r2, resolved r3]`; an Override retires it
silently. Without this, an issue escalated in r1 and fixed in r2 still lands in §9 item 4 — sending
the developer to redo work the run already did.

**The inventory pass does not ask either.** `burndown-reviews` has a **third** blocking prompt the
two above do not cover: its non-empty-residual termination surfaces "**N rounds didn't converge**.
Accept as-is, run more rounds, or fix manually?" At `chunk_rounds: 3` that is the *likely* outcome,
and in a sweep it would block between every pair of chunks. At `stage=chunk` it is **not asked**:
the residual goes into the report beside `unresolved[]` under a heading naming the actual round
count, and the run terminates. The developer decides afterwards with the report in hand — the same
decision at a better time. Consequently the **"Run more rounds" voice tunable is unavailable**
here: it answers a prompt no longer asked, and running more rounds means invoking the skill again
against the now-improved code, which is cheap by design and strictly better than extending a stale
loop.

**Those three are the whole of `burndown-reviews`' blocking surface, and converting all three to
report lines is what makes the run genuinely walk-away.** Nothing else in the loop asks; the
remaining prompts belong to setup and fire at kickoff (§3).

**Step E — early-clean check, amended.** An empty `fix_list` no longer returns from the loop. At `stage=chunk` it **breaks out of the burn rounds into the inventory pass**, and the whole closing
sequence still runs (§ Termination and finishing). The chunk-stage loop therefore has **one
non-abort exit path**, which is what makes §8's "+2 inventory +1 advisor" correct for every
non-aborted chunk and what stops an early-clean chunk from silently skipping its ledger line and
staying stale forever. The second exit is an abort — the fixer's fatal abort, or F-bis's
two-consecutive-reverts abort.

Because step E no longer returns, it has no label to correct. The return label is set at the one
surviving exit instead — see § Termination and finishing.

**Step F — the fixer, path-scoped.** It may edit, create or delete only files matching
`fixer_writable_paths` (§2: `chunk_paths` minus the read-only set). A finding requiring a path
outside that set is **refused, not applied**, and returned in `refused_out_of_scope` — a field kept
distinct from `deferred`, which contractually means an intra-round conflict, because the
orchestrator cannot route what it cannot tell apart. It surfaces the refusal in `unresolved[]` under
`out-of-scope-path` (naming the chunk that owns the file) or `read-only-path`. Cross-file findings
are refused atomically (see the fixer edits below).

This is part of what the partition requirement (§2) buys: because no two chunks' **globs** can match
a common path, two chunk reviews can never contend for the same *file*. See the sweep section for
the limits of that guarantee.

**A fix the gate rejected is not silently re-attempted.** A reverted round's findings carry forward
as deferred and both reviewers re-emit them against the restored tree; without a record the fixer
would receive them next round with no idea its previous attempt was rejected, free to re-apply the
identical edit. The orchestrator therefore keeps a `rejected_fixes[]` record — finding ID, round,
applied fix, and the gate's evidence (failing verify output, or the verify dispatch's reasoning).

- **First rejection** — the finding stays in the next round's `fix_list`, its record travelling with
  it as an explicit constraint: a different approach is required.
- **Second rejection** — it leaves `fix_list` for `unresolved[]` under `two-strikes`, with both
  records attached; two failed approaches is enough signal that the call needs a human. It is then
  permanently excluded, for the rest of the chunk, from `fix_list` and from the reverted-round
  injection into `deferred_findings` — that injection is otherwise unconditional, so without the
  exclusion this very revert would re-inject it, step B would re-judge it, and an Accept would hand
  the fixer a third attempt at the one finding the run decided needs a human.

**The two-strikes exclusion is keyed the way path refusals are — location/path set plus claim
similarity, never on finding ID.** The paragraph above on refusal dedup establishes why: a finding
that leaves the loop's state is re-emitted next round by both reviewers as *fresh* findings with
fresh IDs (`a-r4-2` ≠ `a-r2-4`), and there is no deferred entry left to merge the older ID onto. An
ID-keyed exclusion could therefore never fire against the finding it was written to exclude — the
issue would return under a new ID, be Accepted in step B, enter `fix_list`, and collect exactly the
third attempt the rule exists to prevent. Concretely: each `rejected_fixes[]` record carries the
finding's location and claim alongside its ID; the reverted-round injection skips any finding
matching a `two-strikes` entry under that key; and **step B consults `rejected_fixes[]` before it
verdicts** — a fresh finding matching a `two-strikes` entry is routed straight to `unresolved[]`,
merged onto the existing entry, whatever verdict it would otherwise have earned.

**Attribution is round-level, by design.** F-verify gates a *round*, not a finding — one command or
one dispatch covering everything the fixer applied — so a revert cannot say which of the round's
fixes caused the regression, and every finding the round applied accrues a strike. A round bundling
four findings and reverted twice therefore excludes all four, including any that were innocent.
Per-finding attribution would need a gate evaluation per applied finding, multiplying the gate cost
by the round's fix count and undoing this design's whole latency premise. The accepted consequence
is a false-positive exclusion rate that rises with round size — it costs report entries the
developer must judge, never a bad edit, and it is listed under Open risks.

**Step F-verify (new) — the safety gate.** Gate mode is fixed once at the preconditions; the gate
itself runs after each fixer dispatch:

| charter state | when evaluated | gate |
|---|---|---|
| `verify` declared, baseline green | mode bound at preconditions | **per round:** run the command. Green-before → red-after means the round regressed. Revert it. |
| `verify: none` | mode bound at preconditions | **per round:** one extra `burndown-reviewer` dispatch in **verify mode**, given the charter, the applied `fix_list` and the round's diff, answering one question: did these edits do what the findings asked without violating a stated invariant? "Regressed" → revert. |
| `verify` declared, baseline **red** | **once**, at preconditions | a failing suite cannot function as a gate. Report prominently and fall back to the verify dispatch for the whole run, rather than reporting a false red every round. |
| `setup` declared and it **fails** | **once**, at preconditions | same fallback. A fresh worktree lacks `node_modules`, `.env` and build artifacts; a setup failure is an environment problem, not a code one, and must not be reported as one. |

The bottom two rows are **precondition outcomes, evaluated once**. They select the gate mode; they
are not re-run after each fixer dispatch. A chunk that degrades this way costs the gateless
per-round price (4 dispatches) for the whole run — *above* its gated projection, not below it
(see § Confirmation).

**The verify dispatch runs on the `reviewer-a` role**, as a `burndown-reviewer` in verify mode. The
choice is **fixed and arbitrary**: the mechanism keys on the role *name*, not on configured
strength, so this is no claim that the guard is the stronger model. At shipped defaults `reviewer-a`
is `opus`, but a developer who swaps the pair puts the weaker model on the only thing standing
between an unattended fixer and their branch, and nothing notices. That is **disclosed at run-start
config resolution**, beside the collapsed-pair warning: `the gateless chunk-review gate dispatches
on reviewer-a (<model>)`. Disclosure rather than a rule, because pinning the gate to the stronger
model would require ranking model slugs, which §7 declines to do; reusing an existing role is also
what keeps §7's "no new model roles" true. That `reviewer-a` also produced findings this round is
not self-review: every dispatch is stateless, and this one gets the charter, the fix list and the
diff, not its own earlier output.

A reverted round is **not fatal**. Its findings carry forward as deferred and the loop continues
to the next round, subject to the two-strikes rule above and the consecutive-revert bound below.

Commit and revert are part of this step. Each accepted round commits on the branch
(`chunk-review(<name>) r{N}: …`). A rejected round is `git reset --hard HEAD` plus a `git clean`
scoped to the chunk globs — safe because of the worktree isolation and the per-round commits.

**Step F-bis — the hash domain, and why reverted rounds are excluded.**

The chunk-stage **hash domain** is the impl-stage rule with the chunk's globs in place of the
diff's paths: the concatenated full contents of every file matching `chunk_paths`, sorted by path,
with any deleted file's contents treated as empty bytes so a deletion registers as a real change.

**Two hashes are taken, at different moments, and conflating them breaks the loop.** Step F has a
legitimacy hash of its own — the before/after check whose "unchanged content + empty deferred list
+ non-empty `fix_list`" branch retries once and then aborts fatally. That hash is taken **in the
worktree immediately after the fixer dispatch returns, and *before* the F-verify gate runs**, so it
sees the fixer's edits. Taken after the gate instead, a reverted round would present a
byte-identical tree with an empty deferred list — the fixer applied everything, so it deferred
nothing — and *every* revert would trip the fatal abort, contradicting "a reverted round is not
fatal" and leaving the two-consecutive-reverts rule below unreachable. **F-bis-2's non-progress
hash is the one taken after the gate has resolved**, and on a reverted round it is not taken at all
(below).

**`chunk_paths` is fixed for the run and is not extended in-loop** — the one place this stage
departs from impl, where `created_paths` extends `diff_paths`. `chunk_paths` is the charter's
approved glob set, so a file the fixer creates either already matches one of those globs, entering
the hash domain on the next hash with no extension needed because the domain is glob-defined rather
than enumerated, or it lies outside the chunk, **which the fixer edits below forbid outright at
this stage**. (That prohibition has to be written: the shipped fixer explicitly permits creating
files outside `diff_paths`, and passes no path scope at all outside impl.)

**`created_paths` and `deleted_paths` are therefore redefined here** as the fixer's **in-scope**
creations and deletions inside `fixer_writable_paths` — not the shipped impl-only sense, literally
"new file paths you created *outside* the input `diff_paths`", which is now forbidden. Left at the
impl definition, `created_paths` would be empty by construction while step F permits creations, and
`deleted_paths` would report nothing actionable. The impl-stage new-files exemption from the
unchanged-content failure check is consequently **inert at `stage=chunk`**: the glob-defined hash
domain already registers a creation on the next hash and a deletion as empty bytes, leaving nothing
for the exemption to rescue. By the same token **F-bis-1's `diff_paths` maintenance is inert here
in both directions** — the shipped step extends `diff_paths` from `created_paths` *and removes*
entries named in `deleted_paths`, and neither operation is defined against a glob set; the removal
would additionally contradict the hash domain's rule that a deleted file counts as empty bytes.
Both lists are carried at `stage=chunk` for the trajectory record only.

**A reverted round runs neither F-bis-1 nor F-bis-2**, for two different reasons.

F-bis-2 is skipped because a revert restores the exact pre-round tree: the hash is unchanged *by
construction* and the deferred set carries forward intact, so two consecutive reverts would trip
the non-progress short-circuit and break the loop, directly contradicting "a reverted round is not
fatal". The short-circuit is therefore evaluated **only on rounds the gate accepted**; a reverted
round is progress-neutral and leaves `prev_artifact_hash` and `prev_deferred_id_set` where they
were.

F-bis-1 is skipped because it **replaces** `deferred_findings` with `fixer_result.deferred` — and a
reverted round's findings were *applied*, not deferred, so they are absent from that list and the
step would delete them outright, leaving "a reverted round's findings carry forward as deferred"
with no mechanism at all. Instead, on a revert `deferred_findings` keeps its **pre-round value** and
the orchestrator **injects the reverted round's applied finding IDs into it**, each carrying its
`rejected_fixes[]` record (subject to the two-strikes exclusion above). That injection *is* the
carry-forward.

Reverted rounds get their own termination rule instead: **two consecutive reverted rounds abort the
chunk**, reason `gate rejected 2 consecutive rounds`, flowing into the abort disposition below.
Progress the gate keeps refusing is not progress, and the short-circuit's job — noticing a loop that
has stopped getting anywhere — still gets done, by a rule that can distinguish the two cases.

### Agent-definition edits

§1 and §6 name the *skill*-file edits this design needs; the two agent definitions
`burndown-reviews` dispatches need the same treatment and get it here. Neither has any notion of a
chunk stage today — both declare `stage` as the closed enum `spec | plan | impl` — so passing
`stage=chunk` is undefined behavior in both, and neither is a place to leave that undefined: one
emits the findings, the other edits the developer's branch unattended.

**`agents/burndown-reviewer.md`** — five edits:

- **Admit `chunk` in § Inputs' `stage` enum.** Closed today, so an unlisted stage is undefined at
  § Per-stage focus and at the location rules.
- **Document the chunk predecessor shape**: the charter, then the files matching `chunk_paths`.
  None of the three documented shapes carries a charter. It is deliberately a **subset** of the
  skill-level predecessor — `fixer_writable_paths` is withheld, because a reviewer that knows what
  the fixer may edit starts pre-filtering its own findings, and scope is step F's job.
- **Add a chunk row to § Per-stage focus carrying the anchoring branch** — §3's four anchors and the
  rule that a finding tied to none must not be returned. This is the anti-slop guard, and it can
  only live in the agent that emits findings.
- **Add the cross-file location form** (§3) to § Location specifier rules. `<path>:L<start>-L<end>`
  cannot express "these four files disagree", the anchor this design exists for.
- **Add a verify mode, selected by a new § Inputs field `mode` — `review | verify`, defaulting to
  `review` when absent.** Both the per-round review dispatch and the gate dispatch pass
  `stage=chunk`, so stage alone cannot tell the agent which mode it is in, and an unset default
  keeps every existing dispatch site unchanged. In verify mode, given the charter, the applied
  `fix_list` and the round's diff, it returns one `ok`/`regressed` verdict line plus brief evidence
  and **nothing else**. The agent's only output shapes today are finding blocks or the literal
  `No findings.`, so "regressed" has no wire form and §4's gate has nothing to read; and two output
  shapes in one agent is how a gate ends up parsing a finding list as a pass.

If a verify dispatch returns findings instead of a verdict line anyway, the orchestrator treats it
as a **malformed gate result**: retry once, under the existing reviewer-crash retry rule (which
does not consume a round slot); on a second malformed return, **revert the round** with
`gate result unparseable` as the revert evidence. Reverting is the conservative branch — the gate
exists because nothing else is watching, and a gate that cannot answer is not a pass.

**`agents/burndown-fixer.md`** — five edits:

- **Admit `chunk` in § Inputs' `stage` enum.** Same closed-enum problem.
- **Pass `fixer_writable_paths` at `stage=chunk` and scope every edit, creation and deletion to
  it.** The path list is passed **at impl only** today, so a chunk-stage fixer would arrive with no
  path scoping at all — an unattended agent with the whole worktree in reach.
- **Replace the impl-stage carve-out with a hard prohibition here**: no path outside
  `fixer_writable_paths`, *including by creating one*. At impl the carve-out is right; at chunk it
  punches a hole through the partition, since a created file outside the chunk's globs belongs to
  another charter or to nobody. The guarantee §4 leans on does not exist until this lands. Redefine
  `created_paths` / `deleted_paths` as in-scope, per F-bis above.
- **Add the return field `refused_out_of_scope`** — refused IDs with their offending paths, kept
  distinct from `deferred` for the reason step F gives. Refusal is **atomic across a cross-file
  finding**: any path in `{file} ∪ also` outside the writable set refuses the whole finding, because
  a partial fix to an incoherence generally makes it worse.
- **Add the rejected-fix constraint**: a finding arriving with a `rejected_fixes[]` record must not
  be fixed the recorded way again — a different approach, or refusal. Without it the fixer re-applies
  the identical edit the gate just reverted and burns the round budget on one bad fix.

### Termination and finishing

The inventory pass at round `chunk_rounds + 1` is mechanically unchanged **except** in two
respects. Its non-convergence prompt becomes a report line (step D above), and **it sets the run's
return label**, from a set that covers every non-abort outcome and maps onto the three states §5's
ledger line can write:

| residual | `unresolved[]` | label | ledger state |
|---|---|---|---|
| empty | empty | `clean` | `converged r{N}` |
| empty | non-empty | `clean-with-unresolved` | `converged r{N}` |
| non-empty | either | `did-not-converge ({n} residual)` | `did not converge in {N} rounds` |

A pass that leaves eight findings nobody judged is not clean — exactly the false-confidence outcome
the report exists to prevent — and a non-empty residual previously had no label at all, though the
ledger has a state for it. **`converged r{N}` names the burn round at which `fix_list` was first
empty**, the round that broke out under step E, not the inventory round; `did not converge in {N}
rounds` takes `chunk_rounds` for its `{N}`. An abort takes none of these: it returns
`aborted: <reason>`, per the disposition table below. Since step E's early return is abolished,
this inventory pass is the run's only non-abort exit, so it is the only place any of these labels
can be set. **`burndown-reviews`' chunk stage ends there** and returns to `chunk-reviews`.

Everything after it belongs to the parent: the advisor pass (§6), the ledger line and `INDEX.md`
row (§5), and the commit carrying them. The split is not cosmetic — in the existing architecture
parents, never `burndown-reviews`, invoke `product-advisor`, and no burndown stage writes a durable
record of its own run; either inside the loop would be a deeper divergence than any in §1's list.

**Every non-aborted chunk gets the whole closing sequence** — inventory pass, advisor pass, ledger
line, `INDEX.md` row — whether it converged, exhausted its rounds or exited early-clean. An abort
takes the disposition table below instead.

The developer returns to a branch with N round commits, merged by a normal
`spandapowers:finishing-a-development-branch` call. The branch exists for revert mechanics, not to
force a diff review — the gate is what earns the option to merge without reading it — but the
option to look is free.

### The `--stale` sweep

#### What "stale" means, and the sort key

**Stale is a predicate, not a judgement call.** A chunk is stale iff

```
git log --oneline --invert-grep --grep='^chunk-review(' <last-reviewed-sha>..HEAD -- <globs>
```

returns **at least one commit**. **That pattern relies on `--grep`'s default basic-regex
semantics**, where the unescaped `(` in `^chunk-review(` is a literal character. Adding `-E` or
`-P` turns it into a group opener and git **fails loudly** —
`fatal: command line, '^chunk-review(': parentheses not balanced` (verified on git 2.50.1) — so
either flag requires re-escaping to `^chunk-review\(` first. The loud failure is the safe
behavior and is why the default form is stated rather than defended: the dangerous version of
this bug would be a filter that silently matched nothing, quietly marking every reviewed chunk
stale forever. There is no threshold. A threshold would need its own config key,
would have to be justified against ten different chunk sizes, and would hide exactly the chunks
that changed a little and broke a lot; the sweep already has a dispatch-count confirmation to
control its size.

**The `--invert-grep` exclusion is what lets a sweep converge, and it is not optional.** The ledger
records `chunk_base` — the state *before* the review — while the merge that delivers the ledger line
also delivers that chunk's round commits, which post-date `chunk_base` and by construction touch
`chunk_paths`, the only place the fixer may edit. Without the exclusion **every reviewed chunk
re-reads stale the instant its branch merges**, on every run including one launched from the default
branch, and a second sweep re-reviews all ten chunks at full cost to find nothing changed. Recording
a post-merge state instead is unavailable: the ledger is written on the branch, before any merge
commit exists (§5). Filtering on this design's own commit-message scope — reserved for exactly this
(§1) — is therefore the fix, and it is safe because chunks cannot contend for files, so a
`chunk-review(` commit reachable through *another* chunk's globs cannot exist. The one residue is a
**squash merge**, which rewrites those commits under a developer-authored subject the filter will
not match: that chunk re-reads stale and costs one extra review, the same direction of error as
merge ledger inheritance (§2).

A chunk with **no `## Review history` entries has never been reviewed**, is maximally stale, and
sorts first — ahead of every chunk with a SHA, regardless of counts.

**Sort key: descending commit count** from that same `git log`, ties breaking on the older
last-reviewed date. That count is the number `INDEX.md` prints, so the sweep's order is visibly the
ordering the developer just read; ordering by calendar days would put a quiet chunk ahead of a
churning one, and by lines changed would rank a bulk rename above a subtle rewrite.

#### One worktree, one branch

A sweep uses **one worktree and one branch for the whole run**, reviewing chunks sequentially in
staleness order. It does not create a worktree per chunk: chunks cannot contend for the same file
(below), and one branch means one merge decision instead of ten. Each chunk's rounds commit under
its own `chunk-review(<name>) r{N}` messages, so a single bad chunk's commits can be dropped without
discarding the sweep.

#### Chunks cannot contend for files; they are still coupled

The partition guarantee plus the fixer's path scoping means sequential chunks cannot contend **at
the file level** — no two chunks can ever edit the same file, so nothing in a sweep can produce a
merge conflict or a lost edit. That is the whole of what the guarantee buys.

**It does not make chunks behaviorally independent.** A fix in chunk A can break chunk B's verify
command, and B's baseline runs against a tree already carrying A's commits — so an A-caused
regression either surfaces inside B's rounds and is attributed to B's fixer, or is already red when
B starts and is normalized into B's baseline as pre-existing, silently degrading B's gate. Both
failure modes point at the wrong chunk.

The posture is **detect, not prevent**, and the detection is free:

- **At sweep start, before any chunk runs**, run every participating chunk's `setup` and `verify`
  against the untouched starting tree and record the results as the run's **baseline matrix**. This
  costs zero dispatches — verify commands are shell, not subagents.
- When chunk B's pre-round baseline is red but its run-start baseline was green, that is a
  cross-chunk regression by construction. B's gate still degrades to the verify dispatch — a red
  baseline cannot detect a new red whatever caused it — but the report attributes the red to an
  earlier chunk and names the chunks that committed in between, rather than recording it as B's own
  pre-existing failure. "Chunk A broke chunk B's suite" and "chunk B has a broken suite" are
  different bugs with different owners.
- Per-chunk commit scoping remains the remedy: drop chunk A's commits and re-run B.

This is an accepted exposure rather than a solved problem, and it is listed under Open risks.

#### Aborts

**A chunk that aborts does not stop the sweep.** Its disposition is fully specified:

| aftermath | disposition |
|---|---|
| already-accepted round commits | **stay on the branch.** They passed the gate, and discarding verified work because a later round failed is strictly worse. The report names the chunk's last accepted round SHA, so dropping it stays a one-command operation. |
| the inventory pass | **runs**, as `burndown-reviews` does even on a fatal abort — the developer gets a current-state finding list alongside the abort error, the most useful thing an aborted chunk can produce. |
| the advisor pass | **skipped.** The advisor reads a converged chunk; over a half-fixed one it produces ideas derived from a state that will not exist. Recorded in the run-close "passes skipped and why" line. |
| `unresolved[]` and the abort error | **both reach the report**, under the chunk's own section, labelled `aborted`. |
| the ledger line and `INDEX.md` row | **not written**, leaving the chunk correctly stale. |

The sweep then proceeds to the next chunk. The report names every aborted chunk.

#### Confirmation

**The baseline matrix runs first; the confirmation is computed from it.** The matrix costs zero
dispatches and **projects** each chunk's gate mode, which is what lets the projection split chunks
by their likely gated/gateless mode rather than by an assumption — and that split is its whole
content. It only projects: a chunk's gate mode is **bound** at that chunk's own turn, by its own
`setup` and baseline `verify` (§ Preconditions). A sweep then **reports its projected dispatch
count** — chunks × per-chunk cost, split by gated and gateless — and gets confirmation, at kickoff,
before the developer walks away. This is the one place the spend is large enough that a surprise
would be unacceptable.

**The confirmation presents the ordered, costed list — not a single total.** Because the matrix has
already projected every chunk's gate mode, the run can show each stale chunk in sweep order with its
own projected cost and a running total, rather than one aggregate number to accept or decline. That
is a better prompt whether or not a bound was passed: it lets the developer see where the cost
actually sits, and it makes "take the first three" a visible option at the moment of the decision
instead of something they must have known to ask for on the command line.

An explicit `--stale <N>` or `--max-dispatches <D>` truncates the list **before** the confirmation,
so the developer confirms the bounded cost, not the full one. The bound never silently drops
chunks: the confirmation names how many stale chunks were excluded by it, and excluded chunks keep
their existing ledger state — they were not reviewed, so nothing about them changes, and they
remain stale for the next sweep.

The projection is a **ceiling rather than a forecast**, on two grounds that both point downward:
early convergence exits before the round cap, and an aborted chunk stops paying. One thing can push
a chunk *above* its line — a cross-chunk regression binding a later chunk's gate as gateless where
the matrix projected gated, costing one extra dispatch per remaining round. Rare, bounded, and named
in the report when it happens; it is why the ceiling is near-certain rather than absolute.

---

## 5. The review-debt ledger

Each review appends one line to its charter's `## Review history`:

```
- <date> · base <chunk_base> · <converged r{N} | did not converge in {N} rounds | aborted: <reason>> · {n} unresolved
```

and rewrites that chunk's row in `INDEX.md` in the same commit, so the index's last-reviewed SHA
never lags the charter it derives from. Those five fields are the whole ledger; everything
downstream — the zero-dispatch print, the staleness predicate, the `--stale` sort key — derives from
the SHA and is defined in §4, which this section does not restate.

`chunk_base` is the run's base commit, identical for every chunk in a sweep. §4 defines it as a
merge-base with the default branch, says why the main tree's `HEAD` is not safe to record, and
defines the staleness predicate that reads it — including why that predicate must exclude the
review's own round commits.

**The ledger line is written in the worktree, on the branch.** Merge the branch and the ledger lands
with it; discard the branch and it does not — so a discarded review correctly leaves the chunk
stale. Review debt is marked paid only if the work actually landed. The `INDEX.md` row travels with
it for the same reason. Both writes and their commit are owned by `chunk-reviews`, not by
`burndown-reviews` (§4 § Termination and finishing), and share a commit with the advisor's backlog
append (§6).

### Unresolved findings are persisted, not only printed

`{n} unresolved` in the ledger line is a count. The findings behind it are written to
`docs/superpowers/chunks/<name>.unresolved.md`, **committed on the branch in the same commit as the
ledger line**, and rewritten in full on each review of that chunk (the file is a current-state
record, not an append log — a finding fixed by a later review should stop appearing).

Each entry carries the same fields §9 item 4 reports: the `reason` discriminator, the claim, and —
for `reason: escalated` — the orchestrator's uncertainty, its recommendation, and the rounds it was
escalated in. A review that ends with nothing unresolved **deletes** the file if it exists, so the
file's presence is itself the signal.

This exists because without it the ledger actively misleads. §9 names `unresolved[]` and the
residual as the only things the developer must act on manually, and the run then delivers both as
terminal output in a session the developer was — by design — not watching. Everything else durable
this run produces is committed: the fixes, the ledger line, the `INDEX.md` row, the advisor's
backlog append. The one category that needs a human was the one category that evaporated with the
scrollback. Worse, a chunk that leaves eight escalated findings still writes `converged r2` and
drops off the stale list, so the debt system reports that subsystem as paid up while the debt sits
in a transcript nobody kept. A per-chunk file makes "what did the last review leave undone?"
answerable months later, and it is what lets the zero-dispatch print surface a chunk carrying old
unresolved debt alongside its commit drift.

**Deliberately not in scope here:** routing these into the product backlog's triage/promote
lifecycle. Reviewer-origin defects and advisor-origin product ideas plausibly want distinct
lifecycles rather than one list, and that is a design question of its own. Persisting on the branch
is the prerequisite either way, and is the part that makes the ledger honest.

---

## 6. Advisor pass

After the inventory pass, `product-advisor` runs at **deep** depth scoped to the chunk:

- `stage=chunk`, `artifact_path=<worktree root>`
- `diff_scope = { diff_paths: chunk_paths }` — **no `diff_base`.** Like `standalone`, the chunk
  advisor reads the whole current contents of those paths, not a change set. Passing `chunk_base`
  would restrict it to `chunk_base..HEAD` — which, launched from the default branch, is only the
  review's own fixes: a handful of small edits rather than the subsystem, and a strictly worse
  input than `standalone` already gets. That is precisely the diff-blindness the Problem section
  says chunk reviews exist to remove.
- `charter_path` — absolute, worktree-rooted, per §4
- `backlog_path=<worktree root>/docs/superpowers/product-backlog.md` — **absolute and
  worktree-rooted, not repo-relative.** A relative path resolves against the orchestrator's cwd,
  which is the main tree: the advisor's append and the commit carrying it (§5) would land there
  instead of on the branch, violating "once round 1 begins the main tree is untouched" and dropping
  the append from the merge entirely.
- `origin_ref = <name>` — **bare**, no kind word and no quotes
- `resolved_config`

It runs for every non-aborted chunk, including one that exited early-clean; an aborted chunk skips
it, per §4's abort disposition table.

It is **digest-only with no gate** — it appends `open` ideas to the backlog and prints a digest,
exactly as at SDD's impl stage, which is what keeps it walk-away safe. No new decision surface is
introduced: those ideas resurface at a later spec or plan gate when the advisor judges them relevant
to that artifact, or unconditionally via the standalone sweep.

That is a weaker guarantee than "decided at the next gate", and stated weakly on purpose: an
`undecided` item is prompt-eligible only if the agent resurfaced it *that run* as relevant, and a
gate prompts at most four items — so a chunk-origin idea with no bearing on the next feature may sit
a long time. `/spandapowers:product-advisor triage` is the unconditional path, and the digest should
say so rather than implying the next gate will handle it.

The backlog append commits on the branch and travels with the merge, consistent with the ledger. As
established in §1, `stage=chunk` bypasses `advisor.stages` for the reason it bypasses
`burndown.stages`.

### Extend `product-advisor`, do not fork it

Same posture as §1's treatment of `burndown-reviews`, and the same obligation to name the edits.
`stage=chunk` is **not** currently a value that skill accepts, and several of its stated contracts
would be violated by passing one.

**`skills/product-advisor/SKILL.md`** — eleven edits:

- **Admit `chunk` in § Inputs' `stage` enum.** Closed today, so an unlisted stage is undefined at
  four sites — the gate, step 3's dispatch, step 5's stamp and step 6's surface. Four of the bullets
  below are those four.
- **Extend § Inputs' `artifact_path` line**, which reads "at `impl` and `standalone` **always the
  repo root**", to cover chunk, where it is the **worktree root**. The identical sentence is named
  as an edit to `agents/product-advisor.md` below; left unamended here the skill's own contract
  contradicts what this design passes.
- **Give § Inputs' `origin_ref` bullet a chunk entry.** It enumerates the spec, plan and impl
  senses with a `standalone` default, so the bare chunk name has no declared meaning even though
  step 5's `{kind}` mapping is edited below.
- **Extend step 3's prompt-composition line** — today "(and at impl `diff_scope`; standalone passes
  none)" — to pass `diff_scope` **and `charter_path`** at chunk. That line is the only place
  `charter_path` can actually reach the agent, so without this edit the agent input line added
  further down never receives anything.
- **Correct § Inputs' and § Configuration's "the three checkpoint-driven stages" prose.** Both
  sections use that phrase for how the skill receives `resolved_config` from a parent, and both
  become factually wrong the moment chunk is admitted: chunk is a fourth parent-driven stage. The
  distinction those sentences exist to draw is against `standalone`'s self-resolution, not a count,
  so they should say so.
- **Extend `diff_scope` to chunk as a path scope with no diff base, and add `charter_path`.** Reuse
  over invention: the field is `diff_scope`, not `chunk_scope`, and its `diff_paths` half is exactly
  what a chunk needs. Its `diff_base` half is **not** — a chunk advisor reads whole files, as
  `standalone` already does. Only the charter has no carrier at all.
- **Map `stage=chunk` to `depth="deep"` in step 3.** That mapping is declared "the single source of
  truth; parents never pass `depth`", so this design cannot assert "runs at deep depth" from outside
  — the row has to exist in the skill.
- **Add `chunk` to step 5's `{kind}` mapping**, so the stamp composes as
  `chunk · {date} · chunk "<name>"`. `origin_ref` is contractually bare, so passing `chunk:<name>`
  would produce a malformed stamp.
- **Extend step 6's surface branch to `impl / chunk`** — print-only digest, no gate, every idea
  logged `open` regardless of `scope-hint`. Its branches are `spec/plan`, `impl` and `standalone`, so
  a chunk run falls through all three; asserting from out here that "chunk behaves like impl" is the
  same outside-assertion the depth edit rejects.
- **Add a `chunk` row to § Parent commit ownership**, naming `chunk-reviews` as committer of the
  backlog append on the branch. Every stage in that table has a named committer; one with none is how
  an uncommitted backlog append reaches `finishing-a-development-branch`.
- **Add `chunk` to the § Stage gate carve-out beside `standalone`** — bypassing both
  `advisor_intent` and `advisor.stages`, for §1's reason. The *other* half of that carve-out does
  **not** apply: `chunk-reviews` passes `resolved_config`, so the advisor must not resolve its own.

**`agents/product-advisor.md` needs six edits**, for the reason §4 gives for the two
burndown agents: the agent states its own closed contracts, so a skill-only change leaves the
dispatched agent reading a stage it does not admit.

- **Admit `chunk` in its § Inputs `stage` enum** — closed at `spec | plan | impl | standalone`.
- **Extend its `artifact_path` line**, which reads "at `impl` and `standalone` **always the repo
  root**", to cover chunk, where it is the **worktree root**. Unamended it contradicts what this
  design passes, and an advisor resolving paths against the main tree reads pre-review code and files
  ideas against work the run just did.
- **Extend its `diff_scope` line**, declared "impl only … the changes made this run", to admit the
  chunk form, whose paths are a read scope rather than a change set.
- **Give `charter_path` an input line** — the skill routes it into the agent prompt, and an input the
  agent's contract does not declare has nowhere to land.
- **Extend § Depth's `deep` line**, today "(impl and standalone)", to name chunk and to say the chunk
  pass reads those paths broadly rather than a diff.
- **Extend § Scope-hint's carve-out** — today "At `impl` and `standalone` there is no fold-in path
  — **do not emit `scope-hint: fold-in` at impl or standalone**" — to read **impl / chunk /
  standalone**. A chunk run has no fold-in path either: it is digest-only with no gate and every
  idea is logged `open`. Unamended, the rule does not name chunk, so a chunk advisor may emit
  `fold-in` — yielding a hint nothing in the run can act on and a backlog entry whose later
  decision prompt offers a fold-in target that never existed.

---

## 7. Configuration

One new key in the `## limits` table:

| key | value | recognized values |
|---|---|---|
| `burndown.chunk_rounds` | `3` | an integer >= 1 |

Default 3, not 7. At 7 a gateless chunk review would be `7×4 + 2 + 1` = **31** dispatches — more
than an impl-stage burndown's 23, undercutting the entire purpose. Reviewers converge on
findings-per-round quickly, and a chunk review is cheap to simply run again. At `stage=chunk` this
key **replaces** `burndown.rounds` wherever the loop reads it; §1 states the resolution rule.

**No new model roles.** Chunk reviews reuse `reviewer-a` (as burndown reviewer #1 *and* as the
gateless verify dispatch, §4), `reviewer-b`, `fixer`, `advisor` and `research-delegate` (discovery)
as configured. `/spandapowers:config` gains `burndown.chunk_rounds` in its merged table, with
provenance, like any other row.

**Its dispatch implication is reported on a separate line, not folded into the per-cycle total.**
That command's projection is defined *per feature cycle*, and chunk reviews run on demand outside
one — there is no chunks-per-cycle multiplier to apply, and inventing one would make the headline
number fiction. Instead it prints a per-chunk-run line beneath the cycle total:

```
a chunk review implies 12 dispatches (gated) / 15 (gateless) at burndown.chunk_rounds: 3
```

A sweep's total is not projected here at all — it depends on the catalog — and is reported by the
sweep's own kickoff confirmation (§4).

### Concrete changes

Same obligation as §1 and §6: the above describes a config surface that does not exist yet.

**`config/spandapowers.md`** — four edits:

- **Add the `burndown.chunk_rounds` row to `## limits`**, with the paragraph beneath it stating the
  `stage=chunk` substitution and the default. That table is the enumerated key set *and* the shipped
  layer beneath the other two; an absent key has no shipped value to fall back to, and inline
  defaulting is forbidden everywhere it would be reached.
- **Add its § Recognized values row.** Every other `## limits` key has one, and the resolver's
  unparseable-row warning can only name a key it knows how to validate.
- **Extend the `research-delegate` row of What each role dispatches** to name the chunk-catalog
  discovery pass. That table is where a developer checks what a model choice buys them, and
  discovery is a second firing site — the only one that is not a research spike (§2).
- **Extend the `reviewer-a` row of the same table** to name the gateless verify gate. Same reason,
  plus a consequence: it is the role whose model guards an unattended fixer, which is why §4 also
  discloses it at resolution time.

No `## models` row is added — that is what "no new model roles" means.

**`commands/config.md`** — two edits. The merged-table row needs none, being enumerated from the
config file, but the per-chunk-run projection is *behavior*, which no edit to the shipped config
file can produce:

- **Extend its "Print the derived consequence" step** with the per-chunk-run line, beneath the cycle
  total and explicitly outside it. That step defines the whole projection — both formulas and the
  exact block to print — so a line it does not name is a line the command will not print.
- **Amend its frontmatter description**, which today promises dispatches "per feature cycle" and
  nothing else, so the command would print a figure its own description disclaims.

---

## 8. Cost

| operation | dispatches |
|---|---|
| Catalog print (`INDEX.md`) | **0** |
| Auto-discovery / re-catalog | 1 |
| One chunk, declared gate, 3 rounds | 3×3 + 2 inventory + 1 advisor = **12** |
| One chunk, gateless (4-dispatch rounds) | 3×4 + 2 + 1 = **15** |
| Full stale sweep, ~8–10 chunks | 8×12 … 10×15 = **96–150** (+1 if re-cataloging first) |
| *(comparison — **burndown dispatches only**)* current impl-stage burndown | 23 |
| *(comparison — **burndown dispatches only**)* current full feature cycle | ~69 |

**The two per-chunk rows price a non-aborted chunk.** The "+2 inventory +1 advisor" tail is
unconditional only on the loop's single non-abort exit path (§4); an aborted chunk still runs its
inventory pass but skips the advisor and usually stops short of its round cap, so it costs less than
its row, never more.

**The two comparison rows count fewer things than the chunk rows.** They are burndown dispatches
only: 3 stages × (7×3 + 2). The chunk rows include their advisor dispatch, while the ~69 excludes
the three per-cycle advisor dispatches *and* every SDD implementer and task-reviewer dispatch — so a
real cycle costs materially more than 69, and the comparison understates how favorable the chunk
rows are. Read them as "burndown machinery, like for like", not as total run cost.

A full sweep is genuinely expensive — comparable to two feature cycles' worth of burndown — but
bounded and predictable rather than open-ended, unattended, and off the critical path.

Being top-level, a run closes with the standard **run-close spend report**: by pass (discovery,
burndown, advisor), rounds actually run versus `burndown.chunk_rounds`, which passes were skipped
and why, and a per-role table restricted to the **two roles this skill dispatches itself,
`research-delegate` and `advisor`.** It does not repeat `reviewer-a`, `reviewer-b` or `fixer` —
those are `burndown-reviews`' own per-role table, per its rule that a run-level report covers the
roles the *parent* dispatches. The verify dispatch lands on `reviewer-a`'s row over there, not here.
No cost figure is computed: the usage block carries no model attribution, so a currency figure could
only be guessed.

---

## 9. Report

On termination the run emits:

1. The **trajectory report** from `burndown-reviews` — its thirteen columns plus the per-role table.
   No column is added; two chunk-stage cell semantics are defined:
   - A **reverted round** keeps its row. `Applied` reads `N (reverted)` — showing either `N` or `0`
     alone is a lie in one direction or the other. `Deferred` shows the pre-round value the round
     retained, since F-bis-1 does not run on a revert (§4). `Dispatches` counts every dispatch the
     round made, including the reverted fixer and the gate: spend is real whether or not the work
     survived.
   - The **verify dispatch gets no row of its own**, folding into `reviewer-a`'s per-role row where
     it genuinely belongs. It is *not* counted in the round's `Findings` / `H` / `M` / `L` / `nit`
     columns — it returns a verdict, not findings (§4) — so it moves only the spend columns.
2. A **reverted-rounds** section: which rounds the gate rejected, on what evidence, and the
   `rejected_fixes[]` record — which findings were re-attempted after a revert and which hit the
   two-strikes rule (§4).
3. The **residual**, if the run did not converge — the findings still flagged at the inventory pass,
   under a heading naming the actual round count. This replaces the non-convergence prompt, which is
   not asked at this stage (§4).
4. The **`unresolved[]` list** — everything the run could not settle, each entry labelled with its
   `reason` and carrying the fields that reason requires, per §4's table, which also governs how
   each is merged or deduped across rounds and which entries a later round retires. This and the
   residual are the only things the developer must act on manually — **and for that reason both are
   also persisted to `docs/superpowers/chunks/<name>.unresolved.md` and committed on the branch
   (§5), not merely printed.** The report is a convenience for a developer who happens to be
   watching; the committed file is what the design actually relies on, since by construction nobody
   was.
5. Any **calibration warning** from the high-escalation-rate check, in place of its pause.
6. For a sweep: the **baseline matrix** and any **cross-chunk regression** it detected, plus every
   **aborted chunk** with its abort reason and last accepted round SHA.
7. The **advisor digest**, or the skipped-and-why note §4's abort table calls for.
8. The **run-close spend report**.

---

## Open risks

- **Charter quality determines finding quality.** The catalog-and-charter approval at kickoff (§2)
  is the control, and of the three kickoff prompts (§3) it is the one that genuinely needs the
  developer's attention rather than a keystroke.
- **The verify-mode dispatch is a model judgment, not a green suite**, so for gateless chunks the
  gate is weaker than for tested ones. A known and accepted weakening; it is non-zero, which is the
  bar it had to clear.
- **Chunks are behaviorally coupled even though they cannot contend for files.** §4's sweep section
  states the two failure modes and the run-start baseline matrix that makes them *detectable*.
  Nothing prevents them, and a regression neither chunk's verify command covers goes unseen
  entirely. The remedy is per-chunk commit scoping: drop the offending chunk's commits and re-run.
- **Two-strikes exclusion is attributed at round granularity.** F-verify gates a round, not a
  finding, so a twice-reverted round excludes every finding it applied — including ones that caused
  no regression, which then reach the developer as `unresolved[]` entries rather than as fixes. §4
  states why per-finding attribution is not affordable. The exposure grows with round size; it
  costs report entries to judge, never a bad edit.
- **A full stale sweep is a large, unattended spend.** Mitigated by the projected-dispatch-count
  confirmation at kickoff (§4), which is a ceiling rather than a forecast — early convergence and
  aborts both mean real spend is usually lower, and the report should say so rather than letting
  the ceiling read as the expected cost.
