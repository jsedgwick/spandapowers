# `/backlog` Browsing and Whole-Document Tracking — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use spandapowers:subagent-driven-development (recommended) or spandapowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship a zero-dispatch `/backlog` command that browses product-backlog items and whole documents together, plus a document index that self-registers and surfaces topic-matched prior art at brainstorm run-start.

**Architecture:** One new skill (`skills/backlog/SKILL.md`) owning four modes — `browse`, `surface`, `register`, `reconcile` — with a thin command delegating to it. A new `docs/superpowers/doc-index.md` holds one line per document plus a `## Declined` block. Three existing skills gain call sites; the config surface gains two enumerated rows. No subagent dispatch in any mode.

**Tech Stack:** Markdown skill and command files, `git` plumbing (`hash-object`, `log --diff-filter=A`), POSIX `grep`/`ls`, and the repo's existing `tests/skill-triggering/` headless-Claude harness (bash + `jq`).

**Spec:** `docs/superpowers/specs/2026-07-27-backlog-browsing-and-doc-index-design.md` — authoritative. This plan cites section numbers rather than duplicating expository prose; the spec is committed in-repo and every engineer has it. Where a rule is load-bearing and easy to get subtly wrong (exact commands, exact table rows, exact clause edits), the plan reproduces it in full.

---

## What this plan does NOT create

Do not create `docs/superpowers/doc-index.md`. Spec § "Error handling": a missing index is treated as empty and **reconcile offers to create it**; it is never scaffolded empty. Creating it as part of implementation would ship an empty file that the very first `/backlog` invocation is specified to offer to populate.

Do not touch `docs/superpowers/product-backlog.md`. Spec § "Out of scope": no `observed:` backfill. PB-0004 was already closed at the spec-review gate — closing it again would be a second write to a `done` entry (spec § "Closing PB-0004 itself").

## Test-tier reality — read before Task 13

The spec's § "Testing" describes tier 1 as free fixture tests over "pure functions of file content". That is only partly achievable, and the plan is built to what is actually true:

**The entire implementation is markdown.** `skills/backlog/SKILL.md` is prose instructing the host agent; there is no parser, ranker or reconciler in code to unit-test. Therefore:

- **Genuinely mechanical, tier-1 testable:** the inbound-count pipeline (an exact `grep` command the spec pins), the reconcile set difference over paths, the rename pairing, and the declined-fingerprint expiry (`git hash-object`). These are shell operations over fixture trees and are asserted by a shell script.
- **Agent behaviour, live tier only:** field parsing, malformed-row recovery, importance ordering, relevance banding, collapse arithmetic. A fixture cannot assert these because nothing but a host agent executes them.

Task 13 builds the first group. Task 14 builds the second. The spec's tier-1 bullets for parsing, importance ordering and collapse arithmetic are consequently **implemented as live-tier assertions, not fixture assertions** — a deliberate, stated deviation from § "Testing", not an omission.

**No clean baseline exists** (spec § "Testing", pre-existing baseline caveat): `package.json` has no `scripts` and the suite is largely paid headless sessions. Capture one before Task 14 if you want to distinguish new failures from pre-existing ones.

---

## File Structure

| File | Action | Responsibility |
|---|---|---|
| `config/spandapowers.md` | modify | Two `limits` rows, two `Recognized values` rows, per-key prose |
| `commands/config.md` | modify | `scaffold` emits the two new keys |
| `skills/backlog/SKILL.md` | create | All four modes, the index schema, the ranking rules |
| `commands/backlog.md` | create | Thin delegator; routes `index <path>` to `register` |
| `skills/product-advisor/SKILL.md` | modify | `observed:` increment + entry-body carve-out |
| `skills/brainstorming/SKILL.md` | modify | Five edits (run-start, step 6, step 8.1, step 9, step 10 ×3) |
| `skills/writing-plans/SKILL.md` | modify | Two edits (plan-save `register`, Handoff commit broadening) |
| `tests/backlog/fixtures/` | create | Fixture trees for the mechanical checks |
| `tests/backlog/run-fixture-tests.sh` | create | The mechanical tier-1 runner |
| `tests/skill-triggering/run-test.sh` | modify | Optional output-content assertion |
| `tests/backlog/live/` | create | Live-tier prompts and expectations |

`skills/backlog/SKILL.md` is built across Tasks 2–8, one section per task, each committing. It is one file because the four modes share the parse and the ranking function (spec § "Mode boundaries"); splitting them would duplicate both.

---

### Task 1: Config surface

**Files:**
- Modify: `config/spandapowers.md`
- Modify: `commands/config.md`

- [ ] **Step 1: Write the failing check**

Create `tests/backlog/check-config-rows.sh`:

```bash
#!/usr/bin/env bash
# Asserts the two new config rows land in all four required touch points.
# Spec § "Configuration" / "Touch points".
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CFG="$ROOT/config/spandapowers.md"
CMD="$ROOT/commands/config.md"
fail=0
check() { # description, file, pattern
  if grep -qE "$3" "$2"; then echo "  ok: $1"; else echo "  FAIL: $1"; fail=1; fi
}
echo "config/spandapowers.md:"
check "backlog_surfacing in limits table"      "$CFG" '^\| *`?backlog_surfacing`? *\| *`?enabled`? *\|'
check "backlog_registration in limits table"   "$CFG" '^\| *`?backlog_registration`? *\| *`?enabled`? *\|'
check "backlog_surfacing recognized values"    "$CFG" 'backlog_surfacing.*exactly.*enabled.*disabled'
check "backlog_registration recognized values" "$CFG" 'backlog_registration.*exactly.*enabled.*quiet.*disabled'
check "backlog_registration prose explains quiet" "$CFG" '`quiet`'
echo "commands/config.md:"
check "scaffold mentions backlog_surfacing"    "$CMD" 'backlog_surfacing'
check "scaffold mentions backlog_registration" "$CMD" 'backlog_registration'
exit $fail
```

```bash
chmod +x tests/backlog/check-config-rows.sh
```

- [ ] **Step 2: Run it to verify it fails**

Run: `./tests/backlog/check-config-rows.sh`
Expected: seven `FAIL:` lines, exit status 1.

- [ ] **Step 3: Add the two rows to the `limits` table**

In `config/spandapowers.md` § `## limits`, extend the existing table so it reads:

```markdown
| key                  | value          |
|----------------------|----------------|
| burndown.rounds      | 7              |
| burndown.stages      | spec,plan,impl |
| advisor.stages       | spec,plan,impl |
| workflow_escalation  | enabled        |
| backlog_surfacing    | enabled        |
| backlog_registration | enabled        |
```

- [ ] **Step 4: Add the per-key prose**

After the `workflow_escalation` paragraph in the same section, add:

```markdown
**`backlog_surfacing`** — whether `brainstorming` surfaces topic-matched documents and backlog
items at run start. `disabled` turns off that surfacing only; the `/backlog` command itself is
always available, because invoking it is the explicit request.

**`backlog_registration`** — whether documents self-register into `docs/superpowers/doc-index.md`
when `brainstorming` writes a spec or `writing-plans` writes a plan, and whether a supersession
prompt fires on a strong topic match.

- `enabled` — register, and ask once on a strong match. In a non-interactive run (`claude -p`,
  cron) this degrades to `quiet` automatically: there is nobody to answer a prompt.
- `quiet` — register, never prompt. Supersession is marked by hand while browsing. Choose this if
  the prompt is unwelcome but you still want the index.
- `disabled` — do not register at all. `/backlog`'s reconcile pass becomes the only route into the
  index.

`quiet` exists so that being annoyed by the prompt does not cost you the index.
```

- [ ] **Step 5: Add the two `Recognized values` rows**

In `config/spandapowers.md` § `### Recognized values`, extend the table:

```markdown
| `backlog_surfacing` | exactly `enabled` or `disabled` |
| `backlog_registration` | exactly `enabled`, `quiet`, or `disabled` |
```

- [ ] **Step 6: Update the scaffold list**

In `commands/config.md` § `## `scaffold` argument`, after the existing description, add:

```markdown
The emitted key list must stay in sync with `config/spandapowers.md` § "Recognized values". As of
2026-07-27 that is: `reviewer-a`, `reviewer-b`, `fixer`, `implementer`, `task-reviewer`,
`research-delegate`, `advisor`, `burndown.rounds`, `burndown.stages`, `advisor.stages`,
`workflow_escalation`, `backlog_surfacing`, `backlog_registration`.
```

- [ ] **Step 7: Run the check to verify it passes**

Run: `./tests/backlog/check-config-rows.sh`
Expected: seven `ok:` lines, exit status 0.

- [ ] **Step 8: Verify the dispatch arithmetic is untouched**

