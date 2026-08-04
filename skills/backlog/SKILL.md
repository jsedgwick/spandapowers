---
name: backlog
description: "Use when asked to browse, search or review the product backlog or the document index — \"show me the backlog\", \"what's open\", \"what have we said about X\", \"is there a spec on this already\" — when a spec or plan has just been written and needs indexing, or at brainstorm run-start to surface prior art on the run's topic. Also use to reconcile the index against the filesystem. Zero subagent dispatch."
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
| `surface` | topic string, `resolved_config` | ≤3 docs + ≤3 items, or nothing | **no file write** — a yes sets `PB-NNNN` in run state; the caller writes the `Promoted-from: PB-NNNN` context-file line later |
| `register` | path, keywords, hook, predecessor path (may be *none*), `resolved_config` | one appended or updated index line | yes, ridden on the caller's commit |
| `reconcile` | none | diff report plus offers | only on acceptance |

**Where `resolved_config` comes from.** `surface` reads `backlog_surfacing` and `register` reads
`backlog_registration`, so both need the resolved config and neither may substitute a value of its
own choosing:

- **`brainstorming` and `writing-plans` already hold a `resolved_config`** and already forward it to
  every skill they dispatch that consumes a key. They pass it here the same way. No new resolution.
- **`/backlog` invoked directly** holds no parent config, so it resolves the three layers itself —
  the identical procedure `commands/config.md` performs. That resolution is pure file reading and
  **costs zero dispatches**, so doing it here does not breach the zero-dispatch contract.
- **If `resolved_config` is absent and cannot be resolved**, treat both keys as their shipped
  default `enabled` and note it in one line. Per § "Error handling", a config read failure degrades;
  it never blocks the caller's run.

`browse` and `reconcile` take no config input: invoking `/backlog` *is* the explicit request, and
neither key gates it.

## The index file

`docs/superpowers/doc-index.md`. Created on first write — by `reconcile`'s create-it offer, or by
`register` when a document self-registers before any `/backlog` has run. **Never scaffolded empty**:
a file created to hold a real row is not empty.

```markdown
# Document Index

One line per document under `docs/`. Never content — the document is the content.
Status is one of `live`, `done`, or `superseded-by <path>`.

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
  For `A → B → C`: report `A → B` and stop. If B is itself superseded, note that fact without
  naming B's successor — `A → B (B is itself superseded)`. Never chase to C.
  `done` means the document's subject is finished and it is now history — a shipped plan, a closed
  spike — worth keeping, not worth resurfacing. It is set **only by hand**, from the browse
  conversation's mark-done action; nothing sets it automatically, because nothing can tell from the
  filesystem that a document's work is over.
- `keywords` — comma-separated, written by whoever registered the document.
- `hook` — one line, **≤80 characters**. Never content. Over-long hooks are truncated at write
  time, never rejected.
- `checked` — a date, or empty. Set when a zero-inbound **`live`** document is confirmed still live.
  Meaningless on a `done` or `superseded-by` row (both are already out of the bare view) and left
  empty there.

`superseded-by` targets a document path, never a directory. Superseding a whole directory is
recorded one line per document.

**Every date this feature writes is obtained by running `date +%Y-%m-%d`, never recalled** — the
same discipline `product-advisor` applies to `current_date`.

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

**Parse boundary — get this right or the command warns on every invocation.** In **both** tables,
rows are identified positionally among the lines whose first non-whitespace character is `|`: the
first is the column-header row, the second is the `---` separator, and **every `|`-line after those
two is a data row**. Both tables carry their own header and separator and both pairs are skipped —
the declined table's `| path | kind | declined | fingerprint |` and its `|---|---|---|---|` are
themselves well-formed 4-column rows, so without this they parse as declines for the paths `path`
and `---`, and the malformed-declined-row rule never catches them because they are not malformed.

The index table's parse runs from its separator and **terminates at the first line
beginning `##`, outside any fenced block**. `## Declined` is the only heading the schema defines;
any other `##` heading also terminates the index table, and rows between it and `## Declined` are
ignored with one warning. Rows below `## Declined` are parsed under the declined schema
(4 columns), never under the index schema (5 columns). Without this an ordinary declined row reads
as a malformed index line and warns every single time.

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
R="$(git rev-parse --show-toplevel)" && [ -n "$R" ] || exit
( cd "$R" && grep -rl --include='*.md' -F -- "<path>" docs/ \
    | sed 's#^\./##' \
    | grep -vxF -- "<path>" \
    | grep -vxF -- docs/superpowers/doc-index.md \
    | wc -l )
