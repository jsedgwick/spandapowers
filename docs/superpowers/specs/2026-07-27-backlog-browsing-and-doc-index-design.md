# `/backlog` browsing and whole-document tracking — design

Date: 2026-07-27
Origin: `docs/ideas/backlog-browsing-and-doc-tracking.md` (transfer prompt, measured 2026-07-27)

## Problem

The product backlog resurfaces because something *pulls* it: `brainstorming`'s run-start
precondition reads `docs/superpowers/product-backlog.md` for `promoted-now` items, and the
spec/plan gates drive decisions over eligible entries.

Two things have no such pull.

**The backlog outside a gate.** Every existing path into it forces decisions. `/product-advisor`
and `/product-advisor triage` both drive `AskUserQuestion` over undecided items. There is no way
to just look. Answering "what have we said about clustering?" means grepping the raw markdown by
hand or committing to a triage sweep.

**Whole documents.** Handoffs, spikes, research notes, idea docs. Nothing indexes them, nothing
resurfaces them, nothing records when one supersedes another. The handoff measured 2026-07-27
across four **other** repos — none of them this one — finding 54, 32, 19 and 9 markdown files
under `docs/`. In `listentothese2`, 16 documents have zero inbound references from any other doc,
including `ROADMAP.md` and 12 plans. This repo is the same shape: 35 indexable documents, **20 of
them with zero inbound references** and 15 referenced (measured here, 2026-07-27, counting every
`docs/**.md` as a reference source with this spec and its context file excluded — see § "Bare mode"
for the exact counting basis and its known limitation).

The worked example that justifies this: a 2026-07-27 session brainstorming audio-DSP grounding
asked "where would the audio come from?" three times as its blocking question, measured ffmpeg
throughput at ~1.1 s/track, and spent $3.85 of rented GPU concluding "skip MOSS-Music".
`docs/ideas/listener-audio-grounding.md` — written earlier, opening with *"Research is already
done — do not redo it"* — already held the coverage answer (Deezer previews, 98% on the real
498-track history), the same ffmpeg number, a stronger MOSS refutation, the `essentia.js`
AGPL-3.0 / CC BY-NC-SA licence trap, and a legal posture the session never raised. The mechanism
was invented by hand — those idea docs are *already written as transfer prompts*. Nothing fires
them.

## Decisions fixed before this design

Carried from the transfer prompt; not relitigated here.

1. **`/backlog` is its own command**, not a third mode of `/product-advisor`. Putting a free,
   read-only browse behind a command whose every other mode spends money and forces decisions is
   a large part of why nobody browses.
2. **It spans both nouns** — `PB-NNNN` items and whole documents — in one place. No separate
   `/docs` command.
3. **Storage stays markdown-in-repo.** Linear was considered and deferred. The file being
   canonical is what lets subagents `Read` a path with no auth, no network, inside a worktree,
   and in headless/cron runs where an interactively-authenticated MCP may be absent; it is also
   what makes the backlog diff in PRs. If Linear is adopted later the migration is a one-way
   projection — a standalone script — needing no forethought and no change here. **No storage
   abstraction is built.**

## Decisions taken in this design

| # | Decision |
|---|---|
| D1 | One spec covering both the browse command and document tracking. |
| D2 | Topic-matching is done by the **host agent in-context**. Zero dispatch, not zero reasoning. |
| D3 | Item importance = decision bucket, then re-observation count, then age. A new `observed:` field is persisted. |
| D4 | The index is maintained by **self-registration at doc-write time plus on-demand reconciliation**. |
| D5 | The index is a **separate file**, `docs/superpowers/doc-index.md`, beside the backlog. |
| D6 | **Single repo. No cross-repo support and no accommodation for it.** |
| D7 | Supersession is **asked once at registration** (default no), plus manual marking while browsing. |
| D8 | Bare `/backlog` shows **both nouns**; documents rank by inbound-reference count ascending, so orphans surface. |
| D9 | Ranking is **relevance-banded, with importance ordering strictly within a band**. The bare view reuses the same importance keys but not the same layout (§ "Ranking" intro). |

### D2 — why host-in-context, not keywords and not an agent

The transfer prompt framed this as "keyword overlap is cheap and dumb; an agent is accurate and
costs money". That is a false binary. `/config` is zero-*dispatch*, not zero-*reasoning*: its
command body resolves three files and prints a merged table, and the host does that work.

The same applies here. The host already reads a 121-line backlog at every brainstorm start;
adding a one-line-per-doc index costs a few thousand tokens and no `Task` call. It also matches
semantically — "clustering" ≈ "grouping" ≈ "similarity buckets" — which is precisely what keyword
intersection misses, and a missed match is the failure that makes the feature worthless.

**The zero-dispatch contract is absolute.** No mode of this feature makes a `Task` call. Per
`commands/config.md`: do not "improve" it by dispatching an agent.

### D6 — cross-repo is out, with no accommodation

Four repos with four separate backlogs and no view across them is a real problem and the one
genuine advantage Linear would hold. It is **not** addressed here, and no seam is left for it:
no repo column, no path indirection, no config row. If it is built later it is a fresh design,
possibly a separate aggregating tool rather than `/backlog` growing into one.

## Architecture

One new skill, one new command, one new file, three touched skills.

`/config` is a command with no skill because nothing else needs its logic. Here three callers
need the same matching and index rules, so the logic lives in a skill and the command is thin —
the shape `commands/product-advisor.md` already uses.

| Piece | Status | Responsibility |
|---|---|---|
| `skills/backlog/SKILL.md` | new | Index schema, ranking function, registration and reconciliation rules. Four modes: `browse`, `surface`, `register`, `reconcile`. |
| `commands/backlog.md` | new, thin | Invokes the skill in `browse` mode with the typed argument — or in `register` mode for the one `index <path>` form (§ "Arguments"). |
| `docs/superpowers/doc-index.md` | new | One line per document. |
| `skills/brainstorming/SKILL.md` | touched | Run-start precondition gains `surface`. Step 6 gains `register`. Step 8 sub-step 1 gains one clause so a surfacing-set `PB-NNNN` reaches the context file. Step 9 gains one clause excluding a surfacing-linked `PB-NNNN` from the advisor eligibility list it holds (§ "Surfacing at brainstorm run-start"). |
| `skills/brainstorming/SKILL.md`, step 10 | touched | Three further edits: the Context-file existence guard and the close-out flip each take the same "launched carrying **or** set in run state by surfacing" widening as step 8; and the flip gains the `resolution: linked at brainstorm start → spec at <path>` wording (§ "Surfacing at brainstorm run-start"). |
| `skills/writing-plans/SKILL.md` | touched | `register` at its plan-save step, plus its Execution Handoff commit step extended to cover the plan file and the index line — `writing-plans` does not otherwise commit the plan (§ "Write paths" 1). |
| `skills/product-advisor/SKILL.md` | touched | De-dup step increments `observed:` instead of discarding the re-observation. |

### Mode boundaries

Each mode has one purpose, a defined input, and a defined output. They share the parse and the
ranking function and nothing else.

| Mode | Input | Output | Writes? |
|---|---|---|---|
| `browse` | optional query string | printed listing, then open conversation | only via an explicit accepted action |
| `surface` | topic string | ≤3 docs + ≤3 items, or nothing | **no file write.** A yes to the item-link question sets `PB-NNNN` in run state; the caller writes the `Promoted-from: PB-NNNN` context-file line later |
| `register` | path, keywords, hook, predecessor path (caller-supplied; may be *none*) | one appended index line | yes, ridden on the caller's commit |
| `reconcile` | none | diff report plus offers | only on acceptance |