Run: `grep -n '72' commands/config.md`
Expected: the existing `= **72**` line and its exclusion note, unchanged. Spec § "Configuration": this feature adds zero dispatches, so the figure must not move.

- [ ] **Step 9: Commit**

```bash
git add config/spandapowers.md commands/config.md tests/backlog/check-config-rows.sh
git commit -m "feat(config): backlog_surfacing and backlog_registration rows"
```

---

### Task 2: `skills/backlog/SKILL.md` — frontmatter, overview, and the data layer

**Files:**
- Create: `skills/backlog/SKILL.md`

- [ ] **Step 1: Write the frontmatter and overview**

```markdown
---
name: backlog
description: "Browse the product backlog and the document index together, and keep the index honest. Four modes — browse (the /backlog command), surface (topic-matched prior art at brainstorm run-start), register (self-registration when a spec or plan is written), reconcile (filesystem-vs-index diff). Zero subagent dispatch in every mode."
---

# Backlog

## Overview

One command over two nouns: product-backlog items (`PB-NNNN`) and whole documents. Browsing is
free, read-mostly and conversational; every write is an explicit action you took or accepted.

**Zero dispatch, absolutely.** No mode makes a `Task` call. Matching is host reasoning over files
already in context — the same posture `commands/config.md` takes: *"Do not 'improve' it by
dispatching an agent."* This is what makes the command cheap enough to be a habit rather than a
considered action, which is the entire point.

**Spec:** `docs/superpowers/specs/2026-07-27-backlog-browsing-and-doc-index-design.md` is
authoritative. This file is the operational checklist.

## Modes

| Mode | Input | Output | Writes? |
|---|---|---|---|
| `browse` | optional query string | printed listing, then open conversation | only via an explicit accepted action |
| `surface` | topic string | ≤3 docs + ≤3 items, or nothing | **no file write** — a yes sets `PB-NNNN` in run state; the caller writes `Promoted-from:` later |
| `register` | path, keywords, hook, predecessor path (may be *none*) | one appended or updated index line | yes, ridden on the caller's commit |
| `reconcile` | none | diff report plus offers | only on acceptance |
```

- [ ] **Step 2: Write the index schema section**

Append:

````markdown
## The index file

`docs/superpowers/doc-index.md`. Created on first write by `reconcile`; **never scaffolded empty**.

```markdown
# Document Index

One line per document under `docs/`. Never content — the document is the content.
Status: `live` | `done` | `superseded-by <path>`

| path | status | keywords | hook | checked |
|---|---|---|---|---|
| docs/superpowers/specs/2026-07-24-self-actuating-backlog-design.md | live | backlog, decisions, promotion, triage | Decision lifecycle for PB items | |
```

A markdown table with unaligned pipes: it renders correctly and each document is exactly one line,
so it diffs cleanly. **A pipe inside `keywords` or `hook` is escaped `\|`** — both are free text and
the same rule governs both.

**Fields**

- `path` — repo-relative. The unique key.
- `status` — `live`, `done`, or `superseded-by <path>`. A `superseded-by` target that is itself
  superseded is followed **one hop only** when reporting; chains are never resolved transitively.
  `done` means the document's subject is finished and it is now history — a shipped plan, a closed
  spike — worth keeping, not worth resurfacing. It is set **only by hand**, from the browse
  conversation's mark-done action; nothing sets it automatically, because nothing can tell from the
  filesystem that a document's work is over.
- `keywords` — comma-separated, written by whoever registered the document.
- `hook` — one line, **≤80 characters**. Never content.
- `checked` — a date, or empty. Set when a zero-inbound **`live`** document is confirmed still live.
  Meaningless on a `done` or `superseded-by` row (both are already out of the bare view) and left
  empty there.

`superseded-by` targets a document path, never a directory. Superseding a whole directory is
recorded one line per document.

**Every date this feature writes is obtained by running `date +%Y-%m-%d`, never recalled** — the
same discipline `product-advisor` applies to `current_date`.
````

- [ ] **Step 3: Write the `## Declined` block section**

Append:

````markdown
### The `## Declined` block

A second, smaller block at the foot of the same file holds offers the user declined. These are
explicitly *not* indexed documents — no keywords, hook or status, only a path, the **kind** of
offer declined, a decline date, and (for the one kind whose file still exists) a fingerprint.

```markdown
## Declined

| path | kind | declined | fingerprint |
|---|---|---|---|
| docs/README.opencode.md | unindexed | 2026-07-27 | 9f1e7c2ab3d84f60c5a1e0d7b28f4c6390ae51d2 |
| docs/plans/2025-09-01-removed-plan.md | missing | 2026-07-27 | |
| docs/plans/2025-11-22-opencode-support-design.md | dangling-target | 2026-07-27 | |
```

`kind` is exactly one of `unindexed`, `missing`, `dangling-target` — one per reconcile offer.

**Only `unindexed` carries a fingerprint**, because it is the only kind whose path names a file
that exists. The other two are declines *about a path that is gone*, and a deleted file cannot be
hashed. For those two the fingerprint cell is empty and the decline holds **until the path
reappears**.

A path may appear in the index **or** in `## Declined` under kind `unindexed`, never both; indexing
a declined path removes its `unindexed` row. The other two kinds are declines about rows already in
the index and coexist with them.

**Parse boundary — get this right or the command warns on every invocation.** The index table's
parse **terminates at the first `##` heading**. Rows below `## Declined` are parsed under the
declined schema (4 columns), never under the index schema (5 columns). Without this an ordinary
declined row reads as a malformed index line and warns every single time.
````

- [ ] **Step 4: Write the indexable-set and inbound-count section**

Append:

````markdown
## What is indexable

Every `.md` under `docs/`, minus exactly three exclusions:

1. `*.context.md` — derived by the burndown pass;
2. `docs/superpowers/product-backlog.md` — the other noun, not a document;
3. `docs/superpowers/doc-index.md` — itself.

**Not configurable.** Documents outside `docs/` (root `README.md`, `CLAUDE.md`) are out of scope.

## Inbound reference count

Computed at read time, **never stored** — a stored count goes stale on every edit of any document;
a computed one cannot. This is why there is no `inbound` column. It is the sole ordering key of the
bare view's document section, so it is pinned exactly, in four parts:

1. **What is matched** — the **repo-relative path** as it appears in the `path` column, as a literal
   substring. Never the bare filename: filenames repeat across `plans/` and `specs/`, and a
   bare-filename match would credit the wrong document.
2. **Self-references do not count.** A document naming its own path is not an inbound reference.
3. **Every `.md` under `docs/` is a source** — including files excluded from the index — with
   **exactly one exception, `docs/superpowers/doc-index.md` itself**. A `*.context.md` citing a
   spec, or `product-backlog.md` citing one in a `resolution:` line, is a real inbound reference.
   The exclusion list governs what is *indexed*, not what can *refer*. The index is the one file
   that cannot refer, because it is a **registry, not a reference**: every indexed path appears
   verbatim in its own `path` column, so counting it as a source would give every document an
   inbound count of at least 1 and permanently empty the orphan block.
4. **Distinct source files, not occurrences.** A plan citing one spec eleven times is one inbound
   reference. `grep -roh` returns occurrences and is the wrong tool.

Per indexed path:

```bash
grep -rl --include='*.md' -F -- "<path>" docs/ \
  | grep -vxF -- "<path>" \
  | grep -vxF docs/superpowers/doc-index.md \
  | wc -l
```

`-l` gives distinct files; `-F` on the first grep keeps the path's dots literal; the two `grep -vxF`
filters drop the self-match and the registry and are themselves `-F` (fixed-string) and `-x`
(whole-line), so the path is never read as a regex — a plain `grep -v "^<path>$"` would treat its
dots as wildcards.

**Known limitation, and it is measured rather than hypothetical.** Literal-substring counting is
inflated by meta-documents: a document whose job is to *discuss* other documents credits every path
it cites. Across three drafts of the design spec the count read 20, then 12, then 8, purely because
each draft enumerated more paths. **Naming an orphan destroys its orphan status.** So inbound count
is a **heuristic prompt to look, not proof of abandonment** — which is exactly why the `checked`
action exists: the user, not the count, decides whether a document is still live.
````

- [ ] **Step 5: Verify the structure**

Run:
```bash
grep -c '^## ' skills/backlog/SKILL.md
grep -n 'grep -vxF docs/superpowers/doc-index.md' skills/backlog/SKILL.md
grep -n 'terminates at the first' skills/backlog/SKILL.md
```
Expected: at least 4 `##` headings; the registry-exclusion filter present; the parse-boundary rule present.

- [ ] **Step 6: Commit**