```

**Run from the repo root against the literal relative root `docs/`. Both exclusion filters match
whole lines against repo-relative paths and silently no-op against absolute or `./`-prefixed
output — an every-document count of ≥1 with an empty orphan block means the filters did not fire.**

Two details of that first line are load-bearing. **The `[ -n "$R" ]` is the actual guard:**
command-substitution failure does not propagate, so outside a git repository `cd "$(git rev-parse
--show-toplevel)" || exit` runs `cd ""`, which returns 0 and leaves the working directory
untouched — the one invocation the pin exists to prevent is exactly where it would silently no-op.
**The subshell keeps the `cd` local:** this runs once per indexed path on a command meant to be
cheap enough to be a habit, and a bare `cd` would move the caller's own shell every time.

`-l` gives distinct files; `-F` on the first grep keeps the path's dots literal; the two `grep -vxF`
filters drop the self-match and the registry and are themselves `-F` (fixed-string) and `-x`
(whole-line), so the path is never read as a regex — a plain `grep -v "^<path>$"` would treat its
dots as wildcards.

**Known limitation, and it is measured rather than hypothetical.** Literal-substring counting is
inflated by meta-documents: a document whose job is to *discuss* other documents credits every path
it cites. Across three drafts of the design spec the count read 20, then 12, then 8, purely because
each draft enumerated more paths. **Naming an orphan destroys its orphan status.** The same rule
under-counts documents cited by bare filename. Both errors push the same way — treat the count as a
prompt, never a verdict. So inbound count is a **heuristic prompt to look, not proof of
abandonment** — which is exactly why the `checked` action exists: the user, not the count, decides
whether a document is still live.

## Ranking

Two modes over **one shared set of ordering keys**. The importance keys are identical in both
modes; **the layout is not.** Query mode segments the two nouns under relevance bands. Bare mode
has no relevance signal to band by, so it segments them into blocks ordered by those same keys.

### Relevance bands

Relevance is host judgement with no score, so it cannot be a sort key and cannot produce a
well-defined tie. Instead assign each candidate row to exactly one of **two named bands**, and the
bands — not a number — are the primary order:

| Band | Test |
|---|---|
| `direct` | The row **is about** the query. |
| `related` | The row **bears on** the query without being about it. |

**The band test reads an item's title, `summary:`, `value:` and `suggestion:`, and a document's
`path`, `keywords` and `hook` — it never opens the document.** Those fields are the entire input.
The index row is the document's stand-in, which is what keeps banding cheap and keeps this command
at zero dispatch; opening documents to band them would quietly turn a browse into a scan.
**A row about only one term of a multi-term query is `related`, not `direct`.**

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

**The bucket is the `decision:` field; a missing `decision:` reads as `undecided`.** That is the
common case, not an edge case — PB-0002, PB-0003 and PB-0005 are `open` today with no `decision:`
line at all. **Hiding is governed by `status:`, a separate field — `done` and `wontfix` are
statuses, not buckets.** `done` and `wontfix` are hidden unless `--all`.

**`observed` is the re-observation count, written `N · last <date>`. The sort uses `N` only** — the
trailing date is provenance, not an ordering key, which is what makes "descending" well defined on
a two-part value. **A missing `observed:` reads as `1 · last <the entry's origin date>`**, never as
zero: the field ships after this section does, and no live entry carries one yet, so absent is the
normal reading rather than the exception.

**An item's date is its `origin:` date** — not its `decision:` date and not its `resolution:` date,
both of which record when someone *acted* on the entry rather than when it arrived. They diverge in
practice: PB-0007 carries `origin: … 2026-07-24` and `decision: kept-open · 2026-07-27`. An entry
with no parseable `origin:` date sorts last within its bucket, above only the `PB-NNNN` tiebreak.

**Documents** — inbound count ascending (zero first), then age descending, then path ascending.
Non-`live` documents are excluded from the bare view.

