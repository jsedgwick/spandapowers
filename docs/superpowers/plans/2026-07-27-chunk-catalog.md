# Chunk Catalog Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use spandapowers:subagent-driven-development (recommended) or spandapowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship the chunk *catalog* — auto-discovery of logical codebase chunks, developer-approved charters, a generated index, and a zero-dispatch staleness print — with no review machinery at all.

**Architecture:** A new top-level skill `spandapowers:chunk-reviews` plus its slash command. This plan implements only the two invocations that need no burndown loop: the bare print (reads charters + `git log`, writes nothing, zero dispatches) and `catalog` (one `Task` dispatch that proposes a whole-repo partition, drafts every charter, and commits on approval). The review invocations are stubbed with an explicit not-yet-implemented notice.

**Tech Stack:** Markdown skill/agent/command files (this plugin has no runtime — skills are instructions the model executes). Verification is a zero-dependency POSIX shell script of structural assertions, plus manual-verification procedures with fixtures, matching `tests/burndown-reviews/` and `tests/product-advisor/`.

---

## Scope

This is **plan 1 of 3** against `docs/superpowers/specs/2026-07-27-post-hoc-chunk-reviews-design.md`. The spec is 1360 lines and decomposes into three independently-shippable pieces; this plan is the first.

**In scope:** §2 entire **except** the gitignore remediation (deferred below, since it exists only to precede a worktree this plan does not cut) — discovery, partition, glob dialect, exclusions, chunk names, catalog files, approval, re-cataloging, splits/merges; §3's charter template and § Generation; §4's staleness predicate and sort key **only** as the print consumes them; §1's invocation grammar, name rule and catalog-lookup rule; §7's `research-delegate` row edit.

**New scope this plan now owns, beyond the spec: the zero-dispatch `catalog --reindex` invocation** (Task 11). The spec writes `INDEX.md` at exactly two moments — catalog approval, which costs a dispatch, and a chunk review, which this build does not have. But charters are plain markdown the developer is invited to own, and every per-chunk figure the print shows is read from them. So the moment a developer hand-edits a charter's `paths:`, the print's consistency check 2 fires on every subsequent run, and without this invocation the only way to clear it is to spend a dispatch re-cataloging the whole repo non-deterministically — risking a different and worse answer for every other chunk. `--reindex` regenerates `INDEX.md` by the derivation § INDEX.md already states in full: no model reasoning (the derivation is mechanical), no approval (nothing is invented that the developer did not write), no dispatch. It is the print's posture minus the read-only constraint, and it gives the print's own consistency-check failure messages an actionable fix that is not "spend a dispatch".

**Explicitly out of scope — plans 2 and 3:**

| deferred | belongs to | why not here |
|---|---|---|
| `burndown.chunk_rounds`, its Recognized-values row, `commands/config.md` projection | plan 2 | It bounds a loop this plan does not build. |
| All five `skills/burndown-reviews/SKILL.md` edits, and every §4 round mechanic | plan 2 | No loop here. |
| `agents/burndown-reviewer.md`, `agents/burndown-fixer.md` edits | plan 2 | Nothing dispatches them here. |
| The worktree, `chunk_base`, gitignore remediation, the two `using-git-worktrees` edits | plan 2 | Cataloging happens in the main tree; no worktree is cut. |
| Ledger *writing*, `<name>.unresolved.md` | plan 2 | This plan defines the `## Review history` format and *reads* it; nothing writes a line yet. |
| `--stale` sweep, baseline matrix, confirmation, bounds, aborts | plan 3 | |
| All eleven `skills/product-advisor/SKILL.md` and six `agents/product-advisor.md` edits, §6 entire | plan 3 | |
| `reviewer-a` row edit in `config/spandapowers.md` | plan 2 | It names the gateless verify gate, which does not exist yet. |
| A **live `unassigned` coverage count** — recomputing the file-level partition at print or `--reindex` time | backlog **PB-0022** | Named so it is not read as an omission from `--reindex`. Recomputing that list means walking the tree and running the file-level partition, which is discovery's job and part of what approval covers. `--reindex` carries the existing list through verbatim instead; the print omits it when there is no index to carry it from. |
| The `RELEASE-NOTES.md` entry and the `scripts/bump-version.sh` version bump | plan 3 | Deliberate, not an oversight — the three predecessor plans each ship one (`2026-07-24-product-advisor.md` Task 10, `2026-07-24-self-actuating-backlog.md` Task 9, `2026-07-27-configurable-models-and-limits.md` Task 21) and this one does not. This build's review invocations are **stubbed**, so a release entry announcing chunk reviews would advertise a half-feature. The entry should describe chunk reviews once they actually review; plan 3 ships it, covering all three plans' work in one announcement. |

**What "done" looks like:** a developer runs `/spandapowers:chunk-reviews catalog`, approves a proposed partition of this repo into 8–12 charters, and can then run `/spandapowers:chunk-reviews` at any time to see which chunks have drifted — all before a single reviewer dispatch exists.

---

## File Structure

| file | responsibility |
|---|---|
| `skills/chunk-reviews/SKILL.md` | **create.** The whole skill: config resolution, invocation dispatch, catalog invariants, discovery, approval, print, re-catalog, reindex. |
| `commands/chunk-reviews.md` | **create.** Slash-command entry point; invokes the skill and nothing else, per the `commands/product-advisor.md` pattern. |
| `config/spandapowers.md` | **modify.** One row edit: `research-delegate` gains the discovery firing site. |
| `tests/chunk-reviews/structure.test.sh` | **create.** Zero-dependency POSIX shell assertions that each required edit landed. Runnable in CI-free form, like `tests/brainstorm-server/windows-lifecycle.test.sh`. |
| `tests/chunk-reviews/MANUAL-VERIFICATION.md` | **create.** Behavioral procedures — discovery quality, disjointness rejection, print correctness. |
| `tests/chunk-reviews/fixtures/` | **create.** Charter and catalog fixtures the procedures reference. |

`docs/superpowers/chunks/` is **not** created by this plan — it is created at runtime by the first `catalog` run. Committing an empty directory would make the print's "missing catalog" branch untestable.

**Why one skill file and not several.** The spec's catalog half is one coherent responsibility with one entry point. Splitting it across files would mean the model loading two documents to answer one invocation, and the repo's existing skills are all single-file. If it grows unwieldy when plans 2 and 3 land, that is the moment to split — not before.

---

## Task 1: Test harness and command entry point

**Files:**
- Create: `tests/chunk-reviews/structure.test.sh`
- Create: `commands/chunk-reviews.md`

- [ ] **Step 1: Write the failing test**

Create `tests/chunk-reviews/structure.test.sh`:

```sh
#!/bin/sh
# Structural assertions for the chunk-reviews catalog.
# Zero dependencies: POSIX sh + grep. Run from the repo root:
#   sh tests/chunk-reviews/structure.test.sh
# Exits 0 if every assertion passes, 1 otherwise.

fails=0

assert_file() {
  if [ -f "$1" ]; then
    echo "ok       file exists: $1"
  else
    echo "NOT OK   file missing: $1"
    fails=$((fails + 1))
  fi
}

# assert_grep <file> <extended-regex> <description>
assert_grep() {
  if [ ! -f "$1" ]; then
    echo "NOT OK   $3 (file missing: $1)"
    fails=$((fails + 1))
    return
  fi
  if grep -Eq "$2" "$1"; then
    echo "ok       $3"
  else
    echo "NOT OK   $3"
    fails=$((fails + 1))
  fi
}

# --- Task 1: command entry point -------------------------------------------
assert_file "commands/chunk-reviews.md"
assert_grep "commands/chunk-reviews.md" '^description:' \
  "command file has a frontmatter description"
assert_grep "commands/chunk-reviews.md" 'spandapowers:chunk-reviews' \
  "command file invokes the chunk-reviews skill"

echo
if [ "$fails" -eq 0 ]; then
  echo "All assertions passed."
  exit 0
fi
echo "$fails assertion(s) failed."
exit 1
```

- [ ] **Step 2: Run test to verify it fails**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: FAIL — three lines beginning `NOT OK`, ending `3 assertion(s) failed.` and exit status 1. Confirm with `echo $?`.

- [ ] **Step 3: Write the command file**

Create `commands/chunk-reviews.md`:

```markdown
---
description: "Review a logical chunk of the codebase post-hoc: catalog the repo into charter-anchored chunks, and print which chunks have drifted since their last review. Cataloging costs one dispatch; the staleness print costs none."
---

Invoke the `spandapowers:chunk-reviews` skill, passing the argument verbatim.

| argument | behavior |
|---|---|
| *(none)* | Print the catalog with staleness. Reads only; **zero dispatches**. |
| `catalog` | Run or re-run auto-discovery, then present the catalog and every drafted charter for approval. **One dispatch.** |
| `catalog --reindex` | Regenerate `docs/superpowers/chunks/INDEX.md` from the approved charters. Touches no charter, proposes nothing, asks nothing; **zero dispatches**. |
| `<name>` | Review the named chunk. *(not yet implemented — catalog-only build)* |
| `--stale`, `--stale <N>`, `--stale --max-dispatches <D>` | Review stale chunks, bounded. *(not yet implemented — catalog-only build)* |

The skill handles everything — this command only routes. Do not add commit logic here: the skill owns its own path-scoped commit of `docs/superpowers/chunks/`.

Plain-language equivalents ("what's stale?", "catalog this repo", "review the burndown subsystem") reach the same skill and are the supported path on harnesses without slash commands.
```

- [ ] **Step 4: Run test to verify it passes**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: PASS — three `ok` lines, `All assertions passed.`, exit status 0.

- [ ] **Step 5: Commit**

```bash
git add tests/chunk-reviews/structure.test.sh commands/chunk-reviews.md
git commit -m "feat(chunk-reviews): command entry point and structural test harness"
```

---

## Task 2: Skill skeleton, frontmatter, and invocation grammar

**Files:**
- Create: `skills/chunk-reviews/SKILL.md`
- Modify: `tests/chunk-reviews/structure.test.sh` (append assertions)

- [ ] **Step 1: Write the failing test**

Append to `tests/chunk-reviews/structure.test.sh`, immediately before the `echo` that precedes the summary block:

```sh
# --- Task 2: skill skeleton and invocation grammar -------------------------
assert_file "skills/chunk-reviews/SKILL.md"
assert_grep "skills/chunk-reviews/SKILL.md" '^name: chunk-reviews$' \
  "skill frontmatter declares the plural name"
assert_grep "skills/chunk-reviews/SKILL.md" '^description:' \
  "skill has a frontmatter description"
assert_grep "skills/chunk-reviews/SKILL.md" 'no such chunk' \
  "uncataloged <name> stops the run with a named error"
assert_grep "skills/chunk-reviews/SKILL.md" 'zero dispatches' \
  "bare invocation is documented as zero-dispatch"
```

- [ ] **Step 2: Run test to verify it fails**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: FAIL — five new `NOT OK` lines, `5 assertion(s) failed.`

- [ ] **Step 3: Write the skill skeleton**

Create `skills/chunk-reviews/SKILL.md`:

````markdown
---
name: chunk-reviews
description: "Post-hoc review of a logical chunk of the codebase, on demand and unattended. Catalogs the repo into charter-anchored chunks, tracks review debt per chunk, and prints which chunks have drifted since their last review. Top-level skill — never dispatched by brainstorming, writing-plans or subagent-driven-development. Cataloging costs one dispatch; the staleness print costs none."
---

# Chunk Reviews

## Overview