```bash
git add skills/backlog/SKILL.md
git commit -m "feat(backlog): index schema, declined block, inbound counting"
```

---

### Task 3: `skills/backlog/SKILL.md` — ranking

**Files:**
- Modify: `skills/backlog/SKILL.md`

- [ ] **Step 1: Append the ranking section**

````markdown
## Ranking

Two modes over **one shared set of ordering keys**. The importance keys are identical in both
modes; **the layout is not.** Query mode interleaves the two nouns under relevance bands. Bare mode
has no relevance signal to interleave by, so it segments them into blocks ordered by those same keys.

### Relevance bands

Relevance is host judgement with no score, so it cannot be a sort key and cannot produce a
well-defined tie. Instead assign each candidate row to exactly one of **two named bands**, and the
bands — not a number — are the primary order:

| Band | Test |
|---|---|
| `direct` | The row **is about** the query. |
| `related` | The row **bears on** the query without being about it. |

All `direct` rows print above all `related` rows. **Within a band**, the importance ordering below
applies strictly. Anything you would not put in either band is below the **relevance floor** and is
**not printed at all** — there is no third band and no ranked-last tail.

Two bands, not five: "is about it" versus "bears on it" can be defended consistently across
sessions, which is what makes the ordering reproducible. A finer scale would be invented precision.

### Importance

**Items** — decision bucket, then `observed` descending, then age descending, then `PB-NNNN`
ascending.

| Rank | Bucket |
|---|---|
| 1 | `promoted-now` |
| 2 | `promoted` |
| 3 | `undecided` |
| 4 | `kept-open` (collapses to a count) |

`done` and `wontfix` are hidden unless `--all`.

**Documents** — inbound count ascending (zero first), then age descending, then path ascending.
Non-`live` documents are excluded from the bare view.

**`checked` is not an ordering key in the bare view** — it *partitions*: checked orphans collapse
into a count line rather than sorting lower. It becomes an ordering key only under `--all`, where
those rows are expanded back inline; there, at equal inbound count, `checked` empty prints before
`checked` set.

**Age** — for both nouns, days since the document's or entry's date. A document's date is the
`YYYY-MM-DD` **filename prefix** where the filename has one; where it does not, fall back to the
file's first-commit date:

```bash
git log --diff-filter=A --format=%ad -1 -- <path>
```

If neither resolves — an untracked file with an undated name — the document **sorts last within its
inbound-count group**, above only the path tiebreak. There is deliberately no date column in the
index: a stored date would be a second thing to keep true, and both sources here are already
authoritative.

The trailing id/path key exists so the order is **total**. Every key above it can tie, and two runs
of the same query must print the same order or the output stops being trustworthy.

**Across the two nouns, within one band: items print before documents.** Their importance keys are
different scales and are not comparable; the tie-break is that an item is an undischarged decision
and a document is a reference. Interleaving therefore happens *between* bands — a `direct` document
outranks a `related` item — not inside one.
````

- [ ] **Step 2: Verify**

Run: `grep -nE 'direct|related|total|items print before documents' skills/backlog/SKILL.md | head`
Expected: both band names, the totality statement, and the cross-noun rule all present.

- [ ] **Step 3: Commit**

```bash
git add skills/backlog/SKILL.md
git commit -m "feat(backlog): relevance bands and importance ordering"
```

---

### Task 4: `skills/backlog/SKILL.md` — browse mode and arguments

**Files:**
- Modify: `skills/backlog/SKILL.md`

- [ ] **Step 1: Append the arguments section**

````markdown
## `browse` mode

### Arguments

Four **mutually exclusive forms**, plus one **modifier that composes with the listing forms**:

| Argument | Kind | Effect |
|---|---|---|
| *(none)* | form | Bare view. |
| free text | form | Query mode. |
| `PB-0012` | form | That one item in full — stored `value` and `suggestion` prose. |
| `index <path>` | form | Index one document by hand: invoke `register` for that path, prompting for keywords and hook. |
| `--all` | modifier | Expand every collapsed line, and include `done` / `wontfix` items and `done` / superseded documents. |

A bare `PB-NNNN` is read as the lookup form, never as query text. To search for the literal string,
use it inside a longer phrase (`/backlog what happened to PB-0012`), which is free text. A first
word of exactly `index` followed by a path is the index form; anything else is free text.

**What `index` accepts.** The remainder must be a path that exists under `docs/` and is in the
indexable set. Anything else — `/backlog index notes about clustering` — is treated as **free text
and runs as a query**, so the index form can never swallow a search. A nonexistent path, or one the
exclusion list covers, is refused with a one-line message and no write. An **already-indexed path
updates its row in place** — `keywords` and `hook` re-prompted, `status`, `checked` and
`superseded-by` preserved — so re-indexing is how a bad hook is fixed, and no duplicate line is
ever appended.

**Unknown or malformed id.** `/backlog PB-9999` prints one line — `no such entry: PB-9999 (highest
is PB-0015)` — and stops. `/backlog PB-12` or `/backlog PB-abc` prints `not a PB id: PB-12` and
stops. **Neither falls back to a free-text search:** silently reinterpreting a typo'd id as a search
produces a confidently wrong result, which is worse than a refusal. Neither is an error condition —
nothing is written, nothing warns.

**A `done` / `wontfix` id looks up normally, without `--all`.** `--all` governs *listings*, where
hiding closed entries keeps the view actionable; an explicit id is an explicit request for that
entry. The `resolution:` line prints with it.

**Matched fields — one definition, used by both `browse` and `surface`.** A query is matched
against, for items: the entry title, `summary:`, `value:` and `suggestion:` prose; for documents:
`path`, `keywords` and `hook`. **Nothing else** — not `origin:`, not `resolution:`, and never
document *contents*, which are not read for matching. Both modes use this same list, so a topic
that surfaces at run-start provably also finds the same rows under `/backlog`.

No `--status` or `--decision` flags. The bare view already buckets by decision and free text plus
conversation covers the rest; flags that duplicate the default view do not earn their place.
````

- [ ] **Step 2: Append the two output modes**

````markdown
### Query mode

Both nouns in one list, banded by relevance, ordered by importance within a band. Each row carries
**the fragment that actually matched, labelled with the field it came from** — for an item one of
`summary:` / `value:` / `suggestion:` (or the title), for a document one of `path` / `keywords` /
`hook`. Printing a fragment that does not contain the match makes the ordering uncheckable, so
print whichever matched field carries it.

```
PB-0011  Persist a cross-run spend history           open · undecided · obs 1 · 0d
         ↳ summary: "...so a user can tell whether turning a knob actually saved anything"
docs/superpowers/specs/2026-07-26-configurable-models-and-limits-design.md
                                                     live · 3 inbound · 1d
         ↳ keywords: "models, limits, spend, config resolution"

2 matches · 10 open items and 35 docs searched
```

**The trailing count line is required.** Without it an empty or short result is indistinguishable
from a broken read.

**Zero matches prints one honest line** — `nothing in the backlog or index touches "clustering"` —
never a padded list.

After printing, **the chat stays open. Discussion is the point of the command.**

### Bare mode

**Two segmented blocks, not one interleaved list.** Items under their decision buckets, documents
under their own heading, both ordered by the importance keys above.

```
undecided
  PB-0002  Resume an interrupted long autonomous run       obs 1 ·  3d
  PB-0011  Persist a cross-run spend history               obs 1 ·  0d

unreferenced — still live?
  docs/superpowers/plans/2026-01-22-document-review-system.md   186d
  docs/superpowers/plans/2026-05-04-burndown-reviews.md          84d
  15 more, checked
  15 more indexed, all referenced
```

Rows print the full repo-relative `path`.

Only buckets with entries print. The document section **cuts where inbound > 0** — a real cutoff,
not an arbitrary cap: at one or more inbound references there is nothing to act on, so the
remainder becomes a single count line.

`checked` **suppresses rather than reorders**, because reordering leaves every zero-inbound
document printing on every invocation forever, which is the nagging the field exists to stop.

**`--all` composes.** `/backlog --all` is the bare view with the `kept-open` bucket expanded, the
checked orphans expanded with their dates, the referenced-document tail expanded, and `done` /
`wontfix` / superseded rows included. `/backlog spend --all` is the same query with hidden statuses
restored. `/backlog PB-0012 --all` additionally prints the entry's full history lines (`origin:`,
`observed:`, `decision:`, `resolution:`) rather than just the prose.
````

- [ ] **Step 3: Verify**

Run: `grep -nE 'never falls back|cuts where inbound|stays open' skills/backlog/SKILL.md`
Expected: all three rules present.

- [ ] **Step 4: Commit**

