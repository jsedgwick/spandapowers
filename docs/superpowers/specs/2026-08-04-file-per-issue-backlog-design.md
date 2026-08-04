# File-per-issue product backlog — design

Date: 2026-08-04
Status: spec

## Problem

The product backlog is a single monolithic `docs/superpowers/product-backlog.md`,
append-only by rule ("Do not delete entries"). Two failures are now observed, not
prospective:

1. **Unbounded growth at hot paths.** In a real deployment the file has grown
   enormous. Every top-level `brainstorming` / `writing-plans` / SDD run reads it
   at run start for the `promoted-now` launch check — a check that needs three
   fields per entry but pays for every word ever filed. Decision notes accrete
   onto entries (PB-0025 in this repo is ~1,000 words; PB-0023 ~700), so the
   cost only rises.
2. **No discoverability outside the file.** An entry's title exists only inside
   the monolith. Filename search, editor fuzzy-open, directory listings, and the
   doc index can none of them find "delivery recording" without opening and
   scanning the whole backlog.

Secondary costs of the shared file: agent `Edit` calls into one large file put
every entry in the failure domain of a bad edit (a whole-section clobber from
concurrent edits has already happened once on this branch, to a skill file of the
same shape), and two runs or worktrees writing the backlog conflict on one file.

## Decisions fixed during the brainstorm — do not relitigate

1. **No migration machinery — the format is greenfield.** (Supersedes the
   offer-once decision made earlier in the brainstorm: at the spec gate James
   declared the backlog format greenfield and had every known monolith
   hand-migrated the same day — all five repos, 2026-08-04.) There is no
   in-product migration path, no offer, no decline stamp, and no dual-format
   shim: readers read the directory and nothing else. An old-format
   `product-backlog.md` no longer exists anywhere and is never looked for.
2. **No index file.** Frontmatter + grep replaces any `doc-index.md`-style
   companion file. The directory is the index. A thin index was rejected because
   it reintroduces the single contended file and can drift.
3. **Filenames carry a slug.** `PB-NNNN-<slug>.md`, slug minted from the summary
   at creation and frozen thereafter.

## Entry format

Each entry is one file: `docs/superpowers/backlog/PB-NNNN-<slug>.md`.

**Slug rules:** kebab-case, 2–6 words distilled from the summary (e.g.
`PB-0023-delivery-recording.md`) — a band deliberately widened from the
brainstorm's 3–6 during review, so that a naturally two-word distillation like
`delivery-recording` is conforming rather than padded to reach a floor. Minting
is two halves, and only the second is mechanical. **Distilling** 2–6 words from the summary is a one-time judgment
call — two implementers can reasonably pick different words, and that is fine,
because the slug is a judgment *captured once and frozen* regardless of who
picked it. Nothing downstream resolves an entry by slug: reads glob
`PB-NNNN-*.md`, and **test fixtures assert filenames by that glob, never by an
exact slug string**. **Normalizing** the distilled words is deterministic, and
is pinned as this ordered pipeline:

1. lowercase;
2. drop non-ASCII characters;
3. replace every run of whitespace, `_` and `-` with a single `-`;
4. drop every remaining character not in `[a-z0-9-]`;
5. collapse repeated `-`;
6. trim leading and trailing `-`;
7. truncate to 60 characters, then re-trim any trailing `-`.

The slug is minted once at creation and **frozen** — so a bookmarked or cited
path stays valid, git history stays contiguous without needing `--follow`, and a
summary edit never produces a rename commit. The freeze covers the *slug*. The
`PB-NNNN` prefix can still change in the single case below where a duplicate-ID
collision from concurrent minting is renumbered.

**Frontmatter** (YAML) carries exactly the machine-read fields the monolith's
field lines carry today:

```yaml
---
id: PB-0023
status: open
decision: promoted · 2026-08-03
origin: standalone · 2026-08-03 · manual
summary: "Nothing in the repo records what actually shipped, so a designed idea and a delivered one are indistinguishable"
---
```