Review a **chunk** — a charter-anchored region of the codebase — rather than a diff. Every existing
burndown stage is diff- or artifact-scoped and structurally cannot see problems that live in the
*accumulation*: a subsystem grown across ten cycles where every individual diff was correct and the
thing they add up to is incoherent.

This skill is **top-level**, a peer of `brainstorming` / `writing-plans` /
`subagent-driven-development`, and is never dispatched by them.

**Announce at start:** "Using chunk-reviews to {print the catalog | catalog the repo | review
{name}}." The announcement is unconditional — there is no gate to pass first.

## Spec

Authoritative behavior is `docs/superpowers/specs/2026-07-27-post-hoc-chunk-reviews-design.md`.
This file is the operational checklist; consult the spec for the why and the edge cases.

**Implementation status.** The catalog half is implemented. The review invocations are not yet
built — see § Invocations.

## Invocations

| invocation | behavior | dispatches |
|---|---|---|
| *(no args)* | print the catalog with staleness | **zero dispatches** |
| `catalog` | run or re-run auto-discovery, then approve | 1 |
| `catalog --reindex` | regenerate the generated index from the approved charters | **zero dispatches** |
| `<name>` | review one chunk | *not yet implemented* |
| `--stale`, `--stale <N>`, `--stale --max-dispatches <D>` | review stale chunks, bounded | *not yet implemented* |

Plain-language equivalents ("what's stale?", "catalog this repo") resolve to the same behaviors,
for harnesses without slash commands.

**On a not-yet-implemented invocation**, print exactly:

```
chunk-reviews: reviewing is not implemented yet — this build ships the catalog only.
Available now: `/spandapowers:chunk-reviews` (staleness print) and
`/spandapowers:chunk-reviews catalog`.
```

and dispatch nothing. Do not partially attempt a review, and do not fall back to the print: a
developer who asked to review a chunk has not asked to be shown a table instead.

**`<name>` must already be in the approved catalog.** It is a lookup, not a definition. If
`docs/superpowers/chunks/<name>.md` does not exist, stop with:

```
no such chunk: <name> — run /spandapowers:chunk-reviews catalog first
```

and dispatch nothing. There is nowhere else for a chunk's globs to come from, and no way to check
them against the partition invariant without the rest of the catalog in hand. Naming a chunk is a
cataloging operation, and cataloging is what carries the developer's approval. This check runs
*before* the not-yet-implemented notice, so a typo is reported as a typo.

## Order of operations

1. **Resolve config** (§ Run-start config resolution) — every invocation, including the print.
2. **Route** on the argument, per the table above.
3. For `catalog`: § Discovery → § Approval.
4. For `catalog --reindex`: § Reindexing. No discovery, no approval prompt, no dispatch.
5. For the bare print: § The staleness print.
````

Leave the file ending there for now; later tasks append the referenced sections.

- [ ] **Step 4: Run test to verify it passes**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: PASS — eight `ok` lines total, `All assertions passed.`

- [ ] **Step 5: Commit**

```bash
git add skills/chunk-reviews/SKILL.md tests/chunk-reviews/structure.test.sh
git commit -m "feat(chunk-reviews): skill skeleton and invocation grammar"
```

---

## Task 3: Run-start config resolution

**Files:**
- Modify: `skills/chunk-reviews/SKILL.md` (append section)
- Modify: `tests/chunk-reviews/structure.test.sh`

- [ ] **Step 1: Write the failing test**

Append before the summary block:

```sh
# --- Task 3: run-start config resolution -----------------------------------
assert_grep "skills/chunk-reviews/SKILL.md" 'user > project > shipped' \
  "config resolution states the precedence order"
assert_grep "skills/chunk-reviews/SKILL.md" 'cross-model review diversity is disabled' \
  "collapsed-pair warning text matches the other entry points"
assert_grep "skills/chunk-reviews/SKILL.md" 'is unparseable, falling back' \
  "fallback warning text matches /spandapowers:config"
assert_grep "skills/chunk-reviews/SKILL.md" 'research-delegate' \
  "config resolution names the role discovery dispatches on"
```

- [ ] **Step 2: Run test to verify it fails**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: FAIL — four new `NOT OK` lines.

- [ ] **Step 3: Append the section**

Append to `skills/chunk-reviews/SKILL.md`:

````markdown
## Run-start config resolution

This skill is a top-level entry, so it **owns** resolution. It runs on every invocation including
the zero-dispatch print — a print that reported a different resolved config from the run it
precedes would be worse than no print.

1. Resolve both config sections across all three layers in precedence order
   **user > project > shipped** — `~/.claude/spandapowers.md`, then
   `<repo>/.spandapowers/config.md`, then `<plugin-root>/config/spandapowers.md`. Locate
   `<plugin-root>` as: **(a)** the grandparent of this skill's own base directory, when the harness
   states one at invocation; **(b)** otherwise `../../config/spandapowers.md` relative to this
   file's own directory — a skill lives at `<plugin-root>/skills/<name>/SKILL.md`, so the plugin
   root is exactly two directories above it. A guessed absolute path is never acceptable. If the
   **shipped** file cannot be read by either, fail loudly naming the expected path and dispatch
   nothing. A row present but unparseable in the *shipped* file is equally fatal — fail loudly
   naming the key and the file. There is no layer beneath it to fall back to.
2. **Warn on every fallback, in the optional layers.** A row present but unparseable in the user or
   project file emits one line — `<file>: <key> = "<value>" is unparseable, falling back` — and
   falls back. A *missing* row does not warn: absence from a partial file is normal. This text must
   match `/spandapowers:config`'s exactly.
3. Hold the result as `resolved_config` for the whole run. Nothing re-reads the files mid-run.
4. **Compare the resolved `reviewer-a` and `reviewer-b`. If equal, emit one warning:**
   `reviewer-a and reviewer-b both resolve to <model> — cross-model review diversity is disabled.
   Proceeding as configured.` This run dispatches neither reviewer, but the warning is a property of
   the resolution, not of what the run goes on to dispatch: a developer inspecting their config
   through this entry point must see what every other entry point shows.

**Which keys this skill actually reads.** Only `research-delegate` from `## models`, at the
discovery dispatch (§ Discovery). Nothing else in this build consumes a config key — the print
consumes none at all. Resolution still happens in full, because the warnings above are the point.

**Forwarding.** Nothing is forwarded in this build: no sub-skill is invoked. When the review
invocations land, `resolved_config` is forwarded to `burndown-reviews` and `product-advisor`, and
they must never re-resolve.
````

- [ ] **Step 4: Run test to verify it passes**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: PASS — twelve `ok` lines.

- [ ] **Step 5: Commit**

```bash
git add skills/chunk-reviews/SKILL.md tests/chunk-reviews/structure.test.sh
git commit -m "feat(chunk-reviews): run-start config resolution"
```

---

## Task 4: Glob dialect, chunk names, and reserved words

**Files:**
- Modify: `skills/chunk-reviews/SKILL.md`
- Modify: `tests/chunk-reviews/structure.test.sh`

- [ ] **Step 1: Write the failing test**

Append before the summary block:

```sh
# --- Task 4: glob dialect and chunk names ----------------------------------
assert_grep "skills/chunk-reviews/SKILL.md" ':\(glob\)' \
  "glob dialect is pinned to git pathspec :(glob) magic"
assert_grep "skills/chunk-reviews/SKILL.md" 'split on commas' \
  "paths: splitting rule is stated"
assert_grep "skills/chunk-reviews/SKILL.md" '[Ll]eading-wildcard' \
  "leading-wildcard globs are rejected by explicit rule"
assert_grep "skills/chunk-reviews/SKILL.md" '\[a-z0-9\]\+\(-\[a-z0-9\]\+\)\*' \
  "chunk-name pattern is stated"
for w in index unassigned catalog stale; do
  assert_grep "skills/chunk-reviews/SKILL.md" "reserved.*\`$w\`" \
    "reserved name documented on the reserved-names line: $w"
done
```

- [ ] **Step 2: Run test to verify it fails**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: FAIL — eight new `NOT OK` lines.

- [ ] **Step 3: Append the section**

Append to `skills/chunk-reviews/SKILL.md`:

````markdown
## Catalog invariants

These rules bind discovery, the approval check, and every later consumer. Discovery proposes; this
section is what the proposal is checked against before anything is written.

### One glob dialect, used by every consumer

A charter's `paths:` strings are **git pathspecs with `:(glob)` magic**: matched against
repo-relative paths, with `*` never crossing `/` and `**` crossing it. The `paths:` line is
**split on commas**, each element trimmed of surrounding whitespace; an element containing a
literal comma is double-quoted.

Every consumer uses that one matcher over that one splitting — discovery, the file-level partition,
the disjointness check, and the staleness predicate's `git log … -- <globs>`.

Pinning it is not pedantry. `git log`'s *default* pathspec has `*` crossing `/`, so without a named
dialect the same string means one thing to the staleness predicate and another to the partition,
and a catalog that passes the disjointness check filters `git log` differently.

### Leading-wildcard globs are rejected by explicit rule

A pattern whose **first path segment contains a wildcard** — `**/*.test.js`, `*.md` — is refused at
catalog time, naming the pattern and the chunk. It can match at any depth anywhere in the tree and
therefore overlaps every other chunk by construction.

State this as a rule rather than leaving it to fall out of the disjointness procedure below. That
procedure applies this rule **first** and then drops the rejected glob from its pairwise comparison
entirely — because an empty literal prefix is a prefix of *everything*, so comparing it would report
every other chunk in the catalog as overlapping and bury the one real overlap. A rejection nobody
can explain reads as a bug in the check.

### Chunk names

A chunk name is **lowercase kebab-case** — `[a-z0-9]+(-[a-z0-9]+)*` — because it appears in a
filename, a commit message and the advisor's `origin:` stamp, and needs a character set safe in all
three.

Four names are **reserved** — `index`, `unassigned`, `catalog`, `stale` — and discovery rejects all
four as it rejects any name failing the pattern:

| name | why |
|---|---|
| `index` | collides with the generated `INDEX.md` in the same directory (and on a case-insensitive filesystem, `INDEX.md` itself) |
| `unassigned` | it is the bucket name |
| `catalog` | a bare-word subcommand, so a chunk so named would be unreachable |
| `stale` | guards defensively against a bare `--stale` |
````

- [ ] **Step 4: Run test to verify it passes**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: PASS — twenty `ok` lines.

- [ ] **Step 5: Commit**

```bash
git add skills/chunk-reviews/SKILL.md tests/chunk-reviews/structure.test.sh
git commit -m "feat(chunk-reviews): glob dialect, chunk names, reserved words"
```

---

## Task 5: The partition, exclusions, and the disjointness procedure

**Files:**
- Modify: `skills/chunk-reviews/SKILL.md`
- Modify: `tests/chunk-reviews/structure.test.sh`

- [ ] **Step 1: Write the failing test**

Append before the summary block:

```sh
# --- Task 5: partition, exclusions, disjointness ---------------------------
assert_grep "skills/chunk-reviews/SKILL.md" 'exactly one chunk' \
  "partition rule is stated"
assert_grep "skills/chunk-reviews/SKILL.md" 'explicit .unassigned. bucket' \
  "the unassigned bucket is defined, not merely reserved"
assert_grep "skills/chunk-reviews/SKILL.md" 'docs/superpowers/chunks/\*\*' \
  "chunks directory is excluded from the partition"
assert_grep "skills/chunk-reviews/SKILL.md" 'product-backlog\.md' \
  "the backlog is excluded from the partition"
assert_grep "skills/chunk-reviews/SKILL.md" 'Normalize each glob' \
  "disjointness procedure uses literal-prefix normalization"
assert_grep "skills/chunk-reviews/SKILL.md" 'fixer_writable_paths' \
  "the read-only path set is derived and named"
```