## Data

### `docs/superpowers/doc-index.md`

```markdown
# Document Index

One line per document under `docs/`. Never content — the document is the content.
Status is one of `live`, `done`, or `superseded-by <path>`.

| path | status | keywords | hook | checked |
|---|---|---|---|---|
| docs/superpowers/specs/2026-07-24-self-actuating-backlog-design.md | live | backlog, decisions, promotion, triage | Decision lifecycle for PB items | |
| docs/plans/2025-11-22-opencode-support-design.md | superseded-by docs/superpowers/specs/2026-03-23-codex-app-compatibility-design.md | opencode, harness | Original OpenCode integration | |
```

Rendered as a markdown table with unaligned pipes: it renders correctly, and each document is
exactly one line so it diffs cleanly. A pipe inside a **`keywords` or `hook`** value is escaped
as `\|` — both are free text, so the same rule governs both.

**Field semantics**

- `path` — repo-relative. The unique key.
- `status` — `live`, `done`, or `superseded-by <path>`. A `superseded-by` target that is itself
  superseded is followed one hop only when reporting; chains are not resolved transitively. For
  `A → B → C`: report `A → B` and stop. If B is itself superseded, note that fact without naming
  B's successor — `A → B (B is itself superseded)`. Never chase to C.
  **`done` for a document** means its subject is finished and the document is now history — a
  shipped plan, a closed spike — so it is worth keeping but not worth resurfacing. It is set only
  by hand, from the browse conversation's mark-done action (§ "Write paths" 4); nothing sets it
  automatically, because nothing can tell from the filesystem that a document's work is over.
- `keywords` — comma-separated, written by whoever registered the doc.
- `hook` — one line, ≤80 characters. Never content. Over-long hooks are truncated at write time,
  never rejected.
- `checked` — a date, or empty. Set when a zero-inbound **`live`** document is confirmed still
  live. It is meaningless on a `done` or `superseded-by` row, which are already out of the bare
  view, and is left empty there. The date is obtained deterministically by running
  `date +%Y-%m-%d`, never recalled — the same discipline `product-advisor` applies to
  `current_date`. This applies to every date this feature writes.

`superseded-by` targets a document path, never a directory. Superseding a whole directory is
recorded one line per document.

**A second, smaller block** lives at the foot of the same file, holding offers the user has declined
(§ "Write paths" 2). It is separate because these are explicitly *not* indexed documents — they have
no keywords, hook or status, only a path, the **kind** of offer declined, a decline date, and — for
the one kind where a file exists to fingerprint — a `git hash-object` fingerprint that expires the
decline when that file changes:

```markdown
## Declined

| path | kind | declined | fingerprint |
|---|---|---|---|
| docs/README.opencode.md | unindexed | 2026-07-27 | 9f1e7c2ab3d84f60c5a1e0d7b28f4c6390ae51d2 |
| docs/plans/2025-09-01-removed-plan.md | missing | 2026-07-27 | |
| docs/plans/2025-11-22-opencode-support-design.md | dangling-target | 2026-07-27 | |
```

`kind` is one of `unindexed`, `missing`, or `dangling-target` — one per reconcile offer
(§ "Write paths" 2). **Only `unindexed` carries a fingerprint**, because it is the only kind whose
path names a file that exists; the other two are declines *about a path that is gone*, and a
deleted file cannot be hashed. For those two the fingerprint cell is empty and **the decline holds
until the path reappears** — if the file comes back, the offer is live again. This is why the
decline-expiry rule is stated per kind and not as one blanket "until the file changes".

A path may appear in the index or in `## Declined` under kind `unindexed`, never both; indexing a
declined path removes its `unindexed` row. The other two kinds are declines about rows already in
the index and coexist with them.

**Parse boundary.** In **both** tables, rows are identified positionally among the lines whose
first non-whitespace character is `|`: the first is the column-header row, the second is the `---`
separator, and **every `|`-line after those two is a data row**. Both tables carry their own header
and separator and both pairs are skipped — the declined table's
`| path | kind | declined | fingerprint |` and its `|---|---|---|---|` are themselves well-formed
4-column rows, so without this they parse as declines for the paths `path` and `---`, and the
malformed-declined-row rule never catches them because they are not malformed.

The index table's parse runs from its separator and
**terminates at the first line beginning `##`, outside any fenced block**. `## Declined` is the
only heading the schema defines; any other `##` heading also terminates the index table, and rows
between it and `## Declined` are ignored with one warning. Rows below
`## Declined` are parsed under the declined schema (4 columns), never under the index schema
(5 columns) — without this an ordinary declined row reads as a malformed index line and warns on
every single invocation. The § "Error handling" rule for a malformed declined row applies only
below that boundary.

**Inbound reference count is computed at read time, never stored.** A stored count would go stale
on every edit of any document; a computed one cannot. This is why there is no `inbound` column.

It is the sole ordering key of the bare view's document section, so the count is pinned exactly,
in four parts:

1. **What is matched** — the **repo-relative path** as it appears in the `path` column
   (`docs/plans/2025-11-22-opencode-support-design.md`), as a literal substring. Never the bare
   filename: filenames repeat across `plans/` and `specs/`, and a bare-filename match would credit
   the wrong document.
2. **Self-references do not count.** A document naming its own path — a plan whose header cites
   itself — is not an inbound reference.
3. **Every `.md` under `docs/` is a reference source**, including the files excluded from the
   index — with **exactly one exception, `docs/superpowers/doc-index.md` itself**. A
   `*.context.md` citing a spec, or `product-backlog.md` citing one in a `resolution:` line, is a
   real inbound reference and the strongest possible evidence the document is not an orphan: the
   exclusion list governs what is *indexed*, not what can *refer*. The index is the one file that
   cannot refer, because it is a **registry, not a reference** — every indexed path appears
   verbatim in its own `path` column, so counting the index as a source would give every document
   an inbound count of at least 1, permanently empty the orphan block, and stop D8 firing for
   anything. It must be excluded as a source explicitly, not merely left out of the index.
4. **Distinct source files, not occurrences.** A plan citing one spec eleven times is one inbound
   reference, not eleven. `grep -roh` returns occurrences and is therefore the wrong tool.

Which is to say, per indexed path:

```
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
filters drop the self-match and the registry, and are themselves `-F` (fixed-string) and `-x`
(whole-line) so the path is never read as a regex — a plain `grep -v "^<path>$"` would treat its
dots as wildcards.

**Indexable set:** every `.md` under `docs/`, minus exactly three exclusions —

1. `*.context.md` — derived by the burndown pass (8 of this repo's 44 files, measured 2026-07-27);
2. `docs/superpowers/product-backlog.md` — the other noun, not a document;
3. `docs/superpowers/doc-index.md` — itself.

In this repo that leaves **35 indexable documents** (44 − 8 context − 1 backlog; `doc-index.md`
does not exist yet, so it subtracts nothing).

The exclusion list lives in the skill and is **not configurable**. Documents outside `docs/`
(root `README.md`, `CLAUDE.md`) are out of scope.

### `docs/superpowers/product-backlog.md`

One added line per entry:

```markdown
- observed: 3 · last 2026-07-27
```

A **missing `observed:` reads as `1 · last <the entry's origin date>`** — the same
backward-compatibility discipline the missing `decision:` line already has. All 15 existing
entries stay valid; **no backfill is performed and none is needed**.

Count and last-date only, not the full date list: fixed width, and `origin:` already records the
first observation.

`product-advisor`'s de-dup step (SKILL.md step 4) currently detects a re-observation, surfaces
the stored prose, and discards the observation — its own text says "an observation date may
optionally be appended". This design makes that mandatory and counted.

