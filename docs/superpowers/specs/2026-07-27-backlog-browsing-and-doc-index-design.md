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
resurfaces them, nothing records when one supersedes another. Measured 2026-07-27 across four
repos: 54, 32, 19 and 9 markdown files under `docs/`. In `listentothese2`, 16 documents have zero
inbound references from any other doc, including `ROADMAP.md` and 12 plans.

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
| D9 | Ranking is **relevance-primary with importance as tiebreak**; the bare view is the same function with relevance held constant. |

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
| `commands/backlog.md` | new, thin | Invokes the skill in `browse` mode with the typed argument. |
| `docs/superpowers/doc-index.md` | new | One line per document. |
| `skills/brainstorming/SKILL.md` | touched | Run-start precondition gains `surface`. Step 6 gains `register`. |
| `skills/writing-plans/SKILL.md` | touched | `register` at its plan-save step. |
| `skills/product-advisor/SKILL.md` | touched | De-dup step increments `observed:` instead of discarding the re-observation. |

### Mode boundaries

Each mode has one purpose, a defined input, and a defined output. They share the parse and the
ranking function and nothing else.

| Mode | Input | Output | Writes? |
|---|---|---|---|
| `browse` | optional query string | printed listing, then open conversation | only via an explicit accepted action |
| `surface` | topic string | ≤3 docs + ≤3 items, or nothing | only the `Promoted-from:` line, on yes |
| `register` | path, keywords, hook, predecessor path | one appended index line | yes, ridden on the caller's commit |
| `reconcile` | none | diff report plus offers | only on acceptance |

## Data

### `docs/superpowers/doc-index.md`

```markdown
# Document Index

One line per document under `docs/`. Never content — the document is the content.
Status: `live` | `done` | `superseded-by <path>`

| path | status | keywords | hook | checked |
|---|---|---|---|---|
| docs/superpowers/specs/2026-07-24-self-actuating-backlog-design.md | live | backlog, decisions, promotion, triage | Decision lifecycle for PB items | |
| docs/plans/2025-11-22-opencode-support-design.md | superseded-by docs/superpowers/specs/2026-03-23-codex-app-compatibility-design.md | opencode, harness | Original OpenCode integration | 2026-07-27 |
```

Rendered as a markdown table with unaligned pipes: it renders correctly, and each document is
exactly one line so it diffs cleanly. A pipe inside a hook is escaped as `\|`.

**Field semantics**

- `path` — repo-relative. The unique key.
- `status` — `live`, `done`, or `superseded-by <path>`. A `superseded-by` target that is itself
  superseded is followed one hop only when reporting; chains are not resolved transitively.
- `keywords` — comma-separated, written by whoever registered the doc.
- `hook` — one line, ≤80 characters. Never content.
- `checked` — a date, or empty. Set when a zero-inbound document is confirmed still live. The
  date is obtained deterministically by running `date +%Y-%m-%d`, never recalled — the same
  discipline `product-advisor` applies to `current_date`. This applies to every date this
  feature writes.

`superseded-by` targets a document path, never a directory. Superseding a whole directory is
recorded one line per document.

**Inbound reference count is computed at read time, never stored.** One `grep -roh` over `docs/`
counted per path. A stored count would go stale on every edit of any document; a computed one
cannot. This is why there is no `inbound` column.

**Indexable set:** every `.md` under `docs/`, minus exactly three exclusions —