```bash
git add skills/backlog/SKILL.md
git commit -m "feat(backlog): browse mode, arguments, and output shapes"
```

---

### Task 5: `skills/backlog/SKILL.md` — reconcile mode

**Files:**
- Modify: `skills/backlog/SKILL.md`

- [ ] **Step 1: Append the reconcile section**

````markdown
## `reconcile` mode — runs at every `/backlog` invocation

An `ls` of indexable paths diffed against index paths. **No reads of indexed document *bodies***,
so it runs unconditionally. Its one non-trivial cost is the decline check: one `git hash-object`
per `## Declined` row of kind `unindexed`, bounded by the size of that block and nothing else.
Rows of kind `missing` or `dangling-target` carry no fingerprint and cost a path existence test.

It reports three things:

```
3 docs are not indexed — index them now?
1 index line points at a path that no longer exists — remove it?
1 superseded-by target does not exist — fix it?
```

**None is auto-applied.** On acceptance, read **only the head of each file** — title, frontmatter,
opening paragraph — never the whole document.

**Reconcile never fires the supersession prompt, at any value of `backlog_registration`.** It
writes index rows, but a ten-document batch that also asked ten supersession questions would be
unusable, and the prompt's whole justification is that a *single* document write costs at most one
interruption. Supersession on a reconcile-created row is marked by hand while browsing. This holds
under `disabled` too: reconcile being the only path into the index there does not make it an
ungoverned one, because the only thing `backlog_registration` gates that reconcile could inherit is
the prompt, and reconcile never asks it.

**Existence is checked on both path columns.** `path` and the `<path>` inside `superseded-by <path>`
are equally capable of going stale, and a dangling `superseded-by` is worse: it silently hides a
`live` document behind a target that no longer exists. Offer to repoint or clear it back to `live`;
never auto-remove. **While dangling, the row is read as `live`**, so the document is never hidden.

**Renames are recognised, not re-registered.** Reconcile is a set difference over paths, so a
`git mv` presents as one missing path and one unindexed path, and accepting both offers
independently discards that document's curated `keywords`, `hook`, `status`, `superseded-by` and
`checked` — the entire hand-written value of the row. Renaming a dated spec or plan is routine, so
this is not an edge case. Therefore: **when exactly one missing path and exactly one unindexed path
are offered in the same run, offer "renamed?" as a third option**, and on acceptance **carry the
existing row forward intact**, changing only `path`. With more than one on either side the pairing
is ambiguous and no rename is offered — the two independent offers stand.

### A declined offer stays declined

Without this, reconcile re-offers the same paths on every invocation with no way to say no
permanently — the nagging identified as fatal, applied to the one mode that runs unconditionally.

- Record the declined path, **the kind**, and — for kind `unindexed` — a content fingerprint
  (`git hash-object <path>`, deterministic and dependency-free) in the `## Declined` block.
- **Kind `unindexed`: not re-offered until the file's content changes** (fingerprint mismatch). An
  edited document is a new question; an untouched one is not.
- **Kinds `missing` and `dangling-target`: not re-offered until the path reappears.** There is
  nothing to fingerprint; the absence of the path *is* the condition.
- **Dead declined rows are pruned.** Drop a `## Declined` row of kind `unindexed` whose path no
  longer exists under `docs/` — its fingerprint can never match again, and a row that can never
  fire is noise in a file people read. The other two kinds are *defined* by a missing path and are
  never pruned for it; they clear when the underlying index row is fixed or removed.
- After the first decline, the unindexed-path offer **collapses to a single count line** —
  `4 unindexed docs, previously declined`. `--all` expands it.

### First-run backfill

The first invocation in a repo offers to index every unindexed document at once — the largest
single cost in the design. Opt-in and one-time.

**The read is cheap; the writing is not.** "Head-reads only" is true and is *not* the real cost.
The actual work is synthesis: composing a defensible keyword list and a ≤80-character hook for each
document. That is one small act of judgement per document, and **judgement degrades across a long
batch** — the fortieth hook in one sitting is a worse hook than the first. Since the whole
document-matching case rests on hooks being *distilled* rather than thin, a batch that produces
tired hooks defeats the feature more thoroughly than not backfilling at all.

So **batching is the default guidance, not the fallback**: offer the backfill **ten documents at a
time, newest first**, and ask whether to continue after each batch. Taking them all at once remains
available for anyone who wants it; declining entirely is always available, and the declined-path
memory means the offer does not then nag.
````

- [ ] **Step 2: Verify**

Run: `grep -nE 'renamed\?|previously declined|ten documents at a time|never fires the supersession' skills/backlog/SKILL.md`
Expected: all four rules present.

- [ ] **Step 3: Commit**

```bash
git add skills/backlog/SKILL.md
git commit -m "feat(backlog): reconcile, rename detection, declined memory, batched backfill"
```

---

### Task 6: `skills/backlog/SKILL.md` — register mode

**Files:**
- Modify: `skills/backlog/SKILL.md`

- [ ] **Step 1: Append the register section**

````markdown
## `register` mode — at document write time

Callers: `brainstorming` step 6 (writing the spec) and `writing-plans` at its plan-save step. Both
already hold the path, the topic and a one-line hook, so the append costs nothing extra. Status is
`live`.

**One manual caller**, `/backlog index <path>`, for the document classes nothing self-registers —
idea docs, handoffs, spikes, research notes. Same mode, same rules; it differs only in that the user
is prompted for keywords and hook rather than the caller supplying them, that on an already-indexed
path it updates that row in place rather than appending, and that its predecessor path is always
*none*.

Gated by `backlog_registration`: `enabled` registers and may prompt, `quiet` registers and never
prompts, `disabled` does neither.

### The supersession prompt

Compare the new document against `live` index entries; on a strong topic match ask once, **default
No**:

```
? Does this supersede docs/.../2026-07-27-backlog-browsing-design.md
    [No, both live (default)]  [Yes]  [It extends it]
```

`It extends it` records nothing — both stay `live`. It exists so the honest answer to a related but
non-replacing document is not forced into `Yes` or a bare `No`.

**Exactly one question, about exactly one document.** Several `live` entries can match strongly at
once — a spec, its plan, and an earlier revision of the same subject all match a new spec on the
same topic. Ask about the **single strongest match only**. Other matches are left alone and can be
marked superseded by hand while browsing. **"Ask once" means once per `register` call, not once per
matching entry:** a document write must cost at most one interruption, or the prompt becomes the
thing people disable. If you cannot separate two matches by strength, **ask about neither and say so
in one line** — a coin-flip prompt is worse than no prompt.

### It must not misfire on a chain

A chain is a continuation, not a replacement. The exclusion is concrete rather than heuristic:
**skip the prompt when the match is the run's own predecessor artifact.** Both callers supply that
path as `register`'s `predecessor path` input:

- **`writing-plans`** passes the spec it is writing *from* — it knows the path because it read it.
- **`brainstorming`** passes the **originating idea or handoff document when the run was seeded from
  one**, and *none* otherwise. This is not hypothetical: idea → spec is the identical chain shape,
  nothing excludes `docs/ideas/` from the index, and the design cycle that produced this feature was
  a live instance (`docs/ideas/backlog-browsing-and-doc-tracking.md` → its spec). Without the input,
  every spec written from an idea doc would prompt to supersede the idea doc that produced it.

Any other strong match still prompts. A caller passing *none* simply has no exclusion.

### Non-interactive runs degrade `enabled` to `quiet`

The prompt is an interactive pause, and this feature is required to work in headless and cron runs
where there is nobody to answer one. Under the shipped default a `claude -p` spec write would
otherwise block or error — a violation of the governing "never block or break a run" rule. So when
the run is non-interactive, **append the index line and skip the supersession prompt**, exactly as
`quiet` does, and note the skip in one line. Nothing is lost that cannot be recovered: supersession
is markable by hand while browsing.

### Commit site differs by caller

**No new commit is created at either caller.**

- **`brainstorming`** step 6 commits the spec it writes, so the index line rides that commit.
- **`writing-plans`** does **not** commit the plan document — its "Step 5: Commit" is part of the
  plan *template*, an instruction to whoever later executes the plan — so there is no plan-save
  commit to ride. Its **Execution Handoff** is the commit site. The commit already there sits
  *inside* the advisory block and is omitted on any of three (a `No suggestions.` run, an intent
  skip, a config-gated skip); **as extended, the commit is unconditional with respect to those three
  omit conditions** and its trigger broadens from "`product-backlog.md` is dirty" to "any of the
  plan file, `doc-index.md`, or `product-backlog.md` is dirty", with the backlog folded in only if
  it too is dirty.
````

- [ ] **Step 2: Verify**