**`checked` is never an ordering key. It only ever partitions** — checked orphans collapse into a
count line rather than sorting lower, and `--all` expands that count line back inline **without
changing anyone's position**. The keys above are the whole order in both views.

This is the one rule to get right, because the obvious alternative is wrong in a way that is hard to
see. If `checked` were an ordering key under `--all`, it would need two conditions bolted to it —
order by `checked` only among `live` rows, and sort non-`live` rows after all `live` rows at equal
inbound count — because `checked` is meaningless on a `done` or `superseded-by` row and empty there
by construction. Without both conditions every superseded document floats above the orphans the user
has confirmed are still live, which are the exact rows `--all` was opened to inspect. **Two
conditional rules existing solely to repair a third rule is the signal that the third rule should not
exist.** Making `checked` a pure partition deletes all three: expansion changes what is printed, never
what order it is printed in, and `--all` needs no ordering clause of its own.

**Age** — for both nouns, days since the document's or entry's date. A document's date is the
`YYYY-MM-DD` **filename prefix** where the filename has one; **a prefix that is not a real calendar
date is treated as no prefix, and the git fallback runs** — `2026-13-45-foo.md` has the shape
without the meaning, and shape alone would resolve it to nonsense. Where no usable prefix exists,
fall back to the file's first-commit date:

```bash
R="$(git rev-parse --show-toplevel)" && [ -n "$R" ] || exit
( cd "$R" && git log --diff-filter=A --format=%ad --date=short -1 -- "<path>" )
```

**Run it from the repo root, exactly as pinned — an empty result for a path you know is tracked
means the pin did not fire.** git pathspecs are cwd-relative and every `<path>` here is
repo-relative by definition, so from any subdirectory the unpinned command returns empty and exits
0 — indistinguishable from untracked. The sorts-last fallback then fires for every prefix-less
document and the whole document ordering is silently wrong. The guard and the subshell are the ones
§ "Inbound reference count" already pins, for the same two reasons: `[ -n "$R" ]` is the real check
because command-substitution failure does not propagate, and the subshell keeps the `cd` out of the
caller's shell.

**`--date=short` matters: it yields `YYYY-MM-DD`, the same shape as the filename prefix,
so the two sources are directly comparable. Without it `%ad` emits a long RFC-style date
and the two age sources are not interchangeable.** For a document deleted and later re-added,
this reports the re-add date rather than the original one — `-1` takes the newest matching commit.
The same holds for a renamed document: it reports the rename date. That is the intended reading:
the current document's age, not its ancestor's.

If neither resolves — an untracked file with an undated name — the document **sorts last within its
inbound-count group**, above only the path tiebreak. There is deliberately no date column in the
index: a stored date would be a second thing to keep true, and both sources here are already
authoritative.

The trailing id/path key exists so the order is **total** — but only *given a band assignment*.
Every key above it can tie, and two runs of the same query must print the same order or the output
stops being trustworthy. The bands are therefore the only place a rerun can diverge, which is
exactly why the band test above is pinned to a fixed list of fields.

**Across the two nouns: items print before documents in both modes** — within a band in query mode,
and as the block order in bare mode. Their importance keys are different scales and are not
comparable; the tie-break is that an item is an undischarged decision and a document is a
reference. Interleaving therefore happens *between* bands — a `direct` document outranks a
`related` item — not inside one.

### Worked example — `/backlog doc index`

Built from the live backlog and the real `docs/` tree so every value is checkable: inbound counts
come from § "Inbound reference count", dates from the pinned command above.

**`direct`** — items first, then documents:

| Row | Keys | Why it sits here |
|---|---|---|
| PB-0016 | `promoted` · obs 1 · 2026-07-27 | Best bucket among the open direct items. |
| PB-0022 | `promoted` · obs 1 · 2026-07-27 | Ties PB-0016 on bucket, on `observed` (both absent, both read 1) and on age (both origin 2026-07-27) — so the `PB-NNNN` tiebreak decides, and it loses. |
| *2 kept-open* | PB-0017, PB-0019 | Rank 4 collapses to a count instead of printing rows. |
| `docs/superpowers/plans/2026-07-27-backlog-browsing-and-doc-index.md` | 1 inbound · 2026-07-27 | Lowest inbound count of the direct documents, so it leads them. |
| `docs/superpowers/specs/2026-07-27-backlog-browsing-and-doc-index-design.md` | 2 inbound · 2026-07-27 | Next inbound count up. |
| `docs/ideas/backlog-browsing-and-doc-tracking.md` | 3 inbound · 2026-07-27 | Highest inbound count here — and its date came from the git fallback, because the filename carries no `YYYY-MM-DD` prefix. |