**This requires amending that clause, not just reading it generously.** The same sentence says
"do not modify the entry body", and `observed:` lives in the entry body. So
`skills/product-advisor/SKILL.md` step 4 must be edited to carry an explicit carve-out: the body
stays frozen *except* the `observed:` line, which the re-observation branch increments and
re-dates. Without that edit the two instructions contradict each other and the stricter one wins.

The increment dirties `product-backlog.md`, so it is picked up by the parents' existing "commit
the backlog only if dirty" condition at spec, plan and impl — **no new commit and no new commit
condition**. That, plus the one-clause skill edit, is **the entire cost of the new signal**: no
new pass, no new dispatch.

## Ranking

Two modes over **one shared set of ordering keys**. This is the single statement of D9's
"one function", and both modes are read against it: **the importance keys below are identical in
both modes; the layout is not.** Query mode segments the two nouns under relevance bands; bare
mode has no relevance signal to band by, so it segments them into blocks ordered by those
same keys (§ "Bare mode").

### Relevance bands

Relevance is host judgment with no score, so it cannot be a sort key and cannot produce a
well-defined tie. Instead the host assigns each candidate row to exactly one of **two named
bands**, and the bands — not a number — are the primary order:

| Band | Test | Example against the query "spend" |
|---|---|---|
| `direct` | The row **is about** the query. | An item titled "Report what a run actually spent" — or the config spec, whose subject *is* the model and limit knobs that set what a run spends. |
| `related` | The row **bears on** the query without being about it. | PB-0015, "Tell upgrading users their defaults changed": its subject is the upgrade notice, and spend is one of the things the notice mentions. |

**The band test reads an item's title, `summary:`, `value:` and `suggestion:`, and a document's
`path`, `keywords` and `hook` — it never opens the document.** Those fields are the entire input.
The index row is the document's stand-in, which is what keeps banding cheap and keeps the command
at zero dispatch; opening documents to band them would quietly turn a browse into a scan.
**A row about only one term of a multi-term query is `related`, not `direct`.**

All `direct` rows print above all `related` rows. **Within a band**, the importance ordering below
applies strictly. Anything the host would not put in either band is below the relevance floor and
is **not printed at all** — there is no third band and no ranked-last tail.

Two bands, not five: the host can defend "is about it" versus "bears on it" consistently across
sessions, which is what makes the ordering reproducible. A finer scale would be invented precision.

### Importance

**Items** — decision bucket, then `observed` descending, then age descending, then `PB-NNNN`
ascending.

| Rank | Bucket | Rationale |
|---|---|---|
| 1 | `promoted-now` | "Do this next" — the user said so. |
| 2 | `promoted` | Committed, not yet scheduled. |
| 3 | `undecided` | Never ruled on. |
| 4 | `kept-open` | Explicitly muted; collapses to a count. |

**The bucket is the `decision:` field; a missing `decision:` reads as `undecided`.** That is the
common case, not an edge case — PB-0002, PB-0003 and PB-0005 are `open` today with no `decision:`
line at all. **Hiding is governed by `status:`, a separate field — `done` and `wontfix` are
statuses, not buckets.** `done` and `wontfix` are hidden unless `--all`.

**`observed` is the re-observation count, written `N · last <date>`. The sort uses `N` only** — the
trailing date is provenance, not an ordering key, which is what makes "descending" well defined on
a two-part value. **A missing `observed:` reads as `1 · last <the entry's origin date>`**, never as
zero: the field ships in a later task than this section, and no live entry carries one yet, so
absent is the normal reading rather than the exception. Both examples below print `obs 1` for
exactly that reason.

**An item's date is its `origin:` date** — not its `decision:` date and not its `resolution:` date,
both of which record when someone *acted* on the entry rather than when it arrived. They diverge in
practice: PB-0007 carries `origin: … 2026-07-24` and `decision: kept-open · 2026-07-27`. An entry
with no parseable `origin:` date sorts last within its bucket, above only the `PB-NNNN` tiebreak.

**Documents** — inbound reference count ascending (zero first), then age descending, then path
ascending. Non-`live` documents are excluded from the bare view.

**`checked` is never an ordering key. It only ever partitions** — checked orphans collapse into a
count line rather than sorting lower (§ "Bare mode"), and `--all` expands that count line back
inline **without changing anyone's position**. The keys above are the whole order in both views.
`--all` does include non-`live` documents, which are most of what it adds; they take their place by
inbound count, age and path like everything else.

**Amended 2026-08-03** (§ "`--all` is a union of two things, and only two"). This previously made
`checked` an ordering key under `--all`, which then required two further conditions bolted to it —
order by `checked` only among `live` rows, and sort non-`live` rows after all `live` rows at equal
inbound count — because `checked` is meaningless on a `done` or `superseded-by` row and empty there
by construction. Without both, every superseded document floated above the orphans the user had
confirmed still live, which are the exact rows `--all` is opened to inspect. **Two conditional rules
existing solely to repair a third is the signal that the third should not exist.** Making `checked` a
pure partition deletes all three: expansion changes what is printed, never the order it prints in.

**Age** — for both nouns, days since the document's or entry's date. A document's date is the
`YYYY-MM-DD` **filename prefix** where the filename has one; **a prefix that is not a real calendar
date is treated as no prefix, and the git fallback runs** — `2026-13-45-foo.md` has the shape
without the meaning, and shape alone would resolve it to nonsense. Where no usable prefix exists
(`README.codex.md`, `testing.md`, `polyglot-hooks.md`), it falls back to the
file's first-commit date:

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
the current document's age, not its ancestor's. If neither resolves —
an untracked file with an undated name — the document **sorts last within its inbound-count group**,
above only the path tiebreak. There is deliberately no date column in the index: a stored date
would be a second thing to keep true, and both sources here are already authoritative.

The trailing id/path key exists so the order is **total** — but only *given a band assignment*.
Every key above it can tie, and two runs of the same query must print the same order or the output
stops being trustworthy. The bands are therefore the only place a rerun can diverge, which is
exactly why the band test above is pinned to a fixed list of fields.

**Across the two nouns: items print before documents in both modes** — within a band in query mode,
and as the block order in bare mode. Their importance keys
are different scales and are not comparable; the tie-break is that an item is an undischarged
decision and a document is a reference. Interleaving therefore happens *between* bands — a
`direct` document outranks a `related` item — not inside one.

### Query mode — `/backlog spend`

Both nouns in one list, banded by relevance and ordered by importance within a band, each row
carrying **the fragment that actually matched, labelled with the field it came from** — for an
item one of `summary:` / `value:` / `suggestion:` (or the title), for a document one of `path` /
`keywords` / `hook`. Printing a fragment that does not contain the match makes the ordering
uncheckable, so the row prints whichever matched field carries it. Run against this repo's real
backlog on 2026-07-27, with the index populated:

```
PB-0011  Persist a cross-run spend history           open · undecided · obs 1 · 0d
         ↳ summary: "...so a user can tell whether turning a knob actually saved anything"
PB-0012  Named spend profiles (economy/default/thorough)
                                                     open · undecided · obs 1 · 0d
         ↳ value: "...their actual intent is almost always one of two sentences:
                    'I want this cheaper' or 'this one matters, spend more'"
PB-0014  Report spend in money, not just dispatches and tokens
                                                     open · undecided · obs 1 · 0d
         ↳ summary: "Report spend in money, not just dispatches and tokens"
docs/superpowers/specs/2026-07-26-configurable-models-and-limits-design.md
                                                     live · 3 inbound · 1d
         ↳ keywords: "models, limits, spend, config resolution"
PB-0015  Tell upgrading users, once, that their default models and per-run spend just changed
                                                     open · undecided · obs 1 · 0d
         ↳ summary: "...their default models and per-run spend just changed"

5 matches · 10 open items and 35 docs searched
```