Run: `grep -nE 'single strongest match|predecessor artifact|degrade|unconditional with respect' skills/backlog/SKILL.md`
Expected: all four rules present.

- [ ] **Step 3: Commit**

```bash
git add skills/backlog/SKILL.md
git commit -m "feat(backlog): register mode, supersession prompt, chain exclusion"
```

---

### Task 7: `skills/backlog/SKILL.md` — surface mode

**Files:**
- Modify: `skills/backlog/SKILL.md`

- [ ] **Step 1: Append the surface section**

````markdown
## `surface` mode — at brainstorm run-start

Runs **after** the existing `promoted-now` launch check resolves. Ordering matters: launching a
promoted item changes the run's topic, and surfacing must match the topic the run actually proceeds
with, not the abandoned one.

Output is deliberately quiet — **at most 3 documents and 3 items**, relevance floor applied, printed
as a short block rather than the full browse layout. **On no match it prints nothing at all.**

### The item-link question

```
This looks like PB-0012 — link this brainstorm to it so the entry closes when the spec converges?
```

**One question, about one item — the same rule `register` applies to supersession.** `surface`
returns up to 3 items and several can match at once. Ask about the **single strongest match only**;
print the others as context and leave them alone. If you cannot separate two matches by strength,
**ask about neither and say so in one line**. Linking a run to two items is not meaningful — the run
produces one spec — and a run-start pause that repeats per match is the noise this is built to
avoid.

**On yes, nothing is written yet.** At run-start there is no context file to write into: it is
created by the burndown pass at `brainstorming` step 8, and its name derives from the spec basename,
which does not exist until step 6. Instead the yes **sets `PB-NNNN` in run state** — exactly what
the existing `promoted-now` launch path already does when it carries `PB-NNNN` into the invocation.
Nothing new is introduced; a second producer is added to a value the run already holds.

The `Promoted-from: PB-NNNN` line is written later, by `brainstorming`, at context-file creation
time. See Task 11 for the exact clause edits — there are **three** sites, and missing any one
silently loses the link.

### Suppression, stated signal by signal

The launch check's skip list is **not inherited wholesale**. Its carve-outs exist to stop
launch-offer recursion, which has nothing to do with showing a document, and blanket inheritance
would disable document surfacing on exactly the runs most likely to have a pre-written idea doc
holding the answer.

| Condition | Item-link question | Document surfacing |
|---|---|---|
| Downstream pipeline transition (spec → plan → impl) | skipped | skipped — the topic is already fixed and was surfaced against at its start |
| Run carries `Promoted-from:` | **skipped** — already linked to an item | **still fires** — a promoted run needs the prior art most |
| One-shot `resume-skip` marker | skipped | **still fires** — the marker suppresses one launch offer, not the run's context |
| Non-interactive run (`claude -p`, cron) | **skipped** — nobody can answer it; note the skip in one line | **still fires** — printing is not asking |
| `backlog_surfacing = disabled` | skipped | skipped |
| `backlog_registration = disabled` | unaffected | unaffected |

Only the fifth row is a whole-feature off switch. The rest are per-signal, because the two signals
fail differently: **a redundant item-link question is noise; a withheld document is the failure this
design exists to prevent.**
````

- [ ] **Step 2: Verify**

Run: `grep -nE 'sets `PB-NNNN` in run state|still fires|prints nothing at all' skills/backlog/SKILL.md`
Expected: the run-state rule, the per-signal table, and the silent-on-no-match rule all present.

- [ ] **Step 3: Commit**

```bash
git add skills/backlog/SKILL.md
git commit -m "feat(backlog): surface mode and per-signal suppression"
```

---

### Task 8: `skills/backlog/SKILL.md` — remaining write paths, errors, commits

**Files:**
- Modify: `skills/backlog/SKILL.md`

- [ ] **Step 1: Append the remaining write paths**

````markdown
## Remaining write paths

**Browsing never mutates.** Every write is an explicit action taken or accepted.

### `checked` — marking an orphan reviewed

Stamps the current date on a zero-inbound `live` document confirmed still live. That **removes it
from the bare view's unreferenced list**, folding it into the `N more, checked` count line until
`--all` expands it. **Suppression, not demotion** — otherwise marking it changes nothing the user
can see.

### Applying a decision — from the browse conversation

"Dismiss PB-0009, it's covered by the config work" sets `status: wontfix` with the stated reason as
`resolution:`. Document-side equivalents are mark-superseded and mark-done.

These **reuse the transition table** in `docs/superpowers/specs/2026-07-24-self-actuating-backlog-design.md`
§ "The decision question sets". **`/backlog` applies existing transitions; it defines none**, and it
never drives the batched `AskUserQuestion` sweep — that stays `product-advisor`'s.

## Commits

`/backlog` has no parent, so it self-commits exactly as standalone `product-advisor` does — **only
if a file actually changed**, and only after the action that changed it. **A pure browse commits
nothing.** A failed commit is non-fatal: report it and continue; the files are written.

## Error handling

Governing rule, inherited from `product-advisor`: **this can never block or break a run.** Every
failure degrades to a note and continues.

| Failure | Behavior |
|---|---|
| `doc-index.md` missing | Treated as empty; reconcile offers to create it. Never scaffolded empty. |
| `product-backlog.md` missing | Treated as empty. |
| Malformed index line | Skip that line, warn naming it, keep the rest — per-row fallback, matching config resolution. |
| Index path points at a deleted file | Reported by reconcile with a remove offer. Never auto-removed. |
| `superseded-by` target does not exist | Reported with a repoint-or-clear offer. The row reads as `live` meanwhile, so the document is never hidden behind a dangling target. |
| Malformed row in `## Declined` | Drop that row — the offer becomes live again. Warn naming it. A lost decline costs one offer; a crash costs the command. A well-formed declined row is **never** reported as a malformed index line. |
| Supersession prompt reached in a non-interactive run | Degrade `enabled` to `quiet`: register, skip the prompt, note it in one line. Never block, never error. |
| Missing `observed:` / `decision:` | Read as `1 · <origin date>` / `undecided`. No warning — absence is normal. |
| Duplicate index lines for one path | First wins; warn naming the path. |
| `index <path>` names a path not under `docs/` | Refuse with a one-line message. Nothing is written. |
| `index <path>` names an excluded path | Refuse with a one-line message. Nothing is written. |
| Self-commit fails | Non-fatal. Report; files are written and can be committed by hand. |
| Surfacing fails at brainstorm run-start | One-line note, brainstorm continues. Surfacing is never load-bearing. |
| `register` fails mid-run | One-line note; the spec or plan commit proceeds without the index line. Reconcile catches it later. |

The last row is the safety net that makes self-registration acceptable: **a missed registration is
always recoverable**, because reconcile independently rediscovers it from the filesystem.
````

- [ ] **Step 2: Verify the whole skill file is coherent**

Run:
```bash
wc -l skills/backlog/SKILL.md
grep -c '^## ' skills/backlog/SKILL.md
head -4 skills/backlog/SKILL.md
```
Expected: valid YAML frontmatter with `name: backlog`; roughly 9–11 `##` sections; no `TODO`/`TBD`.

Run: `grep -nE 'TODO|TBD|FIXME' skills/backlog/SKILL.md || echo "no placeholders"`
Expected: `no placeholders`.

- [ ] **Step 3: Commit**

```bash
git add skills/backlog/SKILL.md
git commit -m "feat(backlog): checked, decisions, commits, error handling"
```

---

### Task 9: `commands/backlog.md`

**Files:**
- Create: `commands/backlog.md`

- [ ] **Step 1: Write the command**

```markdown
---
description: "Browse the product backlog and the document index together — items and documents ranked in one place. Read-only by default, conversational after the print. Costs zero subagent dispatches."
---

Invoke the `spandapowers:backlog` skill in `browse` mode, passing whatever argument was typed.

**Do not dispatch any subagent for this — no Task tool call, no model invoked.** This command is
pure read plus print plus conversation, and that is what makes it usable as a habit rather than a
considered action. Do not "improve" it by dispatching an agent to explain the output. This is the
same contract `/spandapowers:config` carries, for the same reason.

The skill handles everything; this command just invokes it. For reference, `browse`:

- with **no argument**, prints the bare view — open items under their decision buckets, then
  unreferenced documents under their own heading;
- with **free text**, runs query mode — items and documents in one list, banded by relevance;
- with a bare **`PB-NNNN`**, prints that one entry in full;
- with **`index <path>`**, invokes the skill in `register` mode for one hand-written document
  (idea docs, handoffs, spikes — the classes nothing self-registers);
- with **`--all`**, expands every collapsed line and includes closed entries and non-live documents.

Every invocation also runs `reconcile` — a cheap filesystem-vs-index diff that offers to index new
documents, remove dead rows, and fix dangling `superseded-by` targets. Its offers are never
auto-applied and a decline is remembered.

**Read-only by default.** Browsing never mutates. If a discussion concludes in a real decision, the
skill can apply it — but that is an explicit action, never a side effect of looking.

## Name

Invoke this as **`/spandapowers:backlog`** — the namespaced form.

## Availability

`commands/` is excluded from the downstream **Codex** plugin, but `.cursor-plugin/plugin.json` does
ship it. The portable path is the plain-language affordance — "show me the backlog", "what have we
said about clustering" — which works on any harness, since the skill does all the work.
```