**`related`** — bears on the index without being about it:

| Row | Keys | Why it sits here |
|---|---|---|
| PB-0005 | `undecided` · obs 1 · 2026-07-24 | Has **no `decision:` line**, so it reads as `undecided` by the default above. Its subject is rediscovering dismissed ideas — the same problem the index's `## Declined` block has, without being about the index. |
| `docs/superpowers/specs/2026-06-05-absolute-markdown-paths-in-review-handoffs-design.md` | 2 inbound · 2026-06-05 | Ties the next row on inbound count *and* on age, and wins the path tiebreak — `absolute…` sorts before `delegating…`. |
| `docs/superpowers/specs/2026-06-05-delegating-research-spikes-design.md` | 2 inbound · 2026-06-05 | Loses that path tiebreak. |
| `docs/superpowers/specs/2026-01-22-document-review-system-design.md` | 2 inbound · 2026-01-22 | Ties both rows above on inbound count and loses on age — 2026-01-22 is older than 2026-06-05, and age sorts descending. |

Read across the two bands and the between-band rule is visible: the `direct` plan document outranks
the `related` item PB-0005, even though items outrank documents *within* a band. Every key does
visible work — the bucket separates `promoted` from the collapsed `kept-open`; `observed` and age
both tie among the promoted pair so the `PB-NNNN` tiebreak decides it; inbound count orders the
`direct` documents; age orders the `related` ones; and path settles the pair that ties on both.

**These inbound counts include this example.** The plan that carries this section is itself a
document under `docs/`, so citing a path here adds one to that path's count — the meta-document
inflation § "Inbound reference count" warns about, visible in the feature's own documentation. The
numbers above are as-measured with this section in place, which is what makes them checkable.

## `browse` mode

### Arguments

Four **mutually exclusive forms**, plus one **modifier that composes with the listing forms**:

| Argument | Kind | Effect |
|---|---|---|
| *(none)* | form | Bare view. |
| free text | form | Query mode. |
| `PB-0012` | form | That one item in full — stored `value` and `suggestion` prose, **plus its history lines**. |
| `index <path>` | form | Index one document by hand: invoke `register` for that path, prompting for keywords and hook. |
| `--all` | modifier | **Listings only.** Expand every collapsed line, and include `done` / `wontfix` items and `done` / superseded documents. No effect on the `PB-NNNN` or `index` forms. |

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

### `--all` is a union of two things, and only two

`--all` means **show more rows**, in exactly two ways, and it applies **only to listings**:

1. **Expand every collapsed count-line** — the `kept-open` item bucket, the checked orphans (with
   their dates), the referenced-document tail, and the previously-declined unindexed paths.
2. **Include hidden statuses** — `done` / `wontfix` items and `done` / superseded documents.

Both are honestly the same request, which is why they stay one flag rather than becoming two. What
they are *not* is an ordering instruction: expansion changes which rows print, never the order they
print in (§ "Ranking" — `checked` is a pure partition).

So `/backlog --all` is the bare view with all four count-lines expanded and closed rows restored, and
`/backlog spend --all` is the same query with hidden statuses restored.

**`--all` does nothing on the `PB-NNNN` and `index` forms.** Neither sense above applies to a
single-entry lookup: one entry has no collapsed lines, and a `done` / `wontfix` id already looks up
without `--all`. A flag that means something different depending on which form it modifies is a flag
doing two jobs.

**Instead, an explicit `PB-NNNN` lookup always prints the history lines** (`origin:`, `observed:`,
`decision:`, `resolution:`) alongside the prose, with no modifier. Naming an entry is an explicit
request for that entry, and the same reasoning that makes a `done` id look up without `--all` makes
its history print without one.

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

So **batching is the default guidance, not the fallback**: offer the backfill
**ten documents at a time, newest first**, and ask whether to continue after each batch. Taking them
all at once remains available for anyone who wants it; declining entirely is always available, and
the declined-path memory means the offer does not then nag.