**Why that order, band by band.** `direct` holds PB-0011, PB-0012, PB-0014 and the config spec —
each is *about* spend. All three items sit in the same decision bucket (`undecided`) with the same
`observed` (1) and the same age (all three were logged 2026-07-27), so every importance key ties
and the total-order tiebreak — `PB-NNNN` ascending — decides; the document follows them because
items precede documents within a band. `related` holds PB-0015 alone: it is an upgrade-notice
item that *bears on* spend without being about it, so it prints below the `direct` document. That
is the interleaving — a document above an item, decided by band, not by noun.

PB-0009 ("Report what a run actually spent...") is the strongest `direct` match of all and is
**absent**: it is `status: done`, and `done` is hidden without `--all`.

**Relevance floor.** Weak matches are not shown ranked-last; they are not shown. Below `related`
is the floor — there is no third band. Zero matches prints one honest line —
`nothing in the backlog or index touches "clustering"` — never a padded list. The floor is the
host's judgment, not a numeric threshold, because there is no score to threshold; the two named
bands are what make that judgment reviewable rather than arbitrary.

**The trailing count line is required.** Without it, an empty or short result is
indistinguishable from a broken read.

After printing, the chat stays open. Discussion is the point of the command.

**On document records being thinner than item records:** the index line is not thin, it is
*distilled* — keywords and hook written at registration by whoever knew the document's topic.
That is frequently a better match target than an item's 300-word `value` paragraph, so no
per-type correction is applied. If practice shows one noun systematically drowning the other,
the fix is better hooks, not a quota.

### Bare mode — `/backlog`

**Two segmented blocks, not one interleaved list.** Items are printed under their decision
buckets, documents under their own heading, both ordered by the importance keys of § "Ranking".

This repo on 2026-07-27, with the index populated **and an earlier session having marked 15 orphans
`checked`** — on a genuine first run nothing is checked yet, so all 20 print in full and there is
no `checked` count line:

```
undecided
  PB-0002  Resume an interrupted long autonomous run       obs 1 ·  3d
  PB-0003  Signal the developer when a long run finishes   obs 1 ·  3d
  PB-0004  Detect organic brainstorms of open items        obs 1 ·  3d
  PB-0005  Rediscovery path for dismissed ideas            obs 1 ·  3d
  PB-0007  Capture own product idea mid-run                obs 1 ·  3d
  PB-0011  Persist a cross-run spend history               obs 1 ·  0d
  PB-0012  Named spend profiles (economy/default/thorough) obs 1 ·  0d
  PB-0013  Personal config silently caps the project layer obs 1 ·  0d
  PB-0014  Report spend in money, not dispatches           obs 1 ·  0d
  PB-0015  Tell upgrading users their defaults changed     obs 1 ·  0d

unreferenced — still live?
  2026-01-22-document-review-system.md                    186d
  2026-03-23-codex-app-compatibility.md                   126d
  2026-05-04-burndown-reviews.md                           84d
  2026-06-04-opus-subagents-and-leaf-workflow-escalation.md 53d
  2026-06-05-delegating-research-spikes.md                  52d
  15 more, checked
  15 more indexed, all referenced
```

Rows print the full repo-relative `path`; filenames are abbreviated in every example in this spec
so that quoting one does not add an inbound reference to the document it names.

Every open entry in this repo is currently `undecided`, so only that bucket prints. The
`promoted-now`, `promoted` and `kept-open` buckets print above and below it in the same shape when
entries land in them — the four-bucket order is specified in § "Importance"; this repo simply has
no entry in the other three today.

Within `undecided`, `observed` ties at 1 across all ten, so age descending orders them (the five
2026-07-24 entries before the five 2026-07-27 ones) and `PB-NNNN` ascending settles the rest.

The document section **cuts where inbound > 0** — a real cutoff, not an arbitrary cap: at one or
more inbound references there is nothing to act on, so the remainder becomes a single count line.

**The counting basis, stated exactly.** Of this repo's 35 indexable documents, **20 have zero
inbound references and 15 have at least one**, measured 2026-07-27 by the § "Data" rule — every
`docs/**.md` counts as a source, with the document itself and `doc-index.md` excluded — **and with
this spec and its context file also excluded as sources**, because a spec that discusses documents
is not a reference to them. That exclusion is the stated basis for every figure in this spec. Which
of the 20 are `checked` is not measured — that depends on session history, so the 5-printed /
15-collapsed split in the example above is illustrative of the collapse, not a second measurement.

**Known limitation: literal-substring counting is inflated by meta-documents.** Rule 1 counts any
literal mention of a path, so a document whose job is to *discuss* other documents credits every
path it cites — and the instability that produces is measured, not hypothetical: across three
drafts of this one spec the count read 20, then 12, then 8, purely because each draft enumerated
more paths in full repo-relative form. Naming an orphan destroys its orphan status. The same rule
under-counts documents cited by bare filename. Both errors push the same way — treat the count as a
prompt, never a verdict. That is the
strongest available statement of why **inbound count is a heuristic prompt to look, not proof of
abandonment**, and why the `checked` action exists — the user, not the count, decides whether a
document is still live.

`checked` suppresses rather than reorders (§ "Write paths" 3), because reordering leaves every
zero-inbound document printing on every invocation forever, which is the nagging the field exists
to stop.

### Arguments

Four **mutually exclusive forms**, plus one **modifier that composes with the listing forms**:

| Argument | Kind | Effect |
|---|---|---|
| *(none)* | form | Bare view above. |
| free text | form | Query mode. |
| `PB-0012` | form | That one item in full — stored `value` and `suggestion` prose, **plus its history lines**. |
| `index <path>` | form | Index one document by hand: invokes the skill in `register` mode for that path (§ "Write paths" 1), prompting for keywords and hook. |
| `--all` | modifier | **Listings only.** Expand every collapsed line, and include `done` / `wontfix` items and `done` / superseded documents. No effect on the `PB-NNNN` or `index` forms. |

A bare `PB-NNNN` is read as the lookup form, never as query text. To search for the literal string,
use it inside a longer phrase (`/backlog what happened to PB-0012`), which is free text. A first
word of exactly `index` followed by a path is the index form; anything else is free text.

**What `index` accepts.** The remainder must be a path that exists under `docs/` and is in the
indexable set; anything else — `/backlog index notes about clustering` — is treated as free text and
runs as a query, so the index form can never swallow a search. A nonexistent path, or one the
exclusion list covers (`*.context.md`, `product-backlog.md`, `doc-index.md`), is refused with a
one-line message and no write. An **already-indexed path updates its row in place** — `keywords` and
`hook` are re-prompted, `status`, `checked` and `superseded-by` are preserved — so re-indexing is
how a bad hook or keyword list is fixed, and no duplicate line is ever appended.

**Why `index <path>` exists.** Self-registration covers only specs and plans, because only
`brainstorming` and `writing-plans` call `register`. **Nothing registers an idea doc, handoff,
spike or research note** — which is exactly the class § "Problem" builds its case on
(`docs/ideas/listener-audio-grounding.md` is an idea doc). Without this form those documents reach
the index only through reconcile's opt-in backfill, whose decline is remembered, so a user who
declines once and later writes an idea doc has no way to add it. This is one argument on an
existing command invoking an existing mode, not a new skill and not a new write path.

### `--all` is a union of two things, and only two

`--all` means **show more rows**, in exactly two ways, and it applies **only to listings**:

1. **Expand every collapsed count-line** — the `kept-open` item bucket, the checked orphans (with
   their dates), the referenced-document tail, and the previously-declined unindexed paths.
2. **Include hidden statuses** — `done` / `wontfix` items and `done` / superseded documents.

Both are honestly the same request, which is why they stay one flag rather than becoming two. What
they are *not* is an ordering instruction: expansion changes which rows print, never the order they
print in (§ "Ranking" — `checked` is a pure partition).

So `/backlog --all` is the bare view with all four count-lines expanded and closed rows restored, and
`/backlog spend --all` is the same query with hidden statuses restored — which is how PB-0009 becomes
visible in the § "Query mode" example.

**`--all` does nothing on the `PB-NNNN` and `index` forms.** Amended 2026-08-03: it previously also
meant "print the entry's history lines" on `/backlog PB-0012 --all`, which is a third, unrelated
sense — neither of the two above applies to a single-entry lookup, because one entry has no collapsed
lines and a `done` / `wontfix` id already looks up without `--all` (below). A flag that means
something different depending on which form it modifies is a flag doing two jobs.

**Instead, an explicit `PB-NNNN` lookup always prints the history lines** (`origin:`, `observed:`,
`decision:`, `resolution:`) alongside the prose, with no modifier. Naming an entry is an explicit
request for that entry, and the same reasoning that makes a `done` id look up without `--all` makes
its history print without one: answering "what happened with PB-0012?" while withholding the decision
trail behind a flag is the same absurdity, one step further in.

**Unknown or malformed id.** `/backlog PB-9999` prints one line —
`no such entry: PB-9999 (highest is PB-0015)` — and stops. `/backlog PB-12` or `/backlog PB-abc`
prints `not a PB id: PB-12` and stops. Neither falls back to a free-text search: silently
reinterpreting a typo'd id as a search string produces a confidently wrong result, which is worse
than a refusal. Neither is an error condition — nothing is written, nothing warns.

**A `done` / `wontfix` id looks up normally**, without `--all`. `--all` governs *listings*, where
hiding closed entries keeps the view actionable; an explicit id is an explicit request for that
entry, and answering "what did we decide about PB-0009?" with silence would be absurd. The
`resolution:` line prints with it.

**Matched fields — one definition, used by both `browse` and `surface`.** A query is matched
against, for items: the entry title, `summary:`, `value:` and `suggestion:` prose; and for
documents: `path`, `keywords` and `hook`. Nothing else — not `origin:`, not `resolution:`, not
document *contents*, which are never read for matching. `browse` and `surface` use this same list,
so a topic that surfaces at run-start provably also finds the same rows under `/backlog`.

No `--status` or `--decision` flags. The bare view already buckets by decision, and free text
plus conversation covers the rest; flags that duplicate the default view do not earn their place.

## Surfacing at brainstorm run-start

`brainstorming`'s run-start precondition gains a second check, **after** the existing
`promoted-now` launch check resolves. Ordering matters: launching a promoted item changes the
run's topic, and surfacing must match the topic the run actually proceeds with, not the abandoned
one.

Output is deliberately quiet — at most 3 documents and 3 items, relevance floor applied, printed
as a short block rather than the full browse layout. On no match it prints nothing at all.