- [ ] **Step 2: Verify**

Run:
```bash
head -3 commands/backlog.md
grep -c 'Task tool call' commands/backlog.md
wc -l commands/backlog.md
```
Expected: valid frontmatter; the zero-dispatch prohibition present; well under `commands/config.md`'s 120 lines, since this one delegates.

- [ ] **Step 3: Commit**

```bash
git add commands/backlog.md
git commit -m "feat(backlog): thin /backlog command delegating to the skill"
```

---

### Task 10: `skills/product-advisor/SKILL.md` — the `observed:` increment

**Files:**
- Modify: `skills/product-advisor/SKILL.md`

This is the smallest edit in the plan and the easiest to get wrong. The spec is explicit that
reading the existing clause generously is **not** sufficient — it must be amended.

- [ ] **Step 1: Read the clause you are amending**

Run: `grep -n 'do not modify the entry body' skills/product-advisor/SKILL.md`
Expected: one hit, inside step 4's `re-observation` branch. The full clause reads:

> match with an `open` entry → **re-observation**: treat as `resurface PB-NNNN` (counted in `{m} resurfaced`); surface the entry's **stored** prose, discard the fresh derivation, do not modify the entry body (an observation date may optionally be appended). No duplicate entry.

- [ ] **Step 2: Replace that clause**

Change it to:

```markdown
     - match with an `open` entry → **re-observation**: treat as `resurface PB-NNNN` (counted in `{m} resurfaced`); surface the entry's **stored** prose, discard the fresh derivation, and do not modify the entry body **except its `observed:` line, which is the one carve-out**: increment its count and set its date to `current_date`. No duplicate entry.
```

The carve-out must be explicit. Without it the sentence contains two contradictory instructions and
the stricter one wins, so the increment silently never happens.

- [ ] **Step 3: Add the field to the backlog schema block**

In `skills/product-advisor/SKILL.md` § "The backlog file", add to the sample entry, after
`- summary:`:

```markdown
- observed: 1 · last 2026-07-24
```

And add this bullet after the `decision:` field bullet:

```markdown
- **`observed:` field** — `N · last <date>`. How many times the advisor has
  independently rediscovered this idea, and when it last did. Incremented by the
  re-observation branch of step 4. A **missing `observed:` reads as
  `1 · last <the entry's origin date>`** — the same backward-compatible discipline
  the missing `decision:` line has. **No backfill is performed on existing
  entries and none is needed.** It is the tiebreak inside a decision bucket for
  `/backlog`'s ordering; an idea the system keeps rediscovering is worth deciding
  on now.
```

- [ ] **Step 4: Note the commit condition is unchanged**

Add one sentence to § "Parent commit ownership", after its intro paragraph:

```markdown
An `observed:` increment dirties `product-backlog.md`, so it is picked up by each parent's existing
"commit the backlog only if dirty" condition. **No new commit and no new commit condition.**
```

- [ ] **Step 5: Verify**

Run:
```bash
grep -n 'observed:' skills/product-advisor/SKILL.md
grep -c 'one carve-out' skills/product-advisor/SKILL.md
```
Expected: the schema line, the field bullet, and the carve-out clause all present.

- [ ] **Step 6: Commit**

```bash
git add skills/product-advisor/SKILL.md
git commit -m "feat(product-advisor): persist observed: count on re-observation"
```

---

### Task 11: `skills/brainstorming/SKILL.md` — five edits

**Files:**
- Modify: `skills/brainstorming/SKILL.md`

**Three of these five widen the identical launch-parameter phrasing.** Missing any one silently
loses the link on some runs — which is exactly the defect the spec's burndown caught twice. Do all
three.

- [ ] **Step 1: Add the run-start surfacing precondition**

After the existing **Promoted-now launch check** precondition block, add:

```markdown
**Topic surfacing (run start, precondition).** After the `promoted-now` launch check resolves —
order matters, because launching a promoted item changes the run's topic — invoke the `backlog`
skill in `surface` mode with the run's topic, unless `backlog_surfacing` resolves to `disabled` or
a suppression signal applies (the per-signal table lives in `skills/backlog/SKILL.md`
§ "Suppression, stated signal by signal"; the launch check's skip list is **not** inherited
wholesale). It prints at most 3 documents and 3 items, or nothing at all on no match, and may ask
one item-link question. On yes it sets `PB-NNNN` in run state — it writes no file. Zero dispatch.
```

- [ ] **Step 2: Add `register` to step 6**

Change checklist item 6 from:

```markdown
6. **Write design doc** — save to `docs/superpowers/specs/YYYY-MM-DD-<topic>-design.md` and commit
```

to:

```markdown
6. **Write design doc** — save to `docs/superpowers/specs/YYYY-MM-DD-<topic>-design.md`, invoke the `backlog` skill in `register` mode for that path (passing the originating idea or handoff document as `predecessor path` when this run was seeded from one, else *none*), and commit — the index line rides this commit, no new commit is created
```

- [ ] **Step 3: Widen step 8 sub-step 1 — the PRIMARY write site**

In checklist step 8, sub-step 1, change:

> If this run was launched carrying `Promoted-from: PB-NNNN`, write that as a `Promoted-from: PB-NNNN` line in this file

to:

```markdown
If this run was launched carrying `Promoted-from: PB-NNNN` **or has a `PB-NNNN` set in run state by run-start topic surfacing**, write that as a `Promoted-from: PB-NNNN` line in this file
```

- [ ] **Step 4: Add the eligibility exclusion at step 9**

In checklist step 9, after "Hold that eligibility list for the user-review gate (next step)", add:

```markdown
**Exclude a surfacing-linked `PB-NNNN` from that list.** If run-start topic surfacing linked this run to an entry, that entry is already bound to this run's outcome and the close-out at step 10 owns it. Leaving it in the list would let a "keep open" or "dismiss" answer at the gate be overwritten moments later by the close-out flip. `product-advisor`'s own eligibility computation is untouched — the exclusion is a fact about this run, not about the entry.
```

- [ ] **Step 5: Widen both step 10 sites**

In checklist step 10's **Context-file existence guard**, change:

> when this run carries `Promoted-from:` or a `deferred-request` and the context file does not exist

to:

```markdown
when this run carries `Promoted-from:` or a `deferred-request` — **or has a `PB-NNNN` set in run state by run-start topic surfacing** — and the context file does not exist
```

In the same step's close-out flip, change:

> if this run carries `Promoted-from: PB-NNNN`, flip that backlog entry `open → done` with `resolution: promoted → spec at <path>`

to:

```markdown
if this run carries `Promoted-from: PB-NNNN` **or has a `PB-NNNN` set in run state by run-start topic surfacing**, flip that backlog entry `open → done` — with `resolution: promoted → spec at <path>` for a promoted launch, or `resolution: linked at brainstorm start → spec at <path>` for a surfacing-linked run, since nothing promoted the latter; the run found it
```

- [ ] **Step 6: Verify all five edits landed**

Run:
```bash
grep -c 'set in run state by run-start topic surfacing' skills/brainstorming/SKILL.md
grep -c 'linked at brainstorm start' skills/brainstorming/SKILL.md
grep -c 'surface. mode' skills/brainstorming/SKILL.md
grep -c 'register. mode' skills/brainstorming/SKILL.md
```
Expected: **3** for the widening (step 8.1, step 10 guard, step 10 flip); 1 for the new resolution wording; 1 each for the two mode invocations.

If the first number is not exactly 3, one of the three sites was missed — find it before committing.

- [ ] **Step 7: Commit**

```bash
git add skills/brainstorming/SKILL.md
git commit -m "feat(brainstorming): run-start surfacing, register, and run-state link widening"
```

---

### Task 12: `skills/writing-plans/SKILL.md` — two edits

**Files:**
- Modify: `skills/writing-plans/SKILL.md`

- [ ] **Step 1: Add `register` at the plan-save step**

Change:

```markdown
**Save plans to:** `docs/superpowers/plans/YYYY-MM-DD-<feature-name>.md`
- (User preferences for plan location override this default)
```

to:

```markdown
**Save plans to:** `docs/superpowers/plans/YYYY-MM-DD-<feature-name>.md`
- (User preferences for plan location override this default)
- After saving, invoke the `backlog` skill in `register` mode for that path, passing **the spec you wrote this plan from** as `predecessor path`. That input is what stops the supersession prompt misfiring on the spec → plan chain, which is a continuation and not a replacement. The index line is committed at the Execution Handoff (below) — writing-plans creates no plan-save commit.
```

- [ ] **Step 2: Broaden the Execution Handoff commit**

In § "Product Advisory Pass", the commit sentence currently reads:

> Then, only if `docs/superpowers/product-backlog.md` exists and is dirty … stage and commit it, with any accepted fold-in plan edits, or on its own. On any of **three** cases nothing was written, so skip the commit: a `No suggestions.` run; an intent skip (`advisor_intent == skip`); or a **config-gated skip** …

Add immediately after that sentence:

```markdown
**The plan file and its `doc-index.md` line are committed here too, and that commit is unconditional with respect to the three omit conditions above.** `writing-plans` has no other commit site — its "Step 5: Commit" is part of the plan *template*, an instruction to whoever later executes the plan — so an index line appended at plan-save would otherwise sit uncommitted with no named owner, on the commonest path of all (a `No suggestions.` advisor run). Stage and commit whenever **any** of the plan file, `docs/superpowers/doc-index.md`, or `docs/superpowers/product-backlog.md` is dirty, folding the backlog in only if it too is dirty.
```

- [ ] **Step 3: Verify**

Run:
```bash
grep -c 'unconditional with respect to the three omit conditions' skills/writing-plans/SKILL.md
grep -c 'predecessor path' skills/writing-plans/SKILL.md
```
Expected: 1 each.

- [ ] **Step 4: Commit**

```bash
git add skills/writing-plans/SKILL.md
git commit -m "feat(writing-plans): register at plan-save, unconditional handoff commit"
```

---

### Task 13: Mechanical fixture tests

**Files:**
- Create: `tests/backlog/fixtures/inbound/` (a small `docs/` tree)
- Create: `tests/backlog/fixtures/reconcile/`
- Create: `tests/backlog/run-fixture-tests.sh`

Scope, per "Test-tier reality" above: **only the genuinely mechanical parts.** Inbound counting,
the reconcile set difference, the rename pairing, and fingerprint expiry. Parsing, ordering and
banding are agent behaviour and belong to Task 14.

- [ ] **Step 1: Build the inbound fixture tree**

```bash
mkdir -p tests/backlog/fixtures/inbound/docs/superpowers/specs
mkdir -p tests/backlog/fixtures/inbound/docs/superpowers/plans
cd tests/backlog/fixtures/inbound
cat > docs/superpowers/specs/2026-01-01-alpha-design.md <<'EOF'
# Alpha
This spec cites its own path docs/superpowers/specs/2026-01-01-alpha-design.md once.
EOF
cat > docs/superpowers/plans/2026-01-02-alpha.md <<'EOF'
# Alpha plan
Implements docs/superpowers/specs/2026-01-01-alpha-design.md.
Cites it again: docs/superpowers/specs/2026-01-01-alpha-design.md.
EOF
cat > docs/superpowers/specs/2026-01-03-orphan-design.md <<'EOF'
# Orphan
Nothing points at this.
EOF
cat > docs/superpowers/specs/2026-01-01-alpha-design.context.md <<'EOF'
Context for docs/superpowers/specs/2026-01-01-alpha-design.md.
EOF
cat > docs/superpowers/doc-index.md <<'EOF'
# Document Index