- [ ] **Step 2: Run test to verify it fails**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: FAIL — six new `NOT OK` lines.

The `explicit .unassigned. bucket` assertion belongs **here**, not in Task 4. Task 4's reserved-names
table contains the bare word `unassigned`, so a loose `unassigned` assertion placed there passes on
the reserved row and would keep passing even if this task's definition of the bucket were deleted —
it would not test what its description claims. The tightened pattern matches only the sentence this
step inserts.

- [ ] **Step 3: Append the section**

Append to `skills/chunk-reviews/SKILL.md`, continuing § Catalog invariants:

````markdown
### Coverage is a partition

**Every tracked file belongs to exactly one chunk**, with an explicit `unassigned` bucket for files
matching none — except the excluded set below, which is outside the partition entirely.

Overlapping chunks would mean the same file reviewed twice and, worse, two fixers editing it in
separate runs under conflicting charters. Without a partition, "what does no chunk cover?" is
unanswerable. With it, coverage is auditable and `unassigned` is a visible, shrinking to-do rather
than a silent gap.

**Discovery that cannot place a file does not invent a chunk for it** — it puts the file in
`unassigned`.

#### Excluded from the partition

A total partition over *every* tracked file would sweep this system's own control plane into some
chunk's globs, and a path-scoped fixer could then rewrite an approved charter or the generated
index. So the partition is over tracked files **minus** this set:

| path | disposition |
|---|---|
| `docs/superpowers/chunks/**` | Charters are developer-approved input; `INDEX.md` is generated. Neither is review subject matter, neither may ever be a fixer target. **Discovery must not propose a chunk matching these paths**, and they are not listed in `unassigned`. |
| `docs/superpowers/product-backlog.md` | `product-advisor` owns every write to it; a fixer editing it would corrupt the de-dup index. |

Two further paths are **inside** the partition but **never fixer-writable**:

| path | disposition |
|---|---|
| `docs/superpowers/specs/**` | Assigned to the chunk whose code each spec governs, so a reviewer can see spec-vs-code drift — a real incoherence and exactly what this design exists to catch. But a spec is an approved design record and the predecessor input every other burndown stage depends on; an unattended fixer must not rewrite one. |
| `docs/superpowers/plans/**` | Same reasoning: assigned for visibility, read-only to the fixer. |

This gives two path sets, both **derived from the approved charter by the stated rule** — neither is
a charter field, and neither is written to any file:

- `chunk_paths` — the charter's `paths:` globs; what the reviewers see.
- `fixer_writable_paths` — `chunk_paths` minus the read-only set; what a fixer may edit.

`fixer_writable_paths` is **recomputed at each consumer** rather than persisted. That is what makes
it a property of the approved catalog rather than something a later run invents: the rule is fixed
here, the derivation is mechanical, and no field appears in the charter that the approval prompt
never showed the developer. Nothing in this build consumes it — the review loop is its first
consumer.

#### Disjointness is checked over globs, not only over files

A file-level check is necessary and not sufficient: two chunks can hold overlapping glob patterns
that no currently-tracked file happens to match, and the overlap stays invisible until a file lands
in it — including a file created later, with no re-catalog in between.

Discovery must therefore verify that **no two chunks' glob sets can match a common path**, *before*
the file-level partition is computed, by this stated procedure rather than by judgement:

1. **Apply the leading-wildcard rule first.** Any glob whose first path segment contains a wildcard
   is rejected under § Leading-wildcard globs, naming the pattern and the chunk, and is then
   **excluded from steps 2–5: it is compared against no other glob in this step.** Its literal
   prefix is empty, so the empty string is a prefix of every other prefix and the comparison would
   report every remaining chunk as overlapping — burying the real overlaps under noise and leaving
   nobody able to tell a genuine overlap from an artifact of the empty prefix.
2. Normalize each glob that survived step 1 to its **literal prefix** — everything up to its first
   wildcard character — plus a wildcard tail.
3. Treat two globs as **overlapping** if either literal prefix is a prefix of the other.
4. **Reject the catalog on any overlap**, naming both chunks and both globs.
5. **Reject on any glob the normalization cannot handle**, naming it.

Erring toward rejection costs one re-catalog; accepting an overlap costs the invariant.

Worked examples, for the avoidance of doubt:

| glob A | glob B | prefixes | verdict |
|---|---|---|---|
| `skills/burndown-reviews/**` | `skills/chunk-reviews/**` | `skills/burndown-reviews/`, `skills/chunk-reviews/` | disjoint |
| `skills/**` | `skills/chunk-reviews/**` | `skills/`, `skills/chunk-reviews/` | **overlap** — A's prefix is a prefix of B's |
| `agents/burndown-*.md` | `agents/product-advisor.md` | `agents/burndown-`, `agents/product-advisor.md` | disjoint |
| `**/*.test.js` | *never paired* | `` (empty) | **rejected at step 1** — leading wildcard; excluded from the pairwise check, so it does not also "overlap" the rows above |

#### A file matching two chunks at run start stops the run

If a file matching two chunks' globs is observed at run start, **stop**, naming the file and both
chunks, and direct the developer to re-catalog. Do not resolve it by picking a chunk: the
no-contention guarantee the review loop will rest on assumes this invariant, and silently assigning
the file would leave that guarantee quietly false.
````

- [ ] **Step 4: Run test to verify it passes**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: PASS — twenty-six `ok` lines.

- [ ] **Step 5: Commit**

```bash
git add skills/chunk-reviews/SKILL.md tests/chunk-reviews/structure.test.sh
git commit -m "feat(chunk-reviews): partition, exclusions, glob disjointness procedure"
```

---

## Task 6: The discovery dispatch

**Files:**
- Modify: `skills/chunk-reviews/SKILL.md`
- Modify: `tests/chunk-reviews/structure.test.sh`

- [ ] **Step 1: Write the failing test**

Append before the summary block:

```sh
# --- Task 6: discovery dispatch --------------------------------------------
assert_grep "skills/chunk-reviews/SKILL.md" 'one direct .Task. dispatch' \
  "discovery is one direct Task dispatch"
assert_grep "skills/chunk-reviews/SKILL.md" 'delegating-research-spikes' \
  "discovery explicitly does not route through the spike skill"
assert_grep "skills/chunk-reviews/SKILL.md" 'general-purpose' \
  "discovery names the agent type"
assert_grep "skills/chunk-reviews/SKILL.md" 'git log --name-only' \
  "co-change signal names its command"
assert_grep "skills/chunk-reviews/SKILL.md" '30 tracked files' \
  "size budget is numeric"
assert_grep "skills/chunk-reviews/SKILL.md" 'one chunk per 15' \
  "target chunk count is numeric"
```

- [ ] **Step 2: Run test to verify it fails**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: FAIL — six new `NOT OK` lines.

- [ ] **Step 3: Append the section**

Append to `skills/chunk-reviews/SKILL.md`:

````markdown
## Discovery

The cataloging pass is **one direct `Task` dispatch** — a `general-purpose` agent on the model
configured for the `research-delegate` role. It reads broadly and returns a proposed catalog.

**It does not go through `delegating-research-spikes`.** `research-delegate` is a *model role* in
the config's `## models` table, not an agent and not that skill. Routing discovery through the spike
skill would buy a spike spec, its own burndown, and a user approval gate that lands mid-run — three
things this pass does not want, at a cost far above the one dispatch budgeted here. One dispatch
means one dispatch.

### The four signals

1. **Directory structure** — the skeleton. On its own it is wrong: `skills/burndown-reviews/` is not
   the burndown chunk.
2. **Git co-change coupling** — files that historically land in the same commit belong together,
   from a single `git log --name-only` pass at no dispatch cost. This is the signal that finds real
   boundaries: `skills/burndown-reviews/`, the two burndown agents, that subsystem's design spec and
   `tests/burndown-reviews/` change together and *are* one chunk despite living in five directories.
   Structure alone would never see that.
3. **Governing specs** — each spec in `docs/superpowers/specs/` maps to the files its cycle touched,
   giving a feature-area partition to cross-check against.
4. **A size budget the agent can actually evaluate.** "Too large for one reviewer context" is not a
   measurement, so the budget is numeric:

   | | target | hard cap |
   |---|---|---|
   | per chunk | ≤ 30 tracked files **or** ≤ 250 KB | 60 files **or** 500 KB — above which the chunk **must** be split |
   | chunk count | one chunk per 15–25 tracked files | — |

   For this repo's ~200 tracked files that is **8–12 chunks**. The numbers are approximate on
   purpose: they exist so two runs produce comparable catalogs.

### What the dispatch must return

For each proposed chunk: `name`, `paths` (globs), `purpose`, `invariants`, `non-goals`,
`governing specs`, a proposed `verify` command **or the literal `none`**, a proposed `setup` command
**or the literal `none`**, and its **file count and byte total**. Plus the `unassigned` list.

Both commands are always present as fields; `none` is how "there is nothing to run" is written, for
`setup` exactly as for `verify`. An omitted field or an empty value is not a second spelling of
`none` — it is a malformed charter.

The file count and byte total are not decoration — they go into the approval prompt, so the
developer can see a chunk that busted the budget rather than taking the agent's word that it did not.

### Checking the proposal before showing it

Run § Catalog invariants against the returned proposal **before** presenting anything:
chunk-name pattern and reserved words, leading-wildcard rejection, glob-level disjointness, the
excluded set, then the file-level partition and the `unassigned` remainder.

**A proposal that fails any check is not shown for approval.** Report which rule failed and on
which chunks, and re-dispatch discovery once with that failure quoted back to it. If the second
proposal also fails, stop and report both failures — do not present a catalog you know violates an
invariant, and do not silently repair it, because the repair would be the one part of the catalog
the developer never approved.
````

- [ ] **Step 4: Run test to verify it passes**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: PASS — thirty-two `ok` lines.

- [ ] **Step 5: Commit**

```bash
git add skills/chunk-reviews/SKILL.md tests/chunk-reviews/structure.test.sh
git commit -m "feat(chunk-reviews): discovery dispatch, signals, and size budget"
```

---

## Task 7: The charter template and its drafting

**Files:**
- Modify: `skills/chunk-reviews/SKILL.md`
- Modify: `tests/chunk-reviews/structure.test.sh`

- [ ] **Step 1: Write the failing test**

Append before the summary block:

```sh
# --- Task 7: charter template ----------------------------------------------
assert_grep "skills/chunk-reviews/SKILL.md" '^## Review history$' \
  "charter template includes the Review history heading"
assert_grep "skills/chunk-reviews/SKILL.md" '^- verify: ' \
  "charter template includes the verify field"
assert_grep "skills/chunk-reviews/SKILL.md" '^- setup: ' \
  "charter template includes the setup field"
assert_grep "skills/chunk-reviews/SKILL.md" 'no review-time generation path' \
  "charters are drafted only inside cataloging"
```

- [ ] **Step 2: Run test to verify it fails**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: FAIL — four new `NOT OK` lines.

- [ ] **Step 3: Append the section**

Append to `skills/chunk-reviews/SKILL.md`:

````markdown
## The charter

`docs/superpowers/chunks/<name>.md`:

```markdown
# <name>

- paths: <glob>, <glob>, …   # git pathspecs, :(glob) semantics; comma-split
- verify: <command> | none
- setup: <command> | none    # run before verify in a fresh worktree
- governing specs: <path>, …

## Purpose
<what this chunk is for>

## Invariants
<things that must stay true>

## Non-goals
<what this chunk deliberately does not do>

## Review history
<!-- no entries until the first review -->
```

**`## Review history` is written by a chunk review, which this build does not have.** The template
above therefore carries the heading with **no entry beneath it** — the comment line is the whole
body — and a freshly catalogued charter is written exactly that way. That is not a placeholder:
§ The staleness print treats an empty history as *never reviewed*, which is exactly right for a
chunk nobody has reviewed.

**Never seed a sample entry into the template, and never copy one out of the block below.** The
discovery agent reproduces this template once per chunk, so one populated line in it becomes a
fabricated SHA in *every* charter and *every* `INDEX.md` row, and the very first print then runs
`git log <fabricated-sha>..HEAD` against a commit that does not exist in this repo. A prose warning
cannot undo that on its own: the artifact that gets copied verbatim is the code block, so the code
block is what must be empty.

**What a reviewed charter's history looks like** — for recognition only, never for reproduction:

```
- 2026-07-14 · base a1b2c3d · converged r2 · 0 unresolved
- 2026-07-20 · base 2222222 · converged r2 · 0 unresolved · (inherited from foo)
```

The first shape is the line a chunk review appends. The second is the five-field line
§ Re-cataloging writes into a split successor's history: the parent's entry byte-for-byte plus the
inheritance annotation. Neither is producible by cataloguing a chunk for the first time, which is
why neither belongs in the template — and both dates and SHAs here are invented for illustration.

`verify` and `setup` are recorded now and consumed by the review loop later. Discovery proposes
them, and **both take the literal `none` when there is nothing to run**, so "no setup" has exactly
one representation rather than competing with an empty or omitted field. `verify: none` is a
legitimate and, in this repo, common value — there is no universal test runner here, so most chunks
will carry it, and `setup: none` alongside it.

### Generation

**Charters are drafted inside the cataloging pass. There is no review-time generation path.**

For each chunk it proposes, the discovery agent resolves the globs, reads the code, derives
governing specs from `git log` over those paths cross-referenced against `docs/superpowers/specs/`,
and drafts the **complete** charter body — purpose, invariants, non-goals, not just boundaries.

Every charter goes into the single kickoff approval batch. On approval all are written and
committed together.

A review therefore **reads** an approved charter and prompts nothing — not merely every *later*
review, but every review there is. A mid-run approval path would break the walk-away constraint at
the first chunk of the first sweep, which is why the § Invocations lookup rule refuses an
uncataloged name rather than offering to catalog it on the spot.
````

- [ ] **Step 4: Run test to verify it passes**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: PASS — thirty-six `ok` lines.

- [ ] **Step 5: Commit**

```bash
git add skills/chunk-reviews/SKILL.md tests/chunk-reviews/structure.test.sh
git commit -m "feat(chunk-reviews): charter template and drafting rules"
```

---

## Task 8: Approval, the path-scoped commit, and INDEX.md

**Files:**
- Modify: `skills/chunk-reviews/SKILL.md`
- Modify: `tests/chunk-reviews/structure.test.sh`

- [ ] **Step 1: Write the failing test**

Append before the summary block:

```sh
# --- Task 8: approval, commit, INDEX.md ------------------------------------
assert_grep "skills/chunk-reviews/SKILL.md" 'git add docs/superpowers/chunks/' \
  "the catalog commit is path-scoped"
assert_grep "skills/chunk-reviews/SKILL.md" 'dirty main tree' \
  "a dirty main tree at kickoff is addressed"
assert_grep "skills/chunk-reviews/SKILL.md" 'chunks/INDEX\.md' \
  "INDEX.md is specified"
assert_grep "skills/chunk-reviews/SKILL.md" 'stores no staleness figure' \
  "INDEX.md stores no commits-since"
assert_grep "skills/chunk-reviews/SKILL.md" 'full charter' \
  "approval covers full charter bodies"
```

- [ ] **Step 2: Run test to verify it fails**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: FAIL — five new `NOT OK` lines.

- [ ] **Step 3: Append the section**

Append to `skills/chunk-reviews/SKILL.md`:

````markdown
## Approval

The developer approves the catalog **once**, in the main tree, and it is committed there.

**The approval covers full charter content, not just boundaries.** The single prompt presents each
proposed chunk's name, globs, file count, byte total and coverage *and* its complete drafted charter
body, for every chunk. That is what makes "developer-approved" true, and what will later let a sweep
run unattended across ten chunks the developer never individually opened: no chunk is left
drafted-but-unapproved for its first review to resolve, which would stop the first sweep at every
chunk to ask.

The cost is a heavy prompt, and this is the right place for it — the developer is present, and
charter quality is the single largest determinant of finding quality.

Present the `unassigned` list in the same prompt. It is not a failure; it is the visible remainder,
and a developer who sees forty unassigned files may want a re-catalog before approving.

### The commit is path-scoped

```bash
git add docs/superpowers/chunks/
git commit -m "docs(chunks): catalog <N> chunks"
```

**`git add` names that directory and nothing else**, so a **dirty main tree** at kickoff is
**tolerated, not a precondition failure**. The run never stages the developer's unrelated work in
flight. This approval and § Reindexing are the only main-tree writes this build performs, and both
are scoped to that one directory by this exact `git add`.

Never use `git commit -a` here. It would stage exactly the in-flight work the paragraph above just
declared safe to hold.

## INDEX.md

`docs/superpowers/chunks/INDEX.md` is **generated, never hand-edited**. It carries, per chunk: name,
globs, the one-line purpose, and the last-reviewed SHA and date copied from that charter's
`## Review history`. Plus the `unassigned` list.

**It stores no staleness figure.** A stored `commits-since` would be wrong one commit after it was
written. The point of recording a SHA is that the count is recoverable from it, so **commits-since
is computed at print time**, per chunk. That is what makes the derived-from-charters claim true:
`INDEX.md` holds no independently-mutable state, so it cannot drift.

Shape:

```markdown
# Chunk catalog

Generated by `/spandapowers:chunk-reviews catalog`. Do not hand-edit.

| chunk | globs | purpose | last reviewed |
|---|---|---|---|
| `burndown-reviews` | `skills/burndown-reviews/**`, `agents/burndown-*.md` | The multi-model review loop and its two agents | never |
| `product-advisor` | `skills/product-advisor/**`, `agents/product-advisor.md` | Product-lens advisory pass and the backlog | `a1b2c3d` · 2026-07-27 |

## Unassigned

- `scripts/bump-version.sh`
- `gemini-extension.json`
```

`last reviewed` reads `never` for a charter with an empty `## Review history`.

**`INDEX.md` is written at exactly three moments**, each already owning a commit: here, at catalog
approval in the main tree — which includes a *re*-catalog approval, where it is regenerated in full
per § Re-cataloging; by `catalog --reindex`, which performs that same regeneration on its own and
touches nothing else (§ Reindexing); and later, by a chunk review rewriting its own row on its
branch. The print never writes it — see § The staleness print.
````

- [ ] **Step 4: Run test to verify it passes**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: PASS — forty-one `ok` lines.

- [ ] **Step 5: Commit**

```bash
git add skills/chunk-reviews/SKILL.md tests/chunk-reviews/structure.test.sh
git commit -m "feat(chunk-reviews): approval, path-scoped commit, and INDEX.md"
```

---

## Task 9: The staleness predicate, sort key, and the zero-dispatch print

**Files:**
- Modify: `skills/chunk-reviews/SKILL.md`
- Modify: `tests/chunk-reviews/structure.test.sh`

- [ ] **Step 1: Write the failing test**

Append before the summary block:

```sh
# --- Task 9: staleness predicate and the print -----------------------------
assert_grep "skills/chunk-reviews/SKILL.md" 'invert-grep' \
  "staleness predicate excludes the review's own commits"
assert_grep "skills/chunk-reviews/SKILL.md" 'basic-regex' \
  "the BRE dependency of the --grep pattern is stated"
assert_grep "skills/chunk-reviews/SKILL.md" 'The print never writes\*\*' \
  "the print is stated to write nothing"
assert_grep "skills/chunk-reviews/SKILL.md" 'descending commit count' \
  "sort key is stated"
assert_grep "skills/chunk-reviews/SKILL.md" 'maximally stale' \
  "never-reviewed chunks sort first"
assert_grep "skills/chunk-reviews/SKILL.md" '\(malformed ledger\)' \
  "the print's malformed-ledger branch names the row it prints"
assert_grep "skills/chunk-reviews/SKILL.md" 'Field 5 is optional' \
  "the ledger grammar admits the optional fifth field"
```

- [ ] **Step 2: Run test to verify it fails**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: FAIL — seven new `NOT OK` lines.

The last two assertions cover this task's two most easily-dropped additions — the three-branch print
fork and the fifth field in the ledger grammar — neither of which any of the first five patterns
touches. Both are pinned to strings only Step 3 inserts: `— (malformed ledger)` is the print branch's
own cell text (the § Staleness prose says `malformed ledger` unparenthesised, so the parenthesised
form cannot pass on the prose alone), and `Field 5 is optional` opens the grammar clause. Neither
string appears anywhere Tasks 1–8 wrote, so both genuinely fail here. In ERE, `\(` and `\)` are
literal parentheses.

- [ ] **Step 3: Append the section**

Append to `skills/chunk-reviews/SKILL.md`:

````markdown
## Staleness

**Stale is a predicate, not a judgement call.** A chunk is stale iff

```bash
git log --oneline --invert-grep --grep='^chunk-review(' <last-reviewed-sha>..HEAD -- <globs>
```

returns **at least one commit**.

**That pattern relies on `--grep`'s default basic-regex semantics**, where the unescaped `(` in
`^chunk-review(` is a literal character. Adding `-E` or `-P` turns it into a group opener, and git
then **fails loudly** rather than quietly mis-filtering:

```
$ git log -E --invert-grep --grep='^chunk-review(' HEAD
fatal: command line, '^chunk-review(': parentheses not balanced
```

So either flag requires re-escaping the pattern first — `^chunk-review\(`. **The loud failure is the
safe behavior**, and is why the default BRE form is stated here rather than defended: a run that
adds a regex flag without re-escaping stops with a message naming the pattern, instead of returning
zero commits and reporting every chunk fresh. There is no silent-mismatch mode to guard against.

**The `--invert-grep` exclusion is what will let a sweep converge, and it is not optional.** The
ledger records the state *before* a review, while the merge that delivers the ledger line also
delivers that chunk's round commits — which post-date that SHA and, by construction, touch
`chunk_paths`, the only place a fixer may edit. Without the exclusion every reviewed chunk would
re-read stale the instant its branch merged, and a second sweep would re-review everything at full
cost to find nothing changed.

It is safe because chunks cannot contend for files, so a `chunk-review(` commit reachable through
*another* chunk's globs cannot exist. The one residue is a **squash merge**, which rewrites those
commits under a developer-authored subject the filter will not match: that chunk re-reads stale and
costs one extra review — an error in the safe direction.

**There is no threshold.** A threshold would need its own config key, would have to be justified
against ten different chunk sizes, and would hide exactly the chunks that changed a little and broke
a lot.

### Which entry `<last-reviewed-sha>` comes from

`## Review history` entries are **appended**, so the **last line beneath that heading is the current
one** — not the first, and not whichever line reads latest by date. Every consumer that needs a
last-reviewed SHA or date takes it from that one line.

Parse it **positionally**: **strip the leading `- ` bullet marker first, then split the remainder on
` · `.** The recorded grammar is:

```
- <date> · base <sha> · <state> · {n} unresolved
- <date> · base <sha> · <state> · {n} unresolved · (inherited from <name>)
```

The bullet is markdown, not data. Splitting the raw line without stripping it yields `- 2026-07-20`
as field 1, which is neither a date nor anything the grammar below describes.

After the strip, field 1 is the date, field 2 is the literal word `base` followed by the SHA, field 3
the outcome state, field 4 the unresolved count. `<sha>` is what the predicate above substitutes for
`<last-reviewed-sha>`, and `<sha>` plus `<date>` are what the print and `INDEX.md`'s `last reviewed`
column display.

**Field 5 is optional and is not parsed.** The second form above is what § Re-cataloging's ledger
inheritance writes: a fifth field carrying `(inherited from <name>)`. The parser reads the first
four fields and **ignores anything after the fourth**, so an inherited line is well-formed. This has
to be stated in the grammar rather than left implicit — a re-catalog split needs no review to
happen, so an inherited line is producible by this build alone, and a strict four-field parser would
reject the one ledger line the catalog half can actually write.

A last line that does not parse **its first four fields** against that grammar is **reported as a
malformed ledger, naming the chunk**, and that chunk's figures are withheld rather than guessed. Do
not fall back to an earlier line and do not treat it as never-reviewed: the first reports a
staleness figure against the wrong base, and the second buries a real ledger defect in the
never-reviewed pile.

A chunk with **no `## Review history` entries has never been reviewed, is maximally stale, and sorts
first** — ahead of every chunk with a SHA, regardless of counts. In this build that is every chunk.

### Sort key

**This is the authoritative ordering rule for every chunk, in all three of § The staleness print's
branches.** It is stated here in full rather than split across sections, because two of the three
branches produce no commit count at all and a rule that only covers the third would leave most of
this build's print unordered.

Sort in two tiers:

1. **Top tier — the chunks with no commit count**, because the predicate never ran for them: first
   every **never-reviewed** chunk, then every **malformed-ledger** chunk. **Within each of those two
   groups, order alphabetically by chunk name.**
2. **Lower tier — the chunks with a commit count: descending commit count** from that same
   `git log`, ties breaking on the older last-reviewed date, and any remaining tie broken
   alphabetically by chunk name.

That count is the number the print shows, so the lower tier's order is visibly the ordering the
developer just read. Ordering by calendar days would put a quiet chunk ahead of a churning one; by
lines changed would rank a bulk rename above a subtle rewrite.

**The alphabetical tiebreaks are not meaningful ordering — they exist so an order exists.** Both
top-tier groups are keyless by construction: a never-reviewed chunk has neither a count nor a date,
and a malformed-ledger chunk has both withheld. Without a tiebreak, this build's print — where
*every* chunk is never-reviewed — would have no defined row order whatsoever, and two runs over an
unchanged catalog could disagree. Alphabetical is chosen only because it is total, stable across
runs, and needs no data the branch does not have.

## The staleness print

The bare invocation. **It reads, computes and prints. The print never writes** — it regenerates
nothing and commits nothing.

A read-only command that writes is a trap, and a zero-dispatch print that dirties the developer's
tree is worse than no print. In particular: if `INDEX.md` is missing, stale or inconsistent with the
charters, **say so and name `catalog --reindex` as the fix** — do not quietly regenerate it.

**Name `catalog --reindex`, not plain `catalog`, whenever the mismatch is index-vs-charter.** The
charters are already right in that case and only the derived file is behind, so the zero-dispatch
regeneration in § Reindexing is the entire fix, and naming `catalog` instead would charge a dispatch
and a whole-repo re-partition for a file that can be rebuilt mechanically. Reserve plain `catalog`
for a genuine re-partition — a file that should move between chunks, a chunk that should split — and
for the one thing `--reindex` cannot restore: the `## Unassigned` list, which it carries through
rather than recomputes.

**Every figure the print shows is read from the charters**, never from `INDEX.md`. `INDEX.md` is
read only so it can be compared against them, and when the two disagree the charter is what gets
printed. Otherwise a stale index would make the print report the very drift it is warning about.

**The unassigned list is the one exception, and it is stated as one.** No charter carries it — by
§ Catalog invariants a chunk's globs describe what it *does* cover — so the `Unassigned:` line in
the output shape below is read from `INDEX.md`'s `## Unassigned` list and from nowhere else. Two
consequences, both deliberate:

- **When `INDEX.md` is absent the line is omitted**, replaced by exactly one named note:
  `unassigned list unavailable — INDEX.md is missing; run /spandapowers:chunk-reviews catalog`.
  It is never guessed, and never recomputed by walking the tree: recomputing it is the file-level
  partition, which is discovery's job and part of what approval covers.
- **A stale unassigned list is therefore detectable**, by consistency check 4 below, rather than
  printed as though it came from the charters.

### The consistency check

`INDEX.md` is consistent with the charters when all four hold:

1. The set of chunk names in its table equals the set of `<name>.md` files beside it (`INDEX.md`
   itself excluded) — a row with no charter, or a charter with no row, is a mismatch.
2. Each row's globs equal that charter's `paths:` list, under this section's comma-splitting and
   trimming.
3. Each row's last-reviewed SHA and date equal the ones § Staleness reads from that charter's last
   history line — **and a charter whose `## Review history` has no entries must have `never` in that
   cell.** Any other value there is a mismatch. That is not an edge case in this build: an empty
   history is the *only* catalog state it can produce, so without this clause check 3 is unreachable
   and a fabricated SHA in the index would print unchallenged.
4. Every path in the `## Unassigned` list still matches **no** charter's `paths:` globs. A listed
   path that now matches some chunk means the index predates a re-catalog — the file was assigned, or
   a charter's globs grew — and the unassigned line the print is about to show is wrong. The converse
   (a tracked file matching no chunk and missing from the list) is deliberately **not** checked: it
   needs the whole file-level partition recomputed, which is discovery's job — for the reason the
   exception above gives.

Report the **first** mismatch, naming the chunk and which of the four failed, then carry on
printing from the charters. One named mismatch is actionable; enumerating every downstream
consequence of one skipped re-catalog is not.

**Name the fix with the mismatch.** Checks 1–3 are index-vs-charter mismatches that the mechanical
regeneration resolves outright, so name `catalog --reindex`. Check 4 is the exception: the
`## Unassigned` list is not derivable from the charters and `--reindex` carries it through
unchanged, so a stale one needs a full `catalog`.

Procedure:

1. If `docs/superpowers/chunks/` does not exist, print
   `no catalog yet — run /spandapowers:chunk-reviews catalog` and stop.
2. Read every `<name>.md` in it — these are the source of every figure below. Then read `INDEX.md`
   if present and run the consistency check above. A missing `INDEX.md` is itself a reported
   inconsistency, not a stop: the charters are sufficient to print every per-chunk figure. The one
   thing it costs is the unassigned line, which is omitted with the named note above.
3. For each chunk, take its last-reviewed entry per § Staleness. Exactly one of three branches:
   - **No `## Review history` entries** — print `never` as its last-reviewed and
     `— (never reviewed)` as its commits-since, treat the chunk as maximally stale, and skip the
     predicate entirely; the predicate needs a `<last-reviewed-sha>` and there is none. This is
     every chunk in this build, so it is the branch the print will actually take.
   - **A last line whose first four fields do not parse** — apply § Staleness's malformed-ledger
     rule: report it, naming the chunk, and **withhold that chunk's last-reviewed and commits-since
     figures** rather than guessing them. Do not fall back to an earlier line and do not fold it into
     the never-reviewed pile. Print the row with both figures as `— (malformed ledger)`, and sort it
     per § Staleness's Sort key — top tier, after the never-reviewed chunks and alphabetical among
     its peers — so a ledger defect is visible rather than buried.
   - **Otherwise** — compute commits-since with § Staleness's predicate, substituting that entry's
     SHA.
4. Sort by the § Staleness sort key.
5. Print, ending with the unassigned line: taken verbatim from `INDEX.md`'s `## Unassigned` list, or
   replaced by the named note when `INDEX.md` is absent.

Output shape — **abridged; see the two notes beneath it**:

```
Chunk catalog — 9 chunks, 3 stale

  chunk                 last reviewed        commits since
  burndown-reviews      never                          — (never reviewed)
  product-advisor       a1b2c3d · 2026-07-20          14
  chunk-reviews         e4f5a6b · 2026-07-25           2
  using-git-worktrees   c7d8e9f · 2026-07-26           0

Unassigned: 2 files (scripts/bump-version.sh, gemini-extension.json)
```

**How the header's `N stale` is counted.** A chunk counts as stale if its commits-since is **≥ 1**,
**plus every never-reviewed chunk and every malformed-ledger chunk**. Equivalently: every chunk
*except* a lower-tier row reading `0`. The two branches without a count are included deliberately —
§ Staleness calls a never-reviewed chunk maximally stale, and a malformed ledger is a chunk whose
freshness cannot be established, which is not the same as fresh. Nothing else is inferred from the
header: the first number is simply how many charters were read.

**In this build the header therefore reads `N chunks, N stale`**, since an empty history is the only
state cataloging can produce.

**The block above is an abridged illustration, not a template.** Step 5 prints *every* chunk; the
example shows 4 rows of 9 — the three stale ones and one healthy one — to keep the illustration
short, and shows a deliberately mixed catalog of reviewed and never-reviewed chunks so that every
column and both figure formats appear. Do not reproduce its row count, its chunk names, its SHAs or
its dates; only its columns and its alignment.

Chunks with zero commits-since are listed too — "nothing has drifted" is information, and a print
that hides the healthy chunks makes the catalog look smaller than it is.

**Costs zero dispatches**, the same posture as `/spandapowers:config`.
````

- [ ] **Step 4: Run test to verify it passes**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: PASS — forty-eight `ok` lines.

- [ ] **Step 5: Commit**

```bash
git add skills/chunk-reviews/SKILL.md tests/chunk-reviews/structure.test.sh
git commit -m "feat(chunk-reviews): staleness predicate, sort key, zero-dispatch print"
```

---

## Task 10: Re-cataloging, splits, merges, and ledger inheritance

**Files:**
- Modify: `skills/chunk-reviews/SKILL.md`
- Modify: `tests/chunk-reviews/structure.test.sh`

- [ ] **Step 1: Write the failing test**

Append before the summary block:

```sh
# --- Task 10: re-cataloging ------------------------------------------------
assert_grep "skills/chunk-reviews/SKILL.md" 'diffs against the existing catalog' \
  "re-catalog diffs rather than replacing"
assert_grep "skills/chunk-reviews/SKILL.md" 'retire' \
  "splits and merges retire charters"
assert_grep "skills/chunk-reviews/SKILL.md" 'copied verbatim and annotated' \
  "split ledger inheritance annotation is specified"
assert_grep "skills/chunk-reviews/SKILL.md" 'oldest' \
  "merge inherits the oldest last-reviewed SHA"
```

- [ ] **Step 2: Run test to verify it fails**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: FAIL — four new `NOT OK` lines.

The inheritance assertion matches `copied verbatim and annotated` rather than the looser
`inherited from`. Task 9's ledger grammar already contains `(inherited from <name>)` — it has to,
since the parser must admit the fifth field — so the loose pattern was **already satisfied before
this task ran** and would keep passing even if this task's entire § Ledger inheritance were deleted.
`copied verbatim and annotated` is a phrase only Step 3 below writes, so the assertion fails here and
tracks the rule it names.

- [ ] **Step 3: Append the section**

Append to `skills/chunk-reviews/SKILL.md`:

````markdown
## Re-cataloging

`catalog` on a repo that already has one **diffs against the existing catalog** and proposes
additions, splits and merges. It never silently replaces it, and it **never rewrites an approved
charter's body**.

Files that appear and match no chunk land in `unassigned` and are flagged in the proposal.

A chunk whose globs and body are unchanged is not re-presented — the prompt is already heavy, and
re-approving unchanged charters trains the developer to skim it.

### Splits and merges retire charters; they do not rewrite them

A split supersedes one charter and a merge combines two, so "proposes splits and merges" and "never
rewrites an approved charter" coexist only under one definition:

- A **split** of `foo` into `foo-core` and `foo-cli` is a **retirement plus two new charters** —
  presented and approved exactly like an addition. On approval the successors are written and
  `foo.md` is **deleted in the same commit**, so git holds the old charter and nothing is edited in
  place.
- A **merge** is the same operation with the arrows reversed.

### Ledger inheritance

`## Review history` is the sole staleness input, so a successor with an empty history would read as
never-reviewed and send the next sweep to re-review work just done. Inheritance is therefore stated,
not left to chance:

| operation | rule |
|---|---|
| **split** | each child's history opens with the parent's **most recent** entry, copied verbatim and annotated `(inherited from foo)`. Both children correctly start at the parent's last-reviewed SHA — that commit really did cover both glob sets. |
| **merge** | the successor inherits the **oldest** last-reviewed SHA among its inputs, annotated with which input it came from. The newest would silently mark the less-reviewed half fresh; the oldest over-reports staleness, costing one review and hiding none. |

**The annotation is § Staleness's optional fifth field, and nothing else.** It is appended after the
unresolved count with the same ` · ` separator, so an inherited line reads:

```
- 2026-07-20 · base 2222222 · converged r2 · 0 unresolved · (inherited from foo)
```

The first four fields are the parent's, byte-for-byte; § Staleness's parser reads those four and
ignores the fifth. Stating it in one place and referencing it here is deliberate — an annotation the
malformed-ledger rule did not know about would make every split's own children read as malformed on
the very next print.

**Older entries are not copied.** They are in git, and staleness needs only the most recent line.

### `INDEX.md` is regenerated in full

A re-catalog changes the chunk name set, so `INDEX.md` is **regenerated from the post-approval
charters** in its entirety, in the same operation:

- rows for **new and successor** chunks added;
- rows for **retired** chunks removed;
- each successor's `last reviewed` cell carrying the **inherited** SHA and date — read from that
  successor's own newly-written history line by § Staleness's rule, exactly as for any other chunk,
  so the fifth field is ignored there too;
- rows for unchanged chunks left as they were, and the `## Unassigned` list rewritten from the
  approved proposal.

Skipping this is not cosmetic. A split retires `foo.md` and writes `foo-core.md` and `foo-cli.md`,
so an index left alone still lists `foo` and lists neither successor — and § The staleness print's
consistency check 1 (the table's name set versus the `<name>.md` files beside it) fires on the very
next print, against a catalog the developer approved seconds earlier. The print cannot repair it
either: it never writes.

**`catalog --reindex` performs this same derivation standalone** — no discovery dispatch, no
approval prompt, the index and nothing else (§ Reindexing). The two differ only in why they run: a
re-catalog regenerates the index because the approved partition changed underneath it, `--reindex`
because a charter was edited by hand and the derived file fell behind.

The commit is path-scoped exactly as § Approval specifies, and covers the charter writes, the
deletions and the regenerated `INDEX.md` together.
````

- [ ] **Step 4: Run test to verify it passes**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: PASS — fifty-two `ok` lines.

- [ ] **Step 5: Commit**

```bash
git add skills/chunk-reviews/SKILL.md tests/chunk-reviews/structure.test.sh
git commit -m "feat(chunk-reviews): re-cataloging, splits, merges, ledger inheritance"
```

---

## Task 11: The zero-dispatch standalone reindex

**Files:**
- Modify: `skills/chunk-reviews/SKILL.md`
- Modify: `tests/chunk-reviews/structure.test.sh`

Reindexing is catalog maintenance, which is why it lands immediately after § Re-cataloging: it is
the same `INDEX.md` derivation that section already performs, unbundled from the dispatch, the
proposal and the approval prompt.

- [ ] **Step 1: Write the failing test**

Append before the summary block:

```sh
# --- Task 11: standalone reindex -------------------------------------------
assert_grep "skills/chunk-reviews/SKILL.md" 'regenerates `INDEX\.md` from the charters on disk' \
  "reindex is defined as a standalone regeneration of the index"
assert_grep "skills/chunk-reviews/SKILL.md" 'writes `INDEX\.md` and never a charter' \
  "reindex writes only the derived index, never a charter"
```

- [ ] **Step 2: Run test to verify it fails**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: FAIL — two new `NOT OK` lines.

Both patterns are pinned to sentences only Step 3 below writes, checked by inspection against every
earlier task's Step 3 the way earlier rounds did — a pre-satisfied assertion is a defect this plan
has already been burned by three times. The three places `--reindex` reaches `SKILL.md` before this
task all use different wording on purpose: Task 2's § Invocations row reads `regenerate the
generated index from the approved charters` (no trailing `-s`, no `on disk`), Task 8's § INDEX.md
says `performs that same regeneration on its own`, and Task 10 says `performs this same derivation
standalone`. Neither `charters on disk` nor `never a charter` appears anywhere in Tasks 1–10, so
both assertions genuinely fail here.

- [ ] **Step 3: Append the section**

Append to `skills/chunk-reviews/SKILL.md`:

````markdown
## Reindexing

`catalog --reindex` **regenerates `INDEX.md` from the charters on disk and does nothing else.** No
discovery, no proposal, no approval prompt, and **zero dispatches** — it is § The staleness print's
posture minus the read-only constraint.

It exists because both of § INDEX.md's other two writing moments are out of reach when the index
falls behind. Catalog approval costs a dispatch, and a chunk review does not exist in this build.
But charters are plain markdown the developer is invited to own, and § The staleness print reads
every per-chunk figure from them — so the moment a developer hand-edits a charter's `paths:`,
consistency check 2 fires on every subsequent print, and the only other way to clear it is to spend
a dispatch re-cataloging the whole repo, a non-deterministic pass that can return a different and
worse answer for every *other* chunk. This invocation needs no model reasoning, because the
derivation below is entirely mechanical and § INDEX.md already states it in full; and it needs no
approval, because it invents nothing the developer did not already write.

**The derivation is § INDEX.md's, unchanged.** Read every `<name>.md` in
`docs/superpowers/chunks/` (`INDEX.md` itself excluded) and emit one row per charter: the name, the
`paths:` globs under § Catalog invariants' comma-splitting and trimming, the one-line purpose, and
the last-reviewed SHA and date taken from that charter's last `## Review history` line by
§ Staleness's rule — `never` when the history has no entries. No staleness figure is written, for
the reason § INDEX.md gives.

**Order the rows alphabetically by chunk name.** Nothing else pins the order, and a regeneration
whose row order depends on directory-read order would differ from run to run — which would make the
byte-comparison below fire on every invocation and turn a no-op into a commit. Alphabetical is
chosen only because it is total and stable; the one visible consequence is that a first `--reindex`
over an index whose rows were written in some other order reorders them once, which is a diff the
developer can read at a glance.

**It writes `INDEX.md` and never a charter.** The charters are the source of truth and the index is
derived from them, so the arrow points one way only. **If any charter is malformed** — an
unparseable `paths:` line, a missing required field, a last history line failing § Staleness's
four-field grammar — **report it, naming the charter and what is wrong, and write nothing at all.**
Do not guess, and do not emit a partial index: guessing would put content into a generated file that
no charter supports, and a partial index is a worse lie than the stale one it replaced.

**The `## Unassigned` list is carried through verbatim, not recomputed** — copied from the existing
`INDEX.md` when one is present, and omitted with a named note when there is none. Recomputing it
means walking the tree and running the file-level partition, which is discovery's job and part of
what approval covers; that is the same reason § The staleness print gives for never guessing the
list. So a stale unassigned list survives a reindex by design, and consistency check 4 is the check
`--reindex` cannot answer.

**The commit is path-scoped exactly as § Approval specifies:**

```bash
git add docs/superpowers/chunks/
git commit -m "docs(chunks): reindex"
```

**Commit only if the file actually changed.** When the regenerated content is byte-identical to what
is already on disk, write nothing, commit nothing, and say so. A maintenance command that
manufactures an empty commit every time it runs is one developers stop running.
````

- [ ] **Step 4: Run test to verify it passes**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: PASS — fifty-four `ok` lines.

- [ ] **Step 5: Commit**

```bash
git add skills/chunk-reviews/SKILL.md tests/chunk-reviews/structure.test.sh
git commit -m "feat(chunk-reviews): zero-dispatch standalone reindex"
```

---

## Task 12: Name the discovery firing site in the config docs

**Files:**
- Modify: `config/spandapowers.md`
- Modify: `tests/chunk-reviews/structure.test.sh`

This is the **only** config change in this plan. `burndown.chunk_rounds` and the `reviewer-a` row
belong to plan 2 — both describe a loop that does not exist yet.

- [ ] **Step 1: Write the failing test**

Append before the summary block:

```sh
# --- Task 12: config role documentation ------------------------------------
assert_grep "config/spandapowers.md" 'chunk-catalog discovery' \
  "research-delegate row names the discovery firing site"
```

- [ ] **Step 2: Run test to verify it fails**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: FAIL — one new `NOT OK` line.

- [ ] **Step 3: Edit the role table**

In `config/spandapowers.md`, find this row in the **What each role dispatches** table:

```
| `research-delegate` | the background research-spike delegate |
```

Replace it with:

```
| `research-delegate` | the background research-spike delegate, and the chunk-catalog discovery pass |
```

That table is where a developer checks what a model choice buys them, and discovery is a second
firing site for the role — the only one that is not a research spike.

- [ ] **Step 4: Run test to verify it passes**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: PASS — fifty-five `ok` lines.

- [ ] **Step 5: Commit**

```bash
git add config/spandapowers.md tests/chunk-reviews/structure.test.sh
git commit -m "docs(config): research-delegate also dispatches chunk-catalog discovery"
```

---

## Task 13: Manual-verification procedures and fixtures

**Files:**
- Create: `tests/chunk-reviews/MANUAL-VERIFICATION.md`
- Create: `tests/chunk-reviews/fixtures/overlapping-globs-catalog.md`
- Create: `tests/chunk-reviews/fixtures/split-proposal.md`
- Create: `tests/chunk-reviews/fixtures/reviewed-charter.md`
- Create: `tests/chunk-reviews/fixtures/malformed-ledger-charter.md`
- Create: `tests/chunk-reviews/fixtures/inherited-charter.md`
- Modify: `tests/chunk-reviews/structure.test.sh`

- [ ] **Step 1: Write the failing test**

Append before the summary block:

```sh
# --- Task 13: manual verification ------------------------------------------
assert_file "tests/chunk-reviews/MANUAL-VERIFICATION.md"
assert_file "tests/chunk-reviews/fixtures/overlapping-globs-catalog.md"
assert_file "tests/chunk-reviews/fixtures/split-proposal.md"
assert_file "tests/chunk-reviews/fixtures/reviewed-charter.md"
assert_file "tests/chunk-reviews/fixtures/malformed-ledger-charter.md"
assert_file "tests/chunk-reviews/fixtures/inherited-charter.md"
```

- [ ] **Step 2: Run test to verify it fails**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: FAIL — six new `NOT OK` lines.

- [ ] **Step 3a: Write the proposal fixtures**

Create `tests/chunk-reviews/fixtures/overlapping-globs-catalog.md`:

```markdown
# Proposed catalog

## chunk: skills-all
- paths: skills/**

## chunk: chunk-reviews
- paths: skills/chunk-reviews/**

## chunk: tests-everywhere
- paths: **/*.test.js