That is this repo's live PB-0023 as it derived at migration time: the monolith
entry carried no `- observed:` and no `- resolution:` field line, and
absent-stays-absent (§ "Migration, already performed") meant neither key was
materialized. Where an `observed:` line was present it migrated verbatim as an
unquoted scalar of the monolith's shape — `observed: 3 · last 2026-08-01`.
Where a `resolution:` line was present it migrated as a double-quoted scalar —
`resolution: "promoted → spec at
docs/superpowers/specs/2026-08-04-delivery-recording-design.md (2026-08-04)"`.

**Required keys:** `id`, `status`, `origin`, `summary`. An entry missing any of
these is malformed and takes the ## Error handling path. **Optional keys:**
`decision`, `observed`, `resolution` — absence is normal and is never warned
about, matching `skills/backlog/SKILL.md`'s "No warning — absence is normal".

The **never-defaulted** rule bound the 2026-08-04 migration and binds
**readers**: the migration never materialized an absent field line
(§ "Migration, already performed"), and no reader ever writes a default back
into the file it read. It does **not** bind entry
creation — `skills/product-advisor/SKILL.md` step 5 writes both
`observed: 1 · last {current_date}` and `decision: undecided` into every
**new** entry, and that create-time write carries over to this layout
unchanged. Absent optional keys are therefore only ever seen on entries that
predate their fields or that migrated without them. `origin` is required
precisely because the `observed:` default derives its date from `origin:`; an
entry with neither has nothing to read the default from.

The enums are the monolith's, unchanged: `status:` is one of `open`, `done`,
`wontfix`; `decision:` is one of `undecided`, `kept-open · <date>`,
`promoted · <date>`, `promoted-now · <date>`. `resolution:` is present only once
a transition sets it.

A missing `observed:` reads as `1 · last <origin date>`, exactly as
`skills/backlog/SKILL.md` already specifies; creation writes the field and the
advisor's re-observation increment updates it; the migration carried existing
`observed:` lines across verbatim.

**Quoting:** free-text values (`summary`, `resolution`) are double-quoted
single-line YAML scalars with any internal `\` and `"` escaped — `\` first,
then `"`, since backslash introduces escape sequences inside YAML double
quotes and an unescaped one yields an unparseable block. (No live entry
contains a backslash today; the exposure is create-time, where the summary is
agent-authored free text.) `origin:` is **not**
quoted — it migrates verbatim as an unquoted plain scalar, including the
majority pattern that embeds double quotes mid-value (19 of this repo's 27
entries have the shape `spec · 2026-07-24 · spec "self-actuating-backlog"`),
which is legal YAML because a `"` after the first character of a plain scalar
is an ordinary character and needs no escaping or requoting. `resolution:` is a
single scalar — one value, overwritten on a later transition, exactly as the
monolith's single `- resolution:` field line behaves today.

**Body** opens with `# PB-NNNN — <title>`, preserved verbatim from the
monolith's `## PB-NNNN — <title>` heading. The backlog skill's matched-fields
rule ("the entry title") continues to work, now against this H1. The prose then
follows under three headings:

- `## Value` — the entry's value prose, verbatim semantics as today.
- `## Suggestion` — the suggestion prose.
- `## Notes` — where gate and sweep annotations accrete. Growth lands in the one
  file it concerns and is invisible to every reader that does not open it. An
  existing `- note:` field line (PB-0010, PB-0023, PB-0024, PB-0025 carry one)
  migrates verbatim into this section.

`## Value` and `## Suggestion` are **always emitted**, even when the prose is
empty. `## Notes` is emitted **only when there is note content** — 23 of this
repo's 27 pre-split entries had none, and an empty heading on every one of
them is noise.

**Lifecycle rules carry over unchanged:** entries are never deleted; closed
(`done` / `wontfix`) entries stay in place as files with their `resolution:` set.

## Reads

There is no index file. Readers use the directory:

- **Launch check** (`promoted-now`, every top-level run start):
  `grep -l '^decision: promoted-now' docs/superpowers/backlog/PB-*.md` — the
  same `PB-*.md` glob the emptiness detection uses, not a bare `*.md`. Only
  matched files are opened. The glob is unmatched when the directory is absent
  **and equally when it exists but holds no entry files**, so the read is
  guarded by the same predicate every other section uses — the directory exists
  **and** contains at least one `PB-*.md` — not by a bare directory-existence
  check, which a present-but-empty directory passes. A `grep` exit status of 1
  (matched nothing) is the empty-backlog result, not an error; and if an
  unmatched glob reaches `grep` anyway, its exit status 2 with "No such file or
  directory" is treated as the same empty-backlog result, not an error. The
  grep filters on `decision:` alone, but a closed entry keeps its decision line
  (live example: PB-0025 is `status: wontfix` with `decision: promoted`), so a
  matched file qualifies for the launch check only if its parsed frontmatter
  carries **both** `decision: promoted-now` **and** `status: open`.
- **Open listings** (sweep, `/backlog` bare view): `grep -l '^status: open'`
  plus the filename scan for IDs and slugs; head-reads for summaries. The
  entry's **title is not a frontmatter field** — it lives in the body
  `# PB-NNNN — <title>` H1 — so the head-read runs past the closing `---`
  through that H1 line. That H1 is the title input for listings and for the
  matched-fields rule.
- In both cases the grep is a **candidate filter only** — the leading
  `---`-delimited frontmatter block of each matched file is parsed before the
  value is trusted, so `## Notes` prose is never parsed as fields. On **every**
  read path the filename-conformance filter from ## Error handling (the
  `PB-NNNN-<slug>.md` rule) runs **before** that frontmatter parse: a stray
  `notes.md` carrying conforming frontmatter is dropped as a non-entry rather
  than surfacing in the launch offer, a listing, or de-dup.
- **Advisor de-dup:** frontmatter head-reads of **every** entry file, all
  statuses (open/done/wontfix) — `id`, `status`, `summary` only, per
  `skills/product-advisor/SKILL.md` step 2. **Resurfacing:** the bodies of the
  matched entries only. Strictly less content than today, where de-dup parses
  the whole monolith.
- **Query / surface matching:** `/backlog` query mode and the brainstorm
  run-start `surface` mode read every open entry's title, frontmatter summary,
  and Value/Suggestion body prose — the matched-fields rule from the
  backlog-browsing spec — with `--all` widening the same read to closed entries.
  Under the monolith this was one `Read` call; it is now N per-file reads. That
  is **accepted**: the *content* volume is unchanged — matching needs the bodies
  either way — and only the call count changes, bounded by the open-entry count.
  A frontmatter-only pre-filter to cut the fan-out is explicitly left to the
  plan stage, to be added only if measurement warrants it.
- **Single-entry lookup** (`/backlog PB-0023`): glob `PB-0023-*.md`, read it.
- **Absent or empty directory** (no `backlog/`, or one holding no `PB-*.md`
  files) = empty backlog. Nothing scaffolds the directory; the first append
  (advisor persist step, or a `/backlog`-applied write) creates it. No reader
  looks for a monolith — the old format is extinct (§ "Migration, already
  performed").

## Writes

- **Minting:** next ID = max `PB-NNNN` across all filenames in the directory
  (all statuses counted) + 1, zero-padded to four digits.
- **Transitions:** every status flip, decision stamp, or resolution line edits
  exactly one file. The shared decision-outcome table in
  `2026-07-24-self-actuating-backlog-design.md` § "The decision question sets"
  is unchanged in semantics; only the write target changes.
- **Concurrent minting** in two worktrees can still produce the same next ID.
  Merge usually gives **no signal at all**: the two mints have different
  summaries, so they have different slugs, so they are different filenames and
  git merges both silently. Detection is therefore deferred to the **next
  backlog read**, where the duplicate-`PB-NNNN` case from ## Error handling
  fires its warning — the lexically-first file wins every read path, and the
  loser still counts toward the minting maximum, so no third entry can reuse the
  ID in the meantime. Rare enough not to design around. Renumbering the loser
  (one file rename, one frontmatter `id:` edit) and fixing up references to it
  is a **manual step, performed by whoever acts on that warning** — no tool owns
  it: grep the old ID across `docs/` and update any `Promoted-from:` or
  `resolution:` reference to it in the same commit.

## Migration, already performed

There is **no in-product migration path**. The format went greenfield by
decision at this spec's review gate: every known old-format monolith — five
repos: this one, SteadyShip2, listentothese2, spotify_history_tools,
albumbrainz — was hand-migrated on 2026-08-04, in one commit per repo
(`docs(backlog): split product backlog into one file per entry`), staged as
exactly the new `docs/superpowers/backlog/` directory plus the deleted
monolith. Prose was preserved verbatim; frontmatter was derived from the
monolith's field lines with **absent-stays-absent** (no field defaulted into a
file), `id` being the one exemption — the monolith carried the ID only in its
`## PB-NNNN — <title>` heading, from which both the `id:` key and the filename
prefix were derived. Every written file was verified per-entry and per-field
against the parsed monolith before the monolith was deleted.