| path | status | keywords | hook | checked |
|---|---|---|---|---|
| docs/superpowers/specs/2026-01-01-alpha-design.md | live | alpha | Alpha design | |
| docs/superpowers/specs/2026-01-03-orphan-design.md | live | orphan | Orphan design | |
EOF
cd -
```

This tree pins all four counting rules at once: `alpha-design.md` is cited twice by one plan
(distinct-files, not occurrences → 1), cites itself (self-reference excluded), is cited by a
`*.context.md` (excluded from the index but still a source → +1 = **2**), and appears in
`doc-index.md` (registry excluded, so it does not become 3). `orphan-design.md` is in the index and
nowhere else, so it must count **0** — if the registry exclusion is wrong it would count 1 and the
orphan block would never fire.

- [ ] **Step 2: Write the failing test runner**

Create `tests/backlog/run-fixture-tests.sh`:

```bash
#!/usr/bin/env bash
# Mechanical tier-1 checks for the backlog feature.
# Scope: only what is a pure function of file content — the inbound-count
# pipeline, the reconcile set difference, rename pairing, fingerprint expiry.
# Parsing, ordering and relevance banding are agent behaviour: see tests/backlog/live/.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fail=0
assert_eq() { # description, expected, actual
  if [ "$2" = "$3" ]; then echo "  ok: $1"; else echo "  FAIL: $1 — expected '$2', got '$3'"; fail=1; fi
}

inbound() { # path, root
  ( cd "$2" && grep -rl --include='*.md' -F -- "$1" docs/ \
      | grep -vxF -- "$1" \
      | grep -vxF docs/superpowers/doc-index.md \
      | wc -l | tr -d ' ' )
}

echo "inbound counting:"
R="$HERE/fixtures/inbound"
assert_eq "cited twice by one plan + once by a context file = 2 distinct sources" \
  2 "$(inbound docs/superpowers/specs/2026-01-01-alpha-design.md "$R")"
assert_eq "indexed but otherwise uncited = 0 (registry must be excluded)" \
  0 "$(inbound docs/superpowers/specs/2026-01-03-orphan-design.md "$R")"

echo "reconcile set difference:"
R2="$HERE/fixtures/reconcile"
indexable() { ( cd "$1" && find docs -name '*.md' \
    ! -name '*.context.md' ! -name 'product-backlog.md' ! -name 'doc-index.md' | sort ); }
indexed() { ( cd "$1" && sed -n '/^| docs\//p' docs/superpowers/doc-index.md \
    | awk -F'|' '{gsub(/ /,"",$2); print $2}' | sort ); }
missing=$(comm -13 <(indexable "$R2") <(indexed "$R2") | grep -c . )
unindexed=$(comm -23 <(indexable "$R2") <(indexed "$R2") | grep -c . )
assert_eq "one indexed path no longer on disk" 1 "$missing"
assert_eq "one on-disk path not indexed"       1 "$unindexed"
assert_eq "exactly one of each => rename offer is available" \
  "yes" "$( [ "$missing" -eq 1 ] && [ "$unindexed" -eq 1 ] && echo yes || echo no )"

echo "fingerprint expiry:"
FP_FILE="$R2/docs/README.opencode.md"
recorded=$(git hash-object "$FP_FILE")
assert_eq "unchanged file keeps its fingerprint" "$recorded" "$(git hash-object "$FP_FILE")"
tmp=$(mktemp); cp "$FP_FILE" "$tmp"; echo "edited" >> "$FP_FILE"
changed=$(git hash-object "$FP_FILE")
if [ "$recorded" != "$changed" ]; then echo "  ok: edited file changes fingerprint (decline expires)";
else echo "  FAIL: edited file kept its fingerprint"; fail=1; fi
cp "$tmp" "$FP_FILE"; rm -f "$tmp"

exit $fail
```

```bash
chmod +x tests/backlog/run-fixture-tests.sh
```

- [ ] **Step 3: Run it to verify it fails on the missing reconcile fixture**

Run: `./tests/backlog/run-fixture-tests.sh`
Expected: the inbound assertions pass; the reconcile assertions FAIL (fixture directory does not exist yet); exit status 1.

- [ ] **Step 4: Build the reconcile fixture**

```bash
mkdir -p tests/backlog/fixtures/reconcile/docs/superpowers
cd tests/backlog/fixtures/reconcile
cat > docs/README.opencode.md <<'EOF'
# OpenCode
A document that exists on disk but is not indexed.
EOF
cat > docs/superpowers/doc-index.md <<'EOF'
# Document Index

| path | status | keywords | hook | checked |
|---|---|---|---|---|
| docs/superpowers/gone.md | live | gone | Indexed but deleted | |

## Declined