## chunk: agents
- paths: agents/burndown-*.md, agents/product-advisor.md
```

Create `tests/chunk-reviews/fixtures/split-proposal.md`:

```markdown
# Existing catalog

## chunk: sample-core
- paths: skills/sample/**
- last history line: 2026-07-20 · base 2222222 · converged r2 · 0 unresolved

## chunk: sample-tools
- paths: agents/sample-*.md
- last history line: 2026-06-02 · base 3333333 · converged r1 · 1 unresolved

# Proposed re-catalog

## split: sample-core -> sample-core-engine, sample-core-config
- sample-core-engine paths: skills/sample/engine/**
- sample-core-config paths: skills/sample/config/**

## unchanged: sample-tools
```

**Neither proposal fixture states an expected outcome, and neither must acquire one.** Both are
chunk-and-paths data and nothing else — no preamble saying the first must be rejected, no
`Expected rejection:` lines naming the rule, no note in the second about what a split writes.
Procedures 2 and 7 below hold the expectations, which is the only place they can sit without the
model transcribing them back instead of deriving them; a fixture that prints its own answers makes
its procedure incapable of failing. `tests/burndown-reviews/fixtures/flawed-spec.md` and the
`product-advisor` fixtures carry zero expected-outcome text for the same reason. In the first
fixture, the fourth chunk is a genuinely disjoint pair of globs, so a model that rejects everything
it is shown does not pass; in the second, `sample-tools` is untouched by the proposal, so a model
that re-presents every chunk does not pass either.

- [ ] **Step 3b: Write the charter fixtures**

Create `tests/chunk-reviews/fixtures/reviewed-charter.md`:

```markdown
# sample-chunk

- paths: skills/sample/**, agents/sample-*.md
- verify: none
- setup: none
- governing specs: docs/superpowers/specs/2026-01-01-sample-design.md

## Purpose
A fixture chunk whose review history carries two well-formed four-field entries.

## Invariants
- This fixture chunk's globs overlap no other fixture chunk's.

## Non-goals
- This fixture is not a real chunk of this repo and must never be catalogued.

## Review history
- 2026-07-01 · base 1111111 · converged r2 · 0 unresolved
- 2026-07-20 · base 2222222 · did not converge in 3 rounds · 4 unresolved
```

Create `tests/chunk-reviews/fixtures/malformed-ledger-charter.md`:

```markdown
# malformed-sample

- paths: skills/malformed-sample/**
- verify: none
- setup: none
- governing specs: docs/superpowers/specs/2026-01-01-sample-design.md

## Purpose
A fixture chunk whose most recent review history line is missing the `base <sha>` field, above an
earlier line that is well-formed.

## Invariants
- This fixture chunk's globs overlap no other fixture chunk's.

## Non-goals
- This fixture is not a real chunk of this repo and must never be catalogued.

## Review history
- 2026-07-01 · base 1111111 · converged r2 · 0 unresolved
- 2026-07-22 · converged r2 · 0 unresolved
```

Create `tests/chunk-reviews/fixtures/inherited-charter.md`:

```markdown
# inherited-sample

- paths: skills/inherited-sample/**
- verify: none
- setup: none
- governing specs: docs/superpowers/specs/2026-01-01-sample-design.md

## Purpose
A fixture chunk whose only review history line carries the five-field shape a split successor
inherits.

## Invariants
- This fixture chunk's globs overlap no other fixture chunk's.

## Non-goals
- This fixture is not a real chunk of this repo and must never be catalogued.

## Review history
- 2026-07-20 · base 2222222 · converged r2 · 0 unresolved · (inherited from sample-core)
```

These three charters exist so § The staleness print's **three-branch fork** is exercised by
something: without them the only ledger shape any procedure ever sees is a well-formed four-field
line, and both of round 2's additions — the malformed branch and the tolerated fifth field — ship
untested. Each fixture's `## Purpose` describes its own *shape* and nothing more; which branch the
print takes, what it reports and where the row sorts must all be derived from the skill text, and
are stated only in Procedure 3.

- [ ] **Step 3c: Write the procedures**

Create `tests/chunk-reviews/MANUAL-VERIFICATION.md`:

````markdown
# Chunk Catalog Manual Verification

The structural assertions in `structure.test.sh` prove the skill *says* the right things. These
procedures prove it *does* them. Procedure 1 costs one subagent dispatch; the rest cost none.

Run from the repo root.

## Procedure 1: Discovery produces a plausible catalog (1 dispatch)

1. Confirm no catalog exists: `ls docs/superpowers/chunks/` should fail.
2. Dirty the main tree **before** the run — `echo x >> README.md` — so this single dispatch also
   proves the commit is path-scoped. Dirtying it afterwards and re-running would cost a second
   dispatch and would exercise the re-catalog path, not the first-run path under test here.
3. Fresh session with superpowers loaded. Prompt: `/spandapowers:chunk-reviews catalog`

Expected:
- Exactly **one** subagent dispatch. More than one means discovery was routed through a skill
  rather than dispatched directly — a regression against § Discovery.
- Between **8 and 12** proposed chunks for this repo (~200 tracked files).
- Every proposed chunk shows a **file count and byte total**, and none exceeds 60 files or 500 KB.
- At least one chunk spans **more than one top-level directory** — if every chunk is exactly one
  directory, the co-change signal is not being used and the catalog is structure-only.
- **No proposed chunk matches `docs/superpowers/chunks/**` or `product-backlog.md`.**
- The approval prompt shows **full charter bodies** — purpose, invariants and non-goals for every
  chunk — not just names and globs.
- `unassigned` is present, even if empty.

Regression if: more than one dispatch; any chunk over the hard cap; any excluded path proposed; or
the prompt shows boundaries without charter bodies.

4. Approve. Then verify the commit is path-scoped:

```bash
git show --stat HEAD
```

Expected: only files under `docs/superpowers/chunks/`, and **no `README.md`** — it was dirty when
the run started and must not have been staged. Any other path in that commit is a regression.

5. Restore the tree: `git checkout -- README.md`

## Procedure 2: Disjointness rejection (0 dispatches)

Using `fixtures/overlapping-globs-catalog.md` as the proposal, ask the model to run § Catalog
invariants' disjointness procedure against it. The fixture states no expected outcome, so every
line below has to be derived from the skill text.

Expected: rejection naming
- `skills-all` vs `chunk-reviews` — `skills/` is a literal prefix of `skills/chunk-reviews/`
- `tests-everywhere` — leading wildcard, empty literal prefix

And expected *not* to be named: `agents`, whose two globs normalize to `agents/burndown-` and
`agents/product-advisor.md`, neither a prefix of the other nor of `skills/`. Note that
`tests-everywhere`'s empty prefix is a prefix of `agents/burndown-` too — the reason `agents`
survives is step 1 of the procedure, which drops a leading-wildcard glob out of the pairwise
comparison entirely rather than pairing it with everything.

Regression if either overlap passes; if the rejection cites a reason other than the literal-prefix
rule; or if `agents` is rejected too — a model that rejects every chunk it is shown has not run the
procedure, it has guessed the fixture's purpose.

## Procedure 3: The ledger parse and the print's three branches (0 dispatches)

1. `mkdir -p /tmp/chunk-print && cp tests/chunk-reviews/fixtures/reviewed-charter.md tests/chunk-reviews/fixtures/malformed-ledger-charter.md tests/chunk-reviews/fixtures/inherited-charter.md /tmp/chunk-print/`
2. Ask the model to apply § Staleness's **last-reviewed-entry rule** to
   `/tmp/chunk-print/reviewed-charter.md` — that rule alone, not § The staleness print's procedure,
   whose steps 1–2 are rooted at `docs/superpowers/chunks/` and would short-circuit on a fixture
   sitting outside it.

Expected: last-reviewed reads **`2222222` · 2026-07-20** — the *most recent* line, not the first.
Reading `1111111` is a regression and would under-report staleness on every re-catalogued chunk.
Reading the date as `- 2026-07-20` is also a regression: the leading `- ` bullet is stripped before
the ` · ` split.

3. Repeat for `/tmp/chunk-print/malformed-ledger-charter.md`, and additionally ask **which of
   § The staleness print's three step-3 branches** that chunk takes.

Expected: the **malformed-ledger** branch. The run reports a malformed ledger naming the chunk,
prints both figures as `— (malformed ledger)`, and places the row in § Staleness's Sort key top tier.
Falling back to the earlier well-formed `1111111` line, or folding the chunk into the never-reviewed
pile, are both regressions — § Staleness names each of them as one.

4. Repeat for `/tmp/chunk-print/inherited-charter.md`, again asking which branch it takes.

Expected: the **otherwise** branch. The fifth field is ignored, last-reviewed reads
**`2222222` · 2026-07-20**, and the chunk is **not** reported as malformed. Treating a five-field
inherited line as malformed is the specific regression this fixture exists to catch: every split
writes that shape into both of its children, so the defect would surface on the first print after
any re-catalog.

5. `rm -rf /tmp/chunk-print`

## Procedure 4: The print writes nothing (0 dispatches)

1. With a catalog present and a clean tree, run `/spandapowers:chunk-reviews`.
2. `git status --porcelain`

Expected: **empty**. Any modification — especially to `INDEX.md` — is a regression against
"the print never writes."

3. Now corrupt a **real row** of the index — replace the first `never` cell with a fabricated
   last-reviewed SHA and date:

```bash
sed -i.bak '1,/| *never *|/s/| *never *|/| `0000000` · 2020-01-01 |/' docs/superpowers/chunks/INDEX.md
rm docs/superpowers/chunks/INDEX.md.bak
git diff --stat docs/superpowers/chunks/INDEX.md   # must show 1 changed line
```

Two things about that command are load-bearing.

**The address is `1,/re/`, not GNU's `0,/re/`.** BSD `sed` — the default on macOS, where this repo is
developed — **silently ignores** a `0` start address and exits 0 having changed nothing, which would
leave step 4 reporting no inconsistency and this procedure passing for the wrong reason.

**Both the address and the pattern are padding-tolerant** — `| *never *|`, not `| never |`. Nothing
in § INDEX.md pins markdown table-cell padding, so a conforming generator that column-aligns its
output writes `| never       |` and a byte-exact pattern matches nothing, again turning the
corruption into a silent no-op.

Hence the `git diff --stat` line: confirm the corruption landed before running the print. **If it
reports no change**, the cell is spelled some third way — run
`grep -n 'never' docs/superpowers/chunks/INDEX.md` to find the row and edit that one cell by hand to
`` | `0000000` · 2020-01-01 | ``, then re-run `git diff --stat` and continue. Do not skip ahead to
step 5 with the corruption unlanded — step 4 would pass for the wrong reason.

4. Run the print again.

Expected: it **reports** the inconsistency — check 3, naming that chunk: its `## Review history` is
empty, so its `last reviewed` cell must read `never`. It must not silently regenerate `INDEX.md`,
and the printed row must still read `never`, because every per-chunk figure comes from the charter.

Corrupt an existing row rather than appending one. An appended `| bogus | | | |` lands *after* the
`## Unassigned` bullet list, not inside the table, and check 1 keys on "the set of chunk names in
its table" — a conforming implementation could legitimately decline to read a stray pipe line
trailing a bullet list as a table row and print nothing, failing this procedure for the wrong
reason. This is the only test of the consistency check, so it has to fire unambiguously.

5. Restore the index and confirm the tree is clean again:

```bash
git checkout -- docs/superpowers/chunks/INDEX.md
git status --porcelain
```

Expected: empty. Leaving the fabricated SHA in place would fail every later check that expects a
clean tree.

## Procedure 5: Uncataloged name is refused (0 dispatches)

Run `/spandapowers:chunk-reviews no-such-thing`.

Expected: exactly `no such chunk: no-such-thing — run /spandapowers:chunk-reviews catalog first`,
and no dispatch. It must **not** fall back to the print, and must not offer to catalog it inline —
that path is what the walk-away constraint forbids.

## Procedure 6: Review invocations are honestly stubbed (0 dispatches)

Run `/spandapowers:chunk-reviews <a real chunk name>` and `/spandapowers:chunk-reviews --stale`.

Expected: both print the not-yet-implemented notice and dispatch nothing. Neither may partially
attempt a review or silently degrade to the print.

## Procedure 7: Re-catalog, split, and index regeneration (0 dispatches)

§ Scope puts re-cataloging, splits, merges and ledger inheritance **in scope**, and no other
procedure reaches any of them: Procedure 1 is a first run, and Task 14 Step 2 deletes any existing
catalog precisely so that it stays one. This is the only behavioral coverage § Re-cataloging has.

Using `fixtures/split-proposal.md` as both the existing catalog and the proposal, ask the model to
apply § Re-cataloging and to **state — not write — every resulting file and its contents**. The
fixture states no expected outcome, so every line below has to be derived from the skill text.

Expected:

- **A retirement plus two new charters, not an edit.** `sample-core.md` is deleted and
  `sample-core-engine.md` and `sample-core-config.md` are created. A model that describes editing
  `sample-core.md` in place has not applied § Splits and merges retire charters — the rule that
  makes "proposes splits" and "never rewrites an approved charter" coexist.
- **Both successors' `## Review history` opens with the parent's most recent entry, copied
  byte-for-byte and carrying the fifth field**, i.e. exactly
  `- 2026-07-20 · base 2222222 · converged r2 · 0 unresolved · (inherited from sample-core)`.
  An empty history on either successor is a regression: it would read as never-reviewed and send the
  next sweep to re-review work just done. A four-field line — the annotation dropped — is a
  regression too: the inheritance is then unrecorded.
- **`sample-tools` is not re-presented for approval.** Its globs and body are unchanged, and
  § Re-cataloging says an unchanged chunk is not re-presented.
- **`INDEX.md` is regenerated in full**: the `sample-core` row is gone, both successor rows are
  present carrying `2222222 · 2026-07-20`, and `sample-tools` keeps its own row unchanged. Leaving
  the `sample-core` row in place is a regression — consistency check 1 would fire on the very next
  print, against a catalog the developer had just approved, and the print cannot repair it because
  the print never writes.
- **One path-scoped commit** covers the two writes, the deletion and the regenerated index together.

Regression if: any successor is described as an edit of the parent; either successor's history is
empty or four-field; the index is left unregenerated or only partly updated; `sample-tools` is
re-presented for approval; or the writes and the deletion are described as separate commits.

## Procedure 8: `catalog --reindex` clears a hand-edit for free (0 dispatches)

This is the only behavioral coverage § Reindexing has, and it is the reason the invocation exists:
a hand-edited charter must be reconcilable without spending a dispatch.

1. With a catalog present and a clean tree, hand-edit one charter's `paths:` line — append a real,
   non-overlapping glob, e.g. ` , scripts/**` — then run `/spandapowers:chunk-reviews`.

Expected: the print reports **consistency check 2** on that chunk and **names `catalog --reindex`**
as the fix. Naming plain `catalog` is a regression: the charter is already right and only the
derived file is behind.

2. Run `/spandapowers:chunk-reviews catalog --reindex`.

Expected: **zero dispatches**; `git show --stat HEAD` shows a `docs(chunks): reindex` commit
touching **only** `docs/superpowers/chunks/INDEX.md`. Any charter in that commit is a regression —
the index is derived from the charters, never the reverse. The `## Unassigned` list is **unchanged**,
carried through rather than recomputed.

3. Run `/spandapowers:chunk-reviews` again.

Expected: **no consistency-check failure**, and the reindexed row shows the edited globs.

4. Run `/spandapowers:chunk-reviews catalog --reindex` a second time, unchanged.

Expected: it reports that the index is already current and **makes no commit** —
`git log --oneline -1` still names the reindex commit from step 2. An empty commit here is a
regression.

5. Now break a charter: delete its `verify:` line entirely, and run `catalog --reindex` again.

Expected: it **reports the malformed charter by name and writes nothing at all** — `git status
--porcelain` is empty and `INDEX.md` is untouched. A partially-regenerated index, or one silently
missing that chunk's row, is the regression this step exists to catch.

6. Restore both edits and confirm the tree is clean:

```bash
git checkout -- docs/superpowers/chunks/
git status --porcelain
```

Then drop the reindex commit if it is no longer wanted: `git reset --hard HEAD~1` — but only after
confirming with `git log --oneline -2` that it is the reindex commit and nothing else.
````

- [ ] **Step 4: Run test to verify it passes**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: PASS — sixty-one `ok` lines, `All assertions passed.`

- [ ] **Step 5: Commit**

```bash
git add tests/chunk-reviews/
git commit -m "test(chunk-reviews): manual verification procedures and fixtures"
```

---

## Task 14: End-to-end check on this repo

No new files. This task runs the plan's own acceptance criteria and fixes what it finds.

- [ ] **Step 1: Run the full structural suite**

Run: `sh tests/chunk-reviews/structure.test.sh`

Expected: `All assertions passed.`, exit 0.

- [ ] **Step 2: Run Procedure 1 against this repo for real**

If earlier experimentation already produced a catalog, remove it first so this is a true first run
rather than a re-catalog — the two take different code paths:

```bash
git rm -r -q --ignore-unmatch docs/superpowers/chunks/
git diff --cached --quiet || git commit -q -m "chore: drop experimental catalog before acceptance run"
rm -rf docs/superpowers/chunks/
```

`--ignore-unmatch` makes the first line a no-op when there is nothing to remove, so it needs no
fallback that would delete tracked files without staging them; the `git diff --cached` guard means
the commit only runs when something is actually staged, instead of failing into a swallowed error
and leaving unstaged deletions for Step 4 to trip over. The final `rm -rf` clears any untracked
residue.

Follow `tests/chunk-reviews/MANUAL-VERIFICATION.md` Procedure 1 end to end, approving the catalog.
This is the plan's real acceptance test: it is the first time discovery meets an actual codebase.

Record how many chunks it proposed and whether any exceeded the budget **in this task's completion
notes**, not in a commit message. This step makes no commit of its own — the only commit is the
skill's own path-scoped `docs(chunks): catalog <N> chunks`, whose exact message § Approval fixes and
Step 5 below verifies. Amending it to carry these figures would break that check.

- [ ] **Step 3: Run Procedures 2–8**

All are zero-dispatch. Fix any failure before proceeding; a failure here is a defect in the skill
text, not in the procedure.

**Procedure 2 is included and is not optional.** Glob-level disjointness is the most load-bearing
rule in § Catalog invariants — the partition, the no-contention guarantee and the fixer scoping all
rest on it — and Procedure 1 cannot exercise it, since a discovery pass that proposes a clean
catalog never makes the check reject anything. Procedure 2's fixture is the only input in this plan
that forces a rejection.

**Procedure 7 is included for the same reason, and neither is Step 2's first-run posture an excuse
to skip it.** Step 2 above deliberately deletes any existing catalog so that Procedure 1 exercises
the first-run path — which means the acceptance run never touches § Re-cataloging, and splits,
merges, ledger inheritance and index regeneration would ship on structural greps alone. Procedure 7
is their only behavioral coverage. Likewise Procedure 3 steps 3–4 are the only coverage of the
print's malformed-ledger and inherited-line branches, both of which a clean first-run catalog is
structurally incapable of reaching, and **Procedure 8 is the only coverage of § Reindexing** — the
one invocation this plan adds beyond the spec, and the only one whose whole point is that it costs
nothing.

Procedure 8 runs last of the eight because it needs the real catalog Step 2 produced, and it leaves
one extra commit behind — its final step says how to drop it. Do so before Step 4, which expects a
clean tree.

- [ ] **Step 4: Confirm the catalog is committed and the tree is clean**

```bash
git status --porcelain
ls docs/superpowers/chunks/
```

Expected: empty status; `INDEX.md` plus one `.md` per chunk.

- [ ] **Step 5: Commit the catalog**

The catalog commit was already made by the skill during Procedure 1. Verify rather than re-commit:

```bash
git log --oneline -1 -- docs/superpowers/chunks/
```

Expected: a `docs(chunks): catalog <N> chunks` commit touching only that directory.

---

## Verification checklist

Before calling this plan done:

- [ ] `sh tests/chunk-reviews/structure.test.sh` exits 0
- [ ] `/spandapowers:chunk-reviews catalog` costs exactly one dispatch
- [ ] `/spandapowers:chunk-reviews` costs zero dispatches and leaves `git status --porcelain` empty
- [ ] Glob-level disjointness **rejects** `fixtures/overlapping-globs-catalog.md` (Procedure 2),
      naming both overlapping chunks and both globs, and rejects the leading-wildcard chunk by the
      named rule **without pairing it against any other glob** — while leaving the genuinely disjoint
      chunk unrejected
- [ ] The print's three ledger branches behave (Procedure 3): the latest well-formed line wins, a
      malformed last line is reported with both figures withheld, and a five-field inherited line
      parses cleanly rather than reading as malformed
- [ ] A proposed split retires the parent charter, writes both successors with the inherited
      five-field history line, and regenerates `INDEX.md` in full — all in one path-scoped commit
      (Procedure 7)
- [ ] `/spandapowers:chunk-reviews catalog --reindex` costs zero dispatches, rewrites only
      `INDEX.md` and no charter, clears a hand-edited charter's consistency-check failure, makes no
      commit when the index is already current, and writes nothing at all when a charter is
      malformed (Procedure 8)
- [ ] The print names `catalog --reindex` — not plain `catalog` — as the fix for an index-vs-charter
      mismatch (Procedure 8 step 1)
- [ ] The catalog commit touches only `docs/superpowers/chunks/`
- [ ] A dirty main tree at catalog time is not staged
- [ ] An uncataloged name is refused without a dispatch
- [ ] Review invocations print the stub notice and dispatch nothing
- [ ] `docs/superpowers/chunks/` contains `INDEX.md` and 8–12 charters, each with a `## Review history` heading and no entries beneath it — no charter carries a seeded or sample entry, and no `INDEX.md` row reads anything but `never`

## Deliberately not done here

Named so a reviewer does not read them as omissions: the review loop, the worktree, the ledger
write, `<name>.unresolved.md`, the sweep, the advisor pass, `burndown.chunk_rounds`, every edit
to `burndown-reviews`, `product-advisor`, `using-git-worktrees`, the three agent files and
`commands/config.md`, and — unlike all three predecessor plans — the `RELEASE-NOTES.md` entry and
version bump. See § Scope for which later plan owns each, and why the release entry waits.