**Item matches trigger one question**, which is the transfer prompt's open question 5 and is
identical to backlog item **PB-0004** ("Detect organic brainstorms of open backlog items and
offer to link them"):

> This looks like PB-0012 — link this brainstorm to it so the entry closes when the spec
> converges?

**One question, about one item — the same rule `register` applies to supersession.** `surface`
returns up to 3 items, and several can match a topic at once. The item-link question is asked about
the **single strongest match only**; the others are printed as context and left alone, reachable
later through `/backlog`. If the host cannot separate two matches by strength it asks about
neither and says so in one line. Linking a run to two items is not meaningful — the run produces
one spec — and a run-start pause that repeats per match is the noise this section is built to
avoid.

**On yes, nothing is written yet.** At run-start there is no context file to write into: the
context file is created by the burndown pass at `brainstorming` step 8, and its name derives from
the spec basename, which does not exist until step 6. Instead the yes **sets `PB-NNNN` in run
state** — exactly what the existing `promoted-now` launch path already does when it carries
`PB-NNNN` into the invocation. Nothing new is introduced; a second producer is added to a value
the run already knows how to hold.

The `Promoted-from: PB-0012` line is then written **at context-file creation time**. There are two
such sites in `brainstorming`, and this design touches the primary one:

- **Primary — step 8 sub-step 1**, where the burndown pass writes `<artifact_basename>.context.md`.
  This is where the line is written on every normal run. Its current text keys off "if this run was
  **launched carrying** `Promoted-from: PB-NNNN`" — a launch parameter — so a `PB-NNNN` set
  mid-run by surfacing would not satisfy it and the link would be silently lost on exactly the runs
  where the burndown does run. **The one-clause edit:** write the line if the run was launched
  carrying `Promoted-from: PB-NNNN` **or** has a `PB-NNNN` set in run state by run-start surfacing.
- **Fallback — step 10's "Context-file existence guard"**, which creates the context file minimally
  when the burndown was skipped (`burndown_intent == skip`, or skipped by config). It stays the
  fallback it already is, but it needs **the same widening**: its condition reads "when this run
  **carries** `Promoted-from:` or a `deferred-request`" — the identical launch-parameter phrasing.
  A surfacing-set `PB-NNNN` is not *carried*, so on a skipped burndown the guard never fires, no
  context file is created, and the close-out flip has nothing to read back — the linked entry is
  never closed. **The edit:** fire when the run was launched carrying `Promoted-from: PB-NNNN` **or**
  has a `PB-NNNN` set in run state by run-start surfacing.

Downstream of either site, the close-out flip specified in
`docs/superpowers/specs/2026-07-24-self-actuating-backlog-design.md` needs **the same widening**.
Its condition currently reads "if this run **carries** `Promoted-from: PB-NNNN`" — the identical
launch-parameter phrasing that is fatal at step 8 — so `brainstorming` step 10 takes the same edit:
fire if the run was launched carrying `Promoted-from: PB-NNNN` **or** has a `PB-NNNN` set in run
state by run-start surfacing. Its `resolution:` wording also differs, per the paragraph after next.
This design implements PB-0004 rather than deferring it.

**Precedence against the advisor gate.** A surfacing-linked item is on two write paths in
`brainstorming` step 10: the product-advisor gate's decision-outcome set, and the promotion
close-out below it. Left unresolved, a user answering "keep open" or "dismiss" at the gate would
have that same entry flipped to `done` moments later by the close-out. So: **a surfacing-linked
`PB-NNNN` is excluded from the advisor gate's eligibility list** — it is already linked to this
run, and asking the user to rule on an item whose fate this run has already decided is a question
with no honest answer. The close-out then owns it uncontested. **`skills/brainstorming/SKILL.md`
owns this exclusion**, at **step 9**, where the list returned by `product-advisor` is held for the
gate to rule on at step 10 — step 10 only consumes it; `product-advisor`'s own
eligibility computation is untouched, because the exclusion is a fact about this run, not about the
entry.

**And it gets its own wording.** The promoted-launch close-out writes
`resolution: promoted → spec at <path>`, which would be factually wrong here — nothing promoted
this item; the run found it. A surfacing-linked close-out writes
`resolution: linked at brainstorm start → spec at <path>` instead. Same transition, accurate
provenance.

**Closing PB-0004 itself.** PB-0004 is `open` today, so shipping this feature without an explicit
transition would leave it resurfacing forever. It moves to `status: done` with
`resolution: folded into spec docs/superpowers/specs/2026-07-27-backlog-browsing-and-doc-index-design.md`,
performed **at this brainstorm's own review gate**, under the existing parent-owned fold-in
transition contract — the same mechanism that already closes an entry a spec absorbs. The
implementation must **not** close it: doing so would be a second write to an already-`done` entry,
and the entry is closed before implementation starts.

**Both examples in § "Ranking" are as-measured *before* that gate closes it.** They show PB-0004
`open` and `10 open items` because that is the repo's true state while this spec is being written.
Once the gate resolves, the repo has **9 open items and PB-0004 is absent from both views** without
`--all` — it is `done`, and `done` is hidden.

**Suppression, stated signal by signal.** The launch check's skip list is *not* inherited
wholesale. Its carve-outs exist to stop launch-offer recursion, which has nothing to do with
showing a document, and blanket inheritance would disable document surfacing on exactly the runs
most likely to have a pre-written idea doc holding the answer — the § "Problem" worked example is
that shape precisely.

| Condition | Item-link question | Document surfacing |
|---|---|---|
| Downstream pipeline transition (spec → plan → impl) | skipped | skipped — the topic is already fixed and was surfaced against at its start |
| Run carries `Promoted-from:` | **skipped** — the run is already linked to an item | **still fires** — a promoted run needs the prior art most |
| One-shot `resume-skip` marker | skipped | **still fires** — the marker suppresses one launch offer, not the run's context |
| Non-interactive run (`claude -p`, cron) | **skipped** — nobody can answer it; the skip is noted in one line, exactly as `register` degrades its supersession prompt (§ "Write paths" 1) | **still fires** — printing is not asking |
| `backlog_surfacing = disabled` | skipped | skipped |
| `backlog_registration = disabled` | unaffected | unaffected |

Only the last row is a whole-feature off switch. The rest are per-signal, because the two signals
fail differently: a redundant item-link question is noise, a withheld document is the failure this
design exists to prevent.

## Write paths

**Browsing never mutates.** Every write is an explicit action taken or accepted. There are four.

### 1. `register` — at document write time

Callers: `brainstorming` step 6 (writing the spec) and `writing-plans` at its save step. Both
already hold the path, the topic, and a one-line hook, so the append costs nothing extra. Status
is `live`.

**One manual caller**, `/backlog index <path>` (§ "Arguments"), for the document classes nothing
self-registers — idea docs, handoffs, spikes, research notes. It is the same mode with the same
rules; it differs only in that the user is prompted for keywords and hook rather than the caller
supplying them, that on an already-indexed path it updates that row in place rather than appending
(§ "Arguments"), and that its predecessor path is always *none*.

Gated by `backlog_registration` (§ "Configuration"): `enabled` registers and may prompt, `quiet`
registers and never prompts, `disabled` does neither.

**Supersession prompt.** Compare the new document against `live` index entries; on a strong topic
match ask once, **default No**:

```
? Does this supersede docs/.../2026-07-27-backlog-browsing-design.md
    [No, both live (default)]  [Yes]  [It extends it]
```

`It extends it` records nothing — both stay `live`. It exists so the honest answer to a related
but non-replacing document is not forced into `Yes` or a bare `No`.

**Exactly one question, about exactly one document.** Several `live` entries can match strongly at
once — a spec, its plan, and an earlier revision of the same subject all match a new spec on the
same topic. Only the **single strongest match** is asked about. Other matches are left alone and
can be marked superseded by hand while browsing (§ "Write paths" 4), which is the low-frequency
case and already has a home. "Ask once" means **once per `register` call**, not once per matching
entry: a document write must cost at most one interruption, or the prompt becomes the thing people
disable. If the host cannot separate two matches by strength, it asks about neither and says so in
one line — a coin-flip prompt is worse than no prompt.

**It must not misfire on a chain**, which is a continuation and not a replacement. The exclusion is
concrete rather than heuristic: **skip the prompt when the match is the run's own predecessor
artifact**. Both callers supply that path as `register`'s `predecessor path` input:

- **`writing-plans`** passes the spec it is writing *from* — it knows the path because it read it.
- **`brainstorming`** passes the **originating idea or handoff document when the run was seeded
  from one**, and *none* otherwise. This is not a hypothetical: idea → spec is the identical chain
  shape, nothing excludes `docs/ideas/` from the index, and **this very design cycle is a live
  instance** — `docs/ideas/backlog-browsing-and-doc-tracking.md` → this spec. Without the input,
  every spec written from an idea doc would prompt to supersede the idea doc that produced it.

Any other strong match still prompts. A caller that passes *none* simply has no exclusion.

**Non-interactive runs degrade `enabled` to `quiet`.** The prompt is an interactive pause, and
decision 3 rests on this feature working in headless and cron runs where there is nobody to answer
one. Under the shipped default a `claude -p` spec write would otherwise block or error — a
violation of § "Error handling"'s governing rule. So when the run is non-interactive, `register`
**appends the index line and skips the supersession prompt**, exactly as `quiet` does, and notes
the skip in one line. Nothing is lost that cannot be recovered: supersession is markable by hand
while browsing, which is already the specified path for every match the prompt does not cover.

**No new commit, but the commit site differs by caller.** `brainstorming` step 6 commits the spec
it writes, so the index line rides that commit. `writing-plans` does **not** commit the plan
document — its "Step 5: Commit" is part of the plan *template*, an instruction to whoever later
executes the plan — so there is no plan-save commit to ride, and an append there would sit
uncommitted with no named owner. Its **Execution Handoff** is the commit site, but the commit
already there is *inside* the advisory block and is omitted on any of three — a `No suggestions.`
run, an intent skip (`advisor_intent == skip`), or a config-gated skip. As extended by this design
the commit is **unconditional with respect to those three omit conditions** — it does not sit
inside the omitted block — and its condition broadens from "`product-backlog.md` is dirty" to "any
of the plan file, `doc-index.md`, or `product-backlog.md` is dirty", with the backlog folded in
only if it too is dirty. No new commit is created at either caller.

### 2. `reconcile` — at `/backlog`, both modes

An `ls` of indexable paths diffed against index paths. **No reads of indexed document *bodies***,
so it runs on every invocation. Its one non-trivial cost is the decline check: one
`git hash-object` per `## Declined` row of kind `unindexed`, bounded by the size of that block and
by nothing else. Rows of kind `missing` or `dangling-target` carry no fingerprint and cost a path
existence test. It reports three things:

```
3 docs are not indexed — index them now?
1 index line points at a path that no longer exists — remove it?
1 superseded-by target does not exist — fix it?
```

None is auto-applied. On acceptance the host reads **only the head of each file** — title,
frontmatter, opening paragraph — never the whole document. A one-line hook cannot need more than
that, and it keeps the one genuinely expensive path from being expensive.

**Reconcile never fires the supersession prompt, at any value of `backlog_registration`.** It
writes index rows, but a ten-document batch that also asked ten supersession questions would be
unusable, and the prompt's whole justification is that a *single* document write costs at most one
interruption. Supersession on a reconcile-created row is marked by hand while browsing
(§ "Write paths" 4) — the same route every non-strongest match already takes. This holds under
`disabled` too: reconcile being the only path into the index there does not make it an ungoverned
one, because the only thing `backlog_registration` gates that reconcile could inherit is the
prompt, and reconcile never asks it.

**Existence is checked on both path columns.** `path` and the `<path>` inside
`superseded-by <path>` are equally capable of going stale, and a dangling `superseded-by` is worse
than a dangling `path`: it silently hides a `live` document behind a target that no longer exists.
The offer is to repoint it or clear it back to `live`; it is never auto-removed.

**Renames are recognised, not re-registered.** Reconcile is a set difference over paths, so a
`git mv` presents as one missing path and one unindexed path, and accepting both offers
independently discards that document's curated `keywords`, `hook`, `status`, `superseded-by` and
`checked` — the entire hand-written value of the row. Renaming a dated spec or plan file is
routine, so this is not an edge case. Therefore: **when exactly one missing path and exactly one
unindexed path are offered in the same run, offer "renamed?" as a third option**, and on
acceptance **carry the existing row forward intact**, changing only `path`. With more than one on
either side the pairing is ambiguous and no rename is offered — the two independent offers stand,
and the user can still repoint a row by hand.

**A declined offer stays declined.** Without this, reconcile re-offers the same paths on every
single invocation with no way to say no permanently — which is the nagging that § "Bare mode"
identifies as fatal, applied to the one mode that runs unconditionally. Declining is remembered
the same way `checked` remembers an orphan:

- The declined path, **the kind of offer declined**, and — for kind `unindexed` — a content
  fingerprint (`git hash-object <path>`, deterministic and dependency-free) are recorded in a
  `## Declined` block at the foot of `doc-index.md` (§ "Data"). One file, one place to look, and it
  diffs in PRs like everything else.
- **Kind `unindexed`: not re-offered until the file's content changes** (fingerprint mismatch). An
  edited document is a new question; an untouched one is not.
- **Kinds `missing` and `dangling-target`: not re-offered until the path reappears.** These are
  declines about a file that no longer exists, so there is nothing to fingerprint — a deleted file
  cannot be hashed, and a decline that could not be recorded would re-print forever. The absence of
  the path *is* the condition; if it comes back, the offer is live again.
- **Dead declined rows are pruned.** Reconcile drops a `## Declined` row of kind `unindexed` whose
  path no longer exists under `docs/` — a declined document that is later deleted or renamed leaves
  a row whose fingerprint can never match again, and a row that can never fire is noise in a file
  people read. (The other two kinds are *defined* by a missing path and are never pruned for it;
  they clear when the underlying index row is fixed or removed.)
- After the first decline, the unindexed-path offer **collapses to a single count line** —
  `4 unindexed docs, previously declined` — matching the collapse the muted `kept-open` bucket and
  the checked orphans already get. `--all` expands it.

**First-run backfill.** In this repo the first invocation offers to index **35 documents** at once
— the largest single cost in the design. It is opt-in and one-time.

**The read is cheap; the writing is not.** "Head-reads only" is true and is *not* the real cost.
The actual work is synthesis: composing a defensible comma-separated keyword list and a ≤80-character
hook for each of 35 documents. That is 35 small acts of judgement, and judgement degrades across a
long batch — the fortieth hook in one sitting is a worse hook than the first. Since § "Ranking"
rests the whole document-matching case on hooks being *distilled* rather than thin, a batch that
produces tired hooks defeats the feature more thoroughly than not backfilling at all.

So **batching is the default guidance, not the fallback**: reconcile offers the backfill **ten
documents at a time**, newest first, and asks whether to continue after each batch. Ten is small
enough to stay attentive through and large enough that four sittings finish this repo. Taking all
35 at once remains available for anyone who wants it, and declining entirely is always available —
the declined-path memory above means the offer does not then nag.

### 3. `checked` — marking an orphan reviewed

Stamps the current date on a zero-inbound `live` document confirmed still live. That **removes it
from the bare view's unreferenced list**, folding it into the `N more, checked` count line
(§ "Bare mode") until `--all` expands it. Suppression, not demotion — otherwise marking it changes
nothing the user can see.

### 4. Applying a decision — from the browse conversation

The explicit action the transfer prompt asks for. "Dismiss PB-0009, it's covered by the config
work" sets `status: wontfix` with the stated reason as `resolution:`. Document-side equivalents
are mark-superseded and mark-done.

These **reuse the transition table** in the self-actuating-backlog spec § "The decision question
sets". `/backlog` applies existing transitions; it defines none, and it never drives the batched
`AskUserQuestion` sweep — that stays `product-advisor`'s.

### Commits

`/backlog` has no parent, so it self-commits exactly as standalone `product-advisor` does — only
if a file actually changed, and only after the action that changed it. **A pure browse commits
nothing.** A failed commit is non-fatal: report it and continue, the files are written.

## Configuration

**Two** new rows in the `limits` section of `config/spandapowers.md`:

| key | shipped value | gates |
|---|---|---|
| `backlog_surfacing` | `enabled` | run-start surfacing in `brainstorming` |
| `backlog_registration` | `enabled` | self-registration at doc-write time, and the supersession prompt |

**`backlog_surfacing`** — recognized values exactly `enabled` or `disabled`. Shaped like
`workflow_escalation` rather than a `*.stages` row, because surfacing happens only at brainstorm
run-start — there are no stages to list.

**`backlog_registration`** — recognized values exactly `enabled`, `quiet`, or `disabled`:

| value | Registers new docs? | Fires the supersession prompt? |
|---|---|---|
| `enabled` (shipped) | yes | yes, on a strong match — **except in a non-interactive run**, where it degrades to `quiet` (§ "Write paths" 1) |
| `quiet` | yes | **never** — supersession is only ever marked by hand while browsing |
| `disabled` | **no** | no — `reconcile` becomes the only path into the index |

`quiet` exists so that anyone annoyed by the prompt — an interactive pause on every spec and plan
write — does not have to give up the index to be rid of it.

**What is *not* gated, and why.** `reconcile`'s offers run on every `/backlog` invocation
unconditionally. That is acceptable because an offer is not a write: it prints a line, it is
declinable, a decline is remembered — until the file changes for an unindexed-path offer, until the
path reappears for the two missing-file kinds — and repeat offers collapse to a count
(§ "Write paths" 2). Gating it would also be self-defeating — `/backlog` is itself the explicit
request, and a config row that switches off part of what the user just asked for is a trap. The
principle holds throughout: **every write and every interruption is gated; a declinable line of
output inside an explicitly-invoked command is not.**

`/backlog` itself is always available regardless of either row — invoking it is the explicit
request, the same carve-out `stage=standalone` receives in `product-advisor`.

**Touch points.** "Two new rows" understates the edit. Both rows must land in all of:

| File | Change |
|---|---|
| `config/spandapowers.md` § `limits` | two new rows at their shipped values |
| `config/spandapowers.md` § "Recognized values" | two new rows — `backlog_surfacing`: exactly `enabled` or `disabled`; `backlog_registration`: exactly `enabled`, `quiet`, or `disabled` |
| `config/spandapowers.md` per-key prose | a short paragraph each, matching the explanatory style the existing keys use — `backlog_registration`'s must explain `quiet`, which is not self-evident |
| `commands/config.md` § `scaffold` argument | `/spandapowers:config scaffold` writes **every recognized key, commented out, at its shipped value**, so both rows must be added to what it emits |

`/spandapowers:config`'s merged-table print needs no change — it prints the resolved `limits`
table with provenance and picks new rows up automatically. **Its dispatch-count arithmetic is also
unchanged** — this feature adds zero dispatches, so the "up to 72 config-governed subagent
dispatches" figure does not move.

## Error handling

Governing rule, inherited from `product-advisor`: **this can never block or break a run.** Every
failure degrades to a note and continues.

| Failure | Behavior |
|---|---|
| `doc-index.md` missing | Treated as empty. Created on first write — by reconciliation's create-it offer, or by `register` when a document self-registers before any `/backlog` has run. Never scaffolded empty: a file created to hold a real row is not empty. |
| `product-backlog.md` missing | Treated as empty (already-defined behavior). |
| Malformed index line | Skip that line, warn naming it, keep the rest — per-row fallback, matching config resolution. |
| Index path points at a deleted file | Reported by reconciliation with a remove offer. Never auto-removed. |
| `superseded-by` target does not exist | Reported by reconciliation with a repoint-or-clear offer. The row is read as `live` meanwhile, so the document is never hidden behind a dangling target. |
| Malformed row in the `## Declined` block | Drop that row — the offer simply becomes live again. Warn naming it. A lost decline costs one offer; a crash costs the command. Rows below the `## Declined` heading are parsed under the declined schema, so a well-formed declined row is **never** reported as a malformed index line (§ "Data"). |
| Supersession prompt reached in a non-interactive run | Degrade `enabled` to `quiet`: register, skip the prompt, note the skip in one line. Never block, never error (§ "Write paths" 1). |
| Missing `observed:` / `decision:` | Read as `1 · <origin date>` / `undecided`. No warning — absence is normal. |
| Duplicate index lines for one path | First wins; warn naming the path. |
| `index <path>` names a path that does not exist under `docs/` | Refuse with a one-line message. Nothing is written (§ "Arguments"). |
| `index <path>` names an excluded path (`*.context.md`, `product-backlog.md`, `doc-index.md`) | Refuse with a one-line message. Nothing is written (§ "Arguments"). |
| Self-commit fails | Non-fatal. Report; files are written and can be committed by hand. |
| Surfacing fails at brainstorm run-start | One-line note, brainstorm continues. Surfacing is never load-bearing. |
| `register` fails mid-run | One-line note; the spec or plan commit proceeds without the index line. Reconciliation catches it later. |

The last row is the safety net that makes self-registration acceptable: a missed registration is
always recoverable, because reconciliation independently rediscovers it from the filesystem.

## Testing

**Two tiers**, not three: one free and one that spends real money. The split is not "unit versus
integration" but **"is it a pure function of file content?"** — and that line falls in a different
place than it first appears.

**1. Fixture tests, no Claude session — free.** `tests/backlog/fixtures/` holds an index and a
backlog covering the awkward cases: missing `observed:`, missing `decision:`, a malformed row, a
duplicate path, a dangling `path`, a dangling `superseded-by` target, a `superseded-by` chain,
zero-inbound documents, a checked orphan and an unchecked one, a declined `unindexed` path whose
fingerprint still matches and one whose fingerprint has changed, a declined `missing` row whose
path is still absent and one whose path has reappeared, a declined `unindexed` row whose path has
since been deleted (must be pruned), a rename (one missing path plus one unindexed path), and
**an escaped `\|` in both a `keywords` value and a `hook` value** — the escape rule applies to both
fields and neither is otherwise exercised.

What this tier can assert, precisely:

- **Parsing** — every field, every fallback, every malformed-row recovery. Including the
  `## Declined` parse boundary: **a well-formed declined row must not be reported as a malformed
  index line** — the fixture asserts zero warnings over a file whose declined block is populated.
- **Importance ordering** — decision bucket, `observed`, age, and the `PB-NNNN` / path tiebreak.
  These are total and deterministic, so the exact sequence can be asserted.
- **The reconcile diff** — unindexed, missing, dangling `superseded-by`, the rename pairing, and
  the declined-path suppression, all set operations over paths and fingerprints.
- **Inbound counting** — distinct source files, self-reference excluded, excluded-from-index files
  still counted as sources, and **`doc-index.md` excluded as a source** (without which every
  indexed document scores ≥ 1 and the orphan block is always empty).
- **Collapse arithmetic** — the count lines assert *arithmetic over the fixture*, never a literal
  total: rows printed plus rows collapsed equals rows in scope, for both the checked-orphan and
  referenced-document collapses. A fixture that pinned a number would encode a figure that moves
  the moment a document is added or cited.

What it **cannot** assert: **ranking as a whole.** Relevance is the primary key, it is host
judgement, and § "Ranking" states outright that there is no score. A fixture can pin the ordering
*within* a band; it cannot decide which band a row belongs to, and therefore cannot assert a query
result's overall sort order. Claiming otherwise would produce a test that either encodes one
session's judgement as ground truth or quietly tests nothing.

**2. Live-session tests — real money per run.** Everything involving host judgement or actual
skill firing. This includes what was previously scoped as a separate cheaper "skill-triggering"
tier: `tests/skill-triggering/` is **itself a live-Claude harness** (`claude -p …
--output-format stream-json`), so it is not free, and it checks *whether a skill fired*, not *what
it printed* — it cannot assert a "stays silent" claim as it stands. Asserting silence needs the
harness extended to capture and assert on the assistant's **output content**, not just the tool-use
stream. That extension is a prerequisite of the negative tests below, and is the one piece of test
infrastructure this design actually adds.

The claims that need this tier:

- `/backlog` reaches the skill.
- `register` fires when `brainstorming` writes a spec and when `writing-plans` writes a plan.
- Relevance banding: a `direct` row outranks a `related` one, and a below-floor row is absent.
- Run-start surfacing fires on a topic match and stays silent without one.

**The negative assertions matter most.** The failure mode that kills this feature is noise — a
supersession prompt on every plan, or three documents surfaced for every topic. The tests worth
writing are the silences:

- **No supersession prompt on the spec → plan chain** (`writing-plans` passes the spec as
  predecessor).
- **No supersession prompt on the idea-doc → spec chain** (`brainstorming` passes the originating
  idea doc as predecessor) — the case this very design cycle would have tripped.
- **At most one supersession prompt per `register` call**, even with several strong `live` matches.
- No output below the relevance floor.
- No document section when every document is referenced.
- Nothing printed on a zero-match surface.
- No re-offer of a declined path whose content has not changed.

**Pre-existing baseline caveat.** This repo has no `scripts` in `package.json`, and its suite is
largely live headless Claude sessions that spend real money per run. No clean baseline was
captured for this design cycle. One should be captured before implementation, so a new failure
can be distinguished from a pre-existing one.

## Out of scope

- Cross-repo aggregation (D6) — explicitly no accommodation.
- Any storage abstraction, Linear adapter, or sync layer.
- A separate `/docs` command.
- Indexing documents outside `docs/`.
- Any subagent dispatch, in any mode.
- `--status` / `--decision` filter flags.
- Backfilling `observed:` onto existing entries.

## Constraints carried

- **Never Fable.** Opus or Sonnet only; a PreToolUse hook enforces it.
- Config resolves user > project > shipped.
  **Stated deviation:** the transfer prompt's constraint reads "any new pass needs a `*.stages`
  row and must honour the literal `none` to disable". This feature deliberately uses enumerated
  rows — `backlog_surfacing` and `backlog_registration` — instead, because neither is a pass: they
  dispatch nothing and each runs at a fixed set of points, so a stage list would have a single
  legal non-empty value. The constraint's actual purpose — that every addition be disableable from
  config — is met by those two rows; § "Configuration" specifies what each covers, why two are
  needed rather than one, and what is deliberately left ungated. The empty-cell hazard the literal
  `none` exists to avoid does not arise: an empty value for an enumerated row is unparseable and
  falls back with a warning, exactly as `workflow_escalation` already behaves.
- `git push` requires explicit say-so.
- New skill follows `skills/writing-skills`; the command stays thin and delegates, per
  `commands/product-advisor.md`.

## Work branch

`feat/backlog-browsing-and-doc-index`, claimed off `idea/backlog-browsing-and-doc-tracking`, with
its worktree at `.worktrees/feat/backlog-browsing-and-doc-index`.