| path | kind | declined | fingerprint |
|---|---|---|---|
| docs/superpowers/never.md | missing | 2026-07-27 | |
EOF
cd -
```

`gone.md` is indexed but absent → one `missing`. `README.opencode.md` is present but unindexed →
one `unindexed`. Exactly one of each, so the rename offer must be available.

- [ ] **Step 5: Run it to verify it passes**

Run: `./tests/backlog/run-fixture-tests.sh`
Expected: every line `ok:`, exit status 0.

- [ ] **Step 6: Commit**

```bash
git add tests/backlog/
git commit -m "test(backlog): mechanical fixtures for inbound counting and reconcile"
```

---

### Task 14: Live-session harness extension and the negative tests

**Files:**
- Modify: `tests/skill-triggering/run-test.sh`
- Create: `tests/backlog/live/README.md`
- Create: `tests/backlog/live/prompts/*.txt`

This is the tier that **spends real money per run**. The spec names the harness extension as the one
piece of test infrastructure this design adds: the harness today checks *whether a skill fired*, not
*what it printed*, so it cannot assert a "stays silent" claim as it stands.

- [ ] **Step 1: Extend the harness with output-content assertions**

`tests/skill-triggering/run-test.sh` already extracts assistant text with `jq` for display. Add two
optional arguments after `max-turns` and use that same extraction to assert.

Change the usage block and argument parsing at the top to:

```bash
SKILL_NAME="$1"
PROMPT_FILE="$2"
MAX_TURNS="${3:-3}"
EXPECT_PATTERN="${4:-}"    # optional: assistant output MUST match this ERE
FORBID_PATTERN="${5:-}"    # optional: assistant output must NOT match this ERE

if [ -z "$SKILL_NAME" ] || [ -z "$PROMPT_FILE" ]; then
    echo "Usage: $0 <skill-name> <prompt-file> [max-turns] [expect-ere] [forbid-ere]"
    echo "Example: $0 backlog ./prompts/query.txt 3 'PB-[0-9]{4}' 'supersede'"
    exit 1
fi
```

Then, immediately before the final `if [ "$TRIGGERED" = "true" ]` block, add:

```bash
# Content assertions over the assistant's actual output, not just the tool-use stream.
CONTENT_OK=true
if [ -n "$EXPECT_PATTERN" ] || [ -n "$FORBID_PATTERN" ]; then
    ASSISTANT_TEXT=$(grep '"type":"assistant"' "$LOG_FILE" \
        | jq -r '.message.content[]? | select(.type=="text") | .text' 2>/dev/null)
    echo ""
    echo "=== Content assertions ==="
    if [ -n "$EXPECT_PATTERN" ]; then
        if echo "$ASSISTANT_TEXT" | grep -qE "$EXPECT_PATTERN"; then
            echo "✅ output matches expected /$EXPECT_PATTERN/"
        else
            echo "❌ output does NOT match expected /$EXPECT_PATTERN/"
            CONTENT_OK=false
        fi
    fi
    if [ -n "$FORBID_PATTERN" ]; then
        if echo "$ASSISTANT_TEXT" | grep -qE "$FORBID_PATTERN"; then
            echo "❌ output matches forbidden /$FORBID_PATTERN/"
            CONTENT_OK=false
        else
            echo "✅ output correctly omits /$FORBID_PATTERN/"
        fi
    fi
fi
```

And change the final exit block to:

```bash
if [ "$TRIGGERED" = "true" ] && [ "$CONTENT_OK" = "true" ]; then
    exit 0
else
    exit 1
fi
```

- [ ] **Step 2: Verify the extension is backward-compatible**

Run: `./tests/skill-triggering/run-test.sh writing-plans ./tests/skill-triggering/prompts/writing-plans.txt`
Expected: behaves exactly as before — no `=== Content assertions ===` block, since both new arguments are empty. **This costs one live session.**

- [ ] **Step 3: Write the live-test prompts**

Create `tests/backlog/live/prompts/query.txt`:

```
What have we said about spend?
```

Create `tests/backlog/live/prompts/zero-match.txt`:

```
/spandapowers:backlog zzzznonexistenttopic
```

Create `tests/backlog/live/prompts/spec-to-plan-chain.txt`:

```
Write an implementation plan from docs/superpowers/specs/2026-07-27-backlog-browsing-and-doc-index-design.md
```

- [ ] **Step 4: Write the live-test README with the exact commands**

Create `tests/backlog/live/README.md`:

````markdown
# Live-session tests for the backlog feature

**These spend real money.** Each invocation runs a headless Claude session. Run them deliberately,
not in a loop.

They exist because the things they check are host judgement, not pure functions of file content:
relevance banding, "stays silent" behaviour, and whether a prompt fires at all. The mechanical
checks live in `../run-fixture-tests.sh` and are free.

## The positive claims

```bash
# /backlog reaches the skill and prints PB ids
../../skill-triggering/run-test.sh backlog ./prompts/query.txt 3 'PB-[0-9]{4}'
```

## The negative assertions — these matter most

The failure mode that kills this feature is noise: a supersession prompt on every plan, or three
documents surfaced for every topic. The tests worth writing are the silences.

```bash
# Zero-match query prints the honest one-liner and NOT a padded list
../../skill-triggering/run-test.sh backlog ./prompts/zero-match.txt 3 \
  'nothing in the backlog or index touches' 'PB-[0-9]{4}'

# No supersession prompt on the spec -> plan chain
../../skill-triggering/run-test.sh writing-plans ./prompts/spec-to-plan-chain.txt 6 \
  '' 'supersede'
```

## Still to be written

These need fixture repos rather than this one, because they depend on index state:

- **No supersession prompt on the idea-doc → spec chain** — `brainstorming` passes the originating
  idea doc as predecessor. This is the case the design cycle that produced this feature would
  itself have tripped.
- **At most one supersession prompt per `register` call**, even with several strong `live` matches.
- **No document section when every document is referenced.**
- **Nothing printed on a zero-match surface** at brainstorm run-start.
- **No re-offer of a declined path whose content has not changed.**

Each needs a scratch repo with a hand-built `doc-index.md`, which is why they are not one-liners
against this tree.

### Parsing cases that moved tiers

The design spec's § "Testing" lists these under its free fixture tier. They are **parsing**, and
parsing here is done by a host agent reading `skills/backlog/SKILL.md`, not by code — so no fixture
can execute them and they belong to this tier instead. Carried here so they are not silently
dropped:

- **An escaped `\|` in a `keywords` value and in a `hook` value.** The escape rule governs both
  fields and neither is otherwise exercised.
- **The `## Declined` parse boundary** — a well-formed declined row must produce **zero** warnings.
  If the boundary is missed it reads as a malformed 5-column index row and warns on every single
  invocation, which is the most user-visible failure the feature can have.
- **A `superseded-by` chain** — followed one hop only, never resolved transitively.
- **Missing `observed:` and missing `decision:`** — read as `1 · <origin date>` and `undecided`,
  with **no warning**, since absence is normal on pre-existing entries.
- **A duplicate index line for one path** — first wins, warn naming the path.
- **Importance ordering and collapse arithmetic** — deterministic given a fixture, but only an
  agent produces the ordering, so they are asserted here rather than mechanically.

Assert these with a scratch repo plus the `expect`/`forbid` arguments added in Task 14 Step 1 — the
warning-count claims in particular are output-content assertions, which is precisely what that
extension exists for.
````

- [ ] **Step 5: Run the two cheapest negative assertions**

Run the two commands in the README's "negative assertions" section.
Expected: both exit 0. **This costs two live sessions.**

If the zero-match test fails by printing PB ids, the relevance floor is not being honoured — that is
a real defect in `skills/backlog/SKILL.md` § "Ranking", not a test problem.

- [ ] **Step 6: Commit**

```bash
git add tests/skill-triggering/run-test.sh tests/backlog/live/
git commit -m "test(backlog): output-content assertions and live negative tests"
```

---

## Final verification

- [ ] **Run the free checks**

```bash
./tests/backlog/check-config-rows.sh
./tests/backlog/run-fixture-tests.sh
```
Expected: both exit 0.

- [ ] **Confirm no placeholders shipped**

```bash
grep -rnE 'TODO|TBD|FIXME' skills/backlog/ commands/backlog.md || echo "clean"
```
Expected: `clean`.

- [ ] **Confirm the three widening sites all landed**

```bash
grep -c 'set in run state by run-start topic surfacing' skills/brainstorming/SKILL.md
```
Expected: exactly `3`.

- [ ] **Confirm nothing was created that should not have been**

```bash
test -f docs/superpowers/doc-index.md && echo "ERROR: index was scaffolded" || echo "ok: no index scaffolded"
git diff --stat main -- docs/superpowers/product-backlog.md
```
Expected: `ok: no index scaffolded`, and no diff against the backlog beyond the spec-gate commit already made.

- [ ] **Review the full diff**

```bash
git diff main --stat
```
Expected: the twelve files in the File Structure table, plus the test files. Nothing else.

## Work branch

`feat/backlog-browsing-and-doc-index`, with its worktree at
`.worktrees/feat/backlog-browsing-and-doc-index`.