## `register` mode — at document write time

Callers: `brainstorming` step 6 (writing the spec) and `writing-plans` at its plan-save step. Both
already hold the path, the topic and a one-line hook, so the append costs nothing extra. Status is
`live`.

**One manual caller**, `/backlog index <path>`, for the document classes nothing self-registers —
idea docs, handoffs, spikes, research notes. Same mode, same rules; it differs only in that the user
is prompted for keywords and hook rather than the caller supplying them, that on an already-indexed
path it updates that row in place rather than appending, and that its predecessor path is always
*none*.

Gated by `backlog_registration`, **read from the `resolved_config` the caller passes in** (§ "Modes"
— `brainstorming` and `writing-plans` forward the config they already hold; `/backlog index <path>`
resolves it itself): `enabled` registers and may prompt, `quiet` registers and never prompts,
`disabled` does neither. Never re-derive the value by reading a config file when a caller supplied
one — a second resolution can disagree with the parent's, and the parent's is authoritative.

**When `doc-index.md` does not exist, `register` creates it** — header, column row, and its one real
row. This is the commonest sequence in a fresh install: a user installs the plugin and writes a spec
before ever running `/backlog`. Reading "a missing index is treated as empty" as "so append nothing"
would mean their first several specs silently never register, with nothing saying so. **This is not
scaffolding** — the prohibition is on creating an *empty* index, and a file created to hold a real
row is not empty. Reconcile's create-it offer remains the route for a user who wants the back
catalogue indexed; this only stops a real registration from being dropped on the floor.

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
thing people disable. If you cannot separate two matches by strength,
**ask about neither and say so in one line** — a coin-flip prompt is worse than no prompt.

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
  skip, a config-gated skip) — and it is stated **twice**, in § "Product Advisory Pass" and again in
  § "Execution Handoff" (both statements in `skills/writing-plans/SKILL.md` are amended); **as extended, the commit is
  unconditional with respect to those three omit conditions** and its trigger broadens from "`product-backlog.md` is dirty" to "any of the
  plan file, `doc-index.md`, or `product-backlog.md` is dirty", with the backlog folded in only if
  it too is dirty.

## `surface` mode — at brainstorm run-start

Runs **after** the existing `promoted-now` launch check resolves. Ordering matters: launching a
promoted item changes the run's topic, and surfacing must match the topic the run actually proceeds
with, not the abandoned one.

Output is deliberately quiet — **at most 3 documents and 3 items**, relevance floor applied, printed
as a short block rather than the full browse layout. **On no match it prints nothing at all.**

`backlog_surfacing` is read from the `resolved_config` `brainstorming` passes in (§ "Modes"), never
re-resolved here.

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
time. The three sites are in `skills/brainstorming/SKILL.md` — step 8 sub-step 1, step 10's
context-file guard, and step 10's close-out flip. Missing any one silently loses the link.

### The document-read offer

Printing a path is not delivering the answer. A `hook` is ≤80 characters and document *contents*
are never read for matching, so a printed row tells the run that a document is **about** its topic
and cannot tell it that the document already **answered** its topic. In the worked example the user
had written the document themselves — they did not need to be told it existed; the session needed
its contents. So the document half of `surface` gets an action, mirroring the item half:

```
docs/ideas/listener-audio-grounding.md looks directly on topic — read it before we start?
```

**The same four constraints the item-link question carries, for the same reasons:**

- **One offer, about one document.** The single strongest `direct`-band match only. Other matches
  stay printed as bare paths.
- **`direct` band only.** A `related` document is where a spurious read costs most — it is
  adjacent, not answering — so `related` rows are never offered, only printed.
- **Default no**, and on no the run proceeds with the path printed exactly as before.
- **Non-interactive runs skip the offer** and print the paths, degrading exactly as `register`'s
  supersession prompt does.

On yes, **the host reads that one document** into the run before the brainstorm dialogue begins.
Still zero dispatch — a host `Read`, not a `Task` call. The cost is bounded and legible: one
document, only on a `direct` match, only when asked for. That is deliberately not the "read
everything" the design rejects, and it is the difference between detecting prior art and delivering
it.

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