1. `*.context.md` — derived by the burndown pass (9 of this repo's 42 files);
2. `docs/superpowers/product-backlog.md` — the other noun, not a document;
3. `docs/superpowers/doc-index.md` — itself.

The exclusion list lives in the skill and is **not configurable**. Documents outside `docs/`
(root `README.md`, `CLAUDE.md`) are out of scope.

### `docs/superpowers/product-backlog.md`

One added line per entry:

```markdown
- observed: 3 · last 2026-07-27
```

A **missing `observed:` reads as `1 · last <the entry's origin date>`** — the same
backward-compatibility discipline the missing `decision:` line already has. All 16 existing
entries stay valid; **no backfill is performed and none is needed**.

Count and last-date only, not the full date list: fixed width, and `origin:` already records the
first observation.

`product-advisor`'s de-dup step (SKILL.md step 4) currently detects a re-observation, surfaces
the stored prose, and discards the observation — its own text says "an observation date may
optionally be appended". This design makes that mandatory and counted. **That is the entire cost
of the new signal**; no new pass, no new dispatch.

## Ranking

One function, two modes. Relevance is primary; importance is the tiebreak. The bare view is the
same function with relevance held constant, so importance alone orders it.

### Importance

**Items** — decision bucket, then `observed` descending, then age descending.

| Rank | Bucket | Rationale |
|---|---|---|
| 1 | `promoted-now` | "Do this next" — the user said so. |
| 2 | `promoted` | Committed, not yet scheduled. |
| 3 | `undecided` | Never ruled on. |
| 4 | `kept-open` | Explicitly muted; collapses to a count. |

`done` and `wontfix` are hidden unless `--all`.

**Documents** — inbound reference count ascending (zero first), then `checked` empty before
`checked` set, then age descending. Non-`live` documents are excluded from the bare view.

### Query mode — `/backlog clustering`

Both nouns in one interleaved list ranked by relevance, each row carrying the fragment that
matched so the ordering is legible:

```
PB-0023  Cluster similar tracks before ranking     open · undecided · obs 2 · 14d
         ↳ summary: "cluster similar tracks before ranking"
docs/ideas/listener-audio-grounding.md             live · 0 inbound · 41d
         ↳ hook: "Research is already done — do not redo it"
PB-0009  Named spend profiles                      open · kept-open · obs 1 · 62d
         ↳ value: "...profiles group related settings..."

3 matches · 13 open items and 33 docs searched
```

**Relevance floor.** Weak matches are not shown ranked-last; they are not shown. Zero matches
prints one honest line — `nothing in the backlog or index touches "clustering"` — never a padded
list. The floor is the host's judgment of whether a row genuinely bears on the query; it is
deliberately not a numeric threshold, because there is no score to threshold.

**The trailing count line is required.** Without it, an empty or short result is
indistinguishable from a broken read.

After printing, the chat stays open. Discussion is the point of the command.

**On document records being thinner than item records:** the index line is not thin, it is
*distilled* — keywords and hook written at registration by whoever knew the document's topic.
That is frequently a better match target than an item's 300-word `value` paragraph, so no
per-type correction is applied. If practice shows one noun systematically drowning the other,
the fix is better hooks, not a quota.

### Bare mode — `/backlog`

```
promoted-now
  PB-0011  Named spend profiles              obs 3 · 62d
promoted
  PB-0002  Resume interrupted SDD run        obs 2 ·  3d
undecided
  PB-0013  Money in the spend report         obs 1 ·  3d
  PB-0007  Capture own idea mid-run          obs 1 ·  3d
kept-open  (2, muted — /backlog --all)

unreferenced — still live?
  docs/plans/2025-11-22-opencode-support-design.md              243d
  docs/superpowers/plans/2026-01-22-document-review-system.md   186d
  28 more indexed, all referenced
```

The document section **cuts where inbound > 0** — a real cutoff, not an arbitrary cap: at one or
more inbound references there is nothing to act on, so the remainder becomes a single count line.

**`checked` is what keeps the bare view from becoming noise.** Without it the same zero-inbound
documents float to the top of every invocation until deleted, and a habit that nags is a habit
that dies. A checked document sorts below unchecked ones and its `checked` date is shown.

### Arguments

| Argument | Effect |
|---|---|
| *(none)* | Bare view above. |
| free text | Query mode. |
| `PB-0027` | That one item in full — stored `value` and `suggestion` prose. |
| `--all` | Expand the collapsed `kept-open` bucket, and include `done` / `wontfix` items and `done` / superseded documents. |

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

> This looks like PB-0023 — link this brainstorm to it so the entry closes when the spec
> converges?

On yes, write the `Promoted-from: PB-0023` line into the run's context file — the exact line the
promotion path already uses. The close-out flip at spec convergence and the `resolution:` line
are already specified in `docs/superpowers/specs/2026-07-24-self-actuating-backlog-design.md`.
**No new machinery.** This design implements PB-0004 rather than deferring it.

Suppression follows the existing rule: surfacing is skipped whenever the `promoted-now` launch
check is skipped — a downstream pipeline transition, a `Promoted-from:` recursion carve-out, or a
one-shot `resume-skip` marker. It is additionally skipped when `backlog_surfacing = disabled`.

## Write paths

**Browsing never mutates.** Every write is an explicit action taken or accepted. There are four.

### 1. `register` — at document write time

Callers: `brainstorming` step 6 (writing the spec) and `writing-plans` at its save step. Both
already hold the path, the topic, and a one-line hook, so the append costs nothing extra. Status
is `live`.

**Supersession prompt.** Compare the new document against `live` index entries; on a strong topic
match ask once, **default No**:

```
? Does this supersede docs/.../2026-07-27-backlog-browsing-design.md
    [No, both live (default)]  [Yes]  [It extends it]
```

`It extends it` records nothing — both stay `live`. It exists so the honest answer to a related
but non-replacing document is not forced into `Yes` or a bare `No`.

**It must not misfire on the spec → plan chain**, which is a chain and not a replacement. The
exclusion is concrete rather than heuristic: **skip the prompt when the match is the run's own
predecessor artifact**, which `writing-plans` knows by path because it is writing *from* that
spec. Any other strong match still prompts.

**No new commit.** The index line rides the commit the caller already makes for the spec or plan.

### 2. `reconcile` — at `/backlog`, both modes

An `ls` of indexable paths diffed against index paths. No file reads, so it runs on every
invocation. It reports both directions:

```
3 docs are not indexed — index them now?
1 index line points at a path that no longer exists — remove it?
```

Neither is auto-applied. On acceptance the host reads **only the head of each file** — title,
frontmatter, opening paragraph — never the whole document. A one-line hook cannot need more than
that, and it keeps the one genuinely expensive path from being expensive.

**First-run backfill.** In this repo the first invocation offers to index 33 documents at once —
the largest single cost in the design. It is opt-in, one-time, head-reads only, and may be
declined or taken in batches.

### 3. `checked` — marking an orphan reviewed

Stamps the current date on a document confirmed still live. Sorts it below unchecked orphans.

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

One new row in the `limits` section of `config/spandapowers.md`:

| key | value |
|---|---|
| `backlog_surfacing` | `enabled` |

Recognized values: exactly `enabled` or `disabled`. Shaped like `workflow_escalation` rather than
a `*.stages` row, because surfacing happens only at brainstorm run-start — there are no stages to
list.

It gates **only run-start surfacing**. `/backlog` itself is always available: invoking it is the
explicit request, the same carve-out `stage=standalone` receives in `product-advisor`.

`/spandapowers:config` picks the row up automatically, since it prints the merged `limits` table
with provenance. **Its dispatch-count arithmetic is unchanged** — this feature adds zero
dispatches, so the "up to 72 config-governed subagent dispatches" figure does not move.

## Error handling

Governing rule, inherited from `product-advisor`: **this can never block or break a run.** Every
failure degrades to a note and continues.

| Failure | Behavior |
|---|---|
| `doc-index.md` missing | Treated as empty; reconciliation offers to create it. Never scaffolded empty. |
| `product-backlog.md` missing | Treated as empty (already-defined behavior). |
| Malformed index line | Skip that line, warn naming it, keep the rest — per-row fallback, matching config resolution. |
| Index path points at a deleted file | Reported by reconciliation with a remove offer. Never auto-removed. |
| Missing `observed:` / `decision:` | Read as `1 · <origin date>` / `undecided`. No warning — absence is normal. |
| Duplicate index lines for one path | First wins; warn naming the path. |
| Self-commit fails | Non-fatal. Report; files are written and can be committed by hand. |
| Surfacing fails at brainstorm run-start | One-line note, brainstorm continues. Surfacing is never load-bearing. |
| `register` fails mid-run | One-line note; the spec or plan commit proceeds without the index line. Reconciliation catches it later. |

The last row is the safety net that makes self-registration acceptable: a missed registration is
always recoverable, because reconciliation independently rediscovers it from the filesystem.

## Testing

Three tiers, cheapest first.

**1. Fixture tests, no Claude session.** Parsing and ranking are pure functions of file content.
`tests/backlog/fixtures/` holds an index and a backlog covering the awkward cases: missing
`observed:`, missing `decision:`, a malformed row, a duplicate path, a dangling path, a
`superseded-by` chain, zero-inbound documents, and a document with `checked` set. Assert the
resulting sort order and the reconciliation diff. This covers most of the design at no cost.

**2. Skill-triggering tests.** Extend `tests/skill-triggering/` to assert `/backlog` reaches the
skill, and that run-start surfacing fires on a topic match and stays silent without one.

**3. Live-session tests.** One behavioral claim needs `tests/claude-code/` machinery: that
`register` actually fires when `brainstorming` writes a spec and `writing-plans` writes a plan,
and that the supersession prompt does **not** fire on the spec → plan chain.

**The negative assertions matter most.** The failure mode that kills this feature is noise — a
supersession prompt on every plan, or three documents surfaced for every topic. The tests worth
writing are the silences: no prompt on a chain, no output below the relevance floor, no document
section when every document is referenced, nothing printed on a zero-match surface.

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
  row and must honour the literal `none` to disable". This feature deliberately uses a boolean
  `backlog_surfacing` instead, because it is not a pass — it dispatches nothing and runs at
  exactly one point, so a stage list would have a single legal non-empty value. The constraint's
  actual purpose, that every addition be disableable from config, is met by `disabled`. The
  empty-cell hazard `none` exists to avoid does not arise: an empty value for a boolean row is
  unparseable and falls back with a warning, exactly as `workflow_escalation` already behaves.
- `git push` requires explicit say-so.
- New skill follows `skills/writing-skills`; the command stays thin and delegates, per
  `commands/product-advisor.md`.

## Work branch

`feat/backlog-browsing-and-doc-index`, claimed off `idea/backlog-browsing-and-doc-tracking`, with
its worktree at `.worktrees/feat/backlog-browsing-and-doc-index`.