Migration irregularities were preserved losslessly rather than normalized
away: nonstandard `status:`/`decision:` values kept verbatim; duplicate
`decision:` lines kept (first as current, prior ones as `## Notes` "Prior
decision" lines); unpadded IDs zero-padded; ID-less entries (albumbrainz's
pre-PB format) minted IDs in file order; extra fields some repos carry
(`scope-hint`, `confidence`, `scope`, `severity`) carried into frontmatter
as-is — readers ignore keys they do not know.

Consequences for the skills this spec touches: **no reader, writer, or skill
looks for `product-backlog.md`, ever.** No offer, no decline stamp, no
dual-format shim, no conflicted-state rule, no migration section in
`skills/backlog/SKILL.md`. Stale citations of the old path in historical specs
and plans are accepted (PB-0031, wontfix).

## Doc-index interaction

`docs/superpowers/backlog/` is added as a **fourth, path-prefix** exclusion
alongside `product-backlog.md` — it covers every file beneath the directory and
is not a filename filter. Entry files must not appear in reconcile's walk or the
orphan block. The exclusion list in `skills/backlog/SKILL.md` § "What is
indexable" and the find predicate in `tests/backlog/run-fixture-tests.sh` change
shape accordingly.

Entry files remain inbound-reference *sources* — a `resolution:` line citing a
spec is a real reference, exactly as the monolith's lines are today. To keep the
distinct-source count stable across the split, all files under
`docs/superpowers/backlog/` collapse to **one logical source** for reference
counting: a spec cited by three entry files gains one inbound reference, not
three, matching what the single monolith contributes today.

The collapse is a concrete step in the inbound-count pipeline pinned by
`skills/backlog/SKILL.md` § "Inbound reference count". After the `grep -rl`
match list is normalized and the self / doc-index exclusions have run, every
remaining path under `docs/superpowers/backlog/` is rewritten to the single
sentinel `docs/superpowers/backlog` — e.g.
`sed 's#^docs/superpowers/backlog/.*#docs/superpowers/backlog#'` — followed by a
`sort -u` before the final `wc -l`. The equivalent clause of the 2026-07-27
backlog-browsing spec is amended to describe the same step.

That pipeline is **mirrored** in `exclude_and_count()` in
`tests/backlog/run-fixture-tests.sh` (~lines 24–29, commented "The exclusion
chain from `skills/backlog/SKILL.md` § 'Inbound reference count'"), which today
runs only the self and doc-index `grep -vxF` filters before `wc -l`. It gains
the same sentinel `sed` + `sort -u` collapse, in the same position — after the
exclusions, before the count. If only the skill changes, the harness and the
shipped pipeline disagree and the fixture tests pass while the real count is
wrong.

## Touched surfaces

- `skills/product-advisor/SKILL.md`, `commands/product-advisor.md` — minting,
  append, de-dup and sweep, plus two more change kinds: the `backlog_path`
  input (now a directory), and the **self-commit staging paths** for the
  standalone mode: the skill carries literal
  `git add docs/superpowers/product-backlog.md` commands at two sites
  (~line 187, sweep decisions; ~line 217, the standalone append), and
  `commands/product-advisor.md` passes the monolith path.
- `agents/product-advisor.md` — **one change, prose only**: its § Depth line
  names `product-backlog` among the docs a `standalone` run reads broadly, and
  that name becomes the backlog directory. Nothing else in the file changes.
  The agent takes **no `backlog_path` input** — its inputs are `stage`,
  `artifact_path`, `diff_scope`, `open_backlog`, `depth` and `current_date`,
  and the backlog reaches it pre-digested as `open_backlog` — and it performs
  **no writes** ("Does not edit code, the artifact, or the backlog"), so
  neither the input change nor the staging-path change applies to it.
- `skills/backlog/SKILL.md` — listings, lookup, transitions, reconcile
  exclusion; and the collapse step in § "Inbound reference count".
- `commands/backlog.md` — **no change expected.** Verified storage-agnostic: 33
  lines carrying no backlog path and no entry-format reference, describing the
  `browse` argument forms only and stating outright that "the skill handles
  everything; this command just invokes it". The listing, lookup and query paths
  it names all change *inside* `skills/backlog/SKILL.md`. The plan stage should
  not invent an edit for this file.
- `skills/brainstorming/SKILL.md`, `skills/writing-plans/SKILL.md` — four change
  kinds each: the `backlog_path` input (now a directory); the `git add` staging
  paths; the launch-check / gate wording (the grep-based read replaces "read
  `product-backlog.md`"); and the **transition write target** — the
  status / decision / resolution write now edits the single entry file resolved
  by glob `PB-NNNN-*.md`, and the "backlog is dirty" commit condition is
  evaluated against entry files rather than the monolith.
- `skills/subagent-driven-development/SKILL.md` — three change kinds, **not**
  the transition write target: the self-actuating spec scopes SDD to the launch
  check only ("No decision-prompt flow"), and its sole backlog write is
  committing the advisor's append. So: the `backlog_path` input (now a
  directory); the `git add` staging path for that advisor append; and the
  launch-check wording.
- `tests/backlog/` — fixtures move to the new layout.
- `tests/product-advisor/` — fixtures plus `MANUAL-VERIFICATION.md`.
- `docs/superpowers/specs/2026-07-27-backlog-browsing-and-doc-index-design.md` —
  five amendments, not two. Its "exactly three exclusions" invariant becomes
  four, and its inbound-count clause gains the backlog-directory collapse. Three
  further normative clauses still pin the monolith and are amended with them:
  - the `### docs/superpowers/product-backlog.md` schema subsection
    (~L269–296), which defines the `observed:` field and its missing-reads-as
    default against a monolith entry body — retargeted to entry frontmatter, per
    this spec's ## Entry format;
  - the commit condition (~L802–803) — "any of the plan file, `doc-index.md`, or
    `product-backlog.md` is dirty" becomes the entry files rather than the
    monolith, mirrored at `skills/backlog/SKILL.md:632-633`;
  - the error row "`product-backlog.md` missing | Treated as empty" (~L969),
    mirrored at `skills/backlog/SKILL.md:753` — becomes the absent-or-empty-
    directory rule from this spec's ## Reads, which resolves three ways rather
    than one.

  That spec is still authoritative for the backlog skill, so it is amended
  rather than treated as a historical record.
- `docs/superpowers/specs/2026-07-24-product-advisor-design.md` — named by
  `skills/product-advisor/SKILL.md` as its authoritative spec, and it pins
  `Path: docs/superpowers/product-backlog.md` along with a monolith-shaped entry
  format. Still authoritative, so it is amended the same way rather than treated
  as a historical record.
- `docs/superpowers/specs/2026-07-24-self-actuating-backlog-design.md` — also
  still authoritative (`skills/product-advisor/SKILL.md` names it for the
  decision lifecycle, and `brainstorming` / `writing-plans` cite its decision
  table), and one clause pins the monolith shape: § "Decision state in the
  backlog" (~L63–108) renders a monolith entry verbatim and defines `decision:`
  and its missing-reads-as-`undecided` rule against field lines. That section is
  retargeted to entry frontmatter per this spec's ## Entry format. Its
  § "The decision question sets" is untouched — the transition semantics do not
  change.

Historical specs and plans that mention the old path are records, not code, and
are not edited. This repo's own backlog was hand-migrated on 2026-08-04 along
with the other four repos (§ "Migration, already performed").

## Error handling

A malformed directory never aborts a run. Each case skips and warns:

- **`id:` disagrees with the filename** — the filename is authoritative; warn.
- **Two files claiming the same `PB-NNNN`** — the lexically-first filename wins,
  meaning it is the one entry every read path sees: single-entry lookup, open
  listings, advisor de-dup, and query / surface matching. The losing file is
  excluded from all read paths but **still counts toward the minting maximum**,
  so a later mint can never reuse its ID. The warning names both paths.
- **A `.md` in the directory not matching `PB-NNNN-<slug>.md`** — ignored; warn
  once for the directory, not once per file.
- **Frontmatter block absent, unterminated, not parseable as YAML, or missing
  a required key** (`id`, `status`, `origin`, `summary`) — skip that entry,
  warn naming it, keep every other entry. A missing *optional* key
  (`decision`, `observed`, `resolution`) is not this case and is never warned
  about.
- **Unreadable directory** — treat as an empty backlog; warn.

## Testing

- Fixture tests: new-layout listing, lookup, transition, and minting cases.
- Inbound-count fixture for the backlog-directory collapse: N entry files under
  `docs/superpowers/backlog/` (N ≥ 2) each citing the same spec must yield an
  inbound reference count of **1**, not N — the assertion that
  `exclude_and_count()` grew the sentinel `sed` + `sort -u` step and not just
  the skill prose.
- Reconcile fixture for the doc-index exclusion: a fixture repo containing at
  least one `docs/superpowers/backlog/PB-NNNN-<slug>.md`, asserting that file
  appears in **neither** the indexable set **nor** the unindexed-offer count.
  This is the assertion that `indexable()` in
  `tests/backlog/run-fixture-tests.sh` gained a **path-prefix** predicate — its
  current `! -name '*.context.md' ! -name 'product-backlog.md' ! -name
  'doc-index.md'` filters match basenames and cannot express one — and not just
  that the skill's exclusion list gained a fourth line.
- Error-path fixtures for ## Error handling, at minimum the two cases with the
  most detailed behavioral contracts, both new failure modes the monolith could
  not exhibit:
  - **Duplicate `PB-NNNN` across two files** — assert the lexically-first file
    is the one every read path returns (single-entry lookup, open listings,
    de-dup), that the loser is absent from all of them, that the warning names
    both paths, and that the **next mint skips the duplicated ID** because the
    loser still counts toward the minting maximum.
  - **`id:` disagreeing with the filename** — assert the filename is
    authoritative for lookup and listings, that the entry is still read rather
    than skipped, and that a warning is emitted.
- The migration verification already ran: the 2026-08-04 hand-migration
  (§ "Migration, already performed") verified every written file per-entry and
  per-field against the parsed monolith — field values and body prose present
  and intact, absent fields staying absent — before any monolith was deleted.
  No migration test surface remains to build.

## Non-goals

- No index file of any kind.
- No change to entry lifecycle, the decision-outcome table, advisor eligibility,
  or sweep semantics — this is a storage-layout change only.
- No renaming of entries after mint, even when summaries change — except a
  duplicate-ID collision from concurrent minting, where the `PB-NNNN` prefix
  changes and the slug does not.
- No migration machinery of any kind — the old format is extinct
  (§ "Migration, already performed").
