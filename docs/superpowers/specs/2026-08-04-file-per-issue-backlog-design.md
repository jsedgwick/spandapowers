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
   onto entries (PB-0023 and PB-0025 in this repo are ~1,000 words each), so the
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

1. **Migration is offer-once.** Detect an old-format monolith, ask before
   splitting, migrate in a single commit on yes, record the decline and keep a
   dual-format read shim on no. Auto-migration without asking and
   new-repos-only were both considered and rejected.
2. **No index file.** Frontmatter + grep replaces any `doc-index.md`-style
   companion file. The directory is the index. A thin index was rejected because
   it reintroduces the single contended file and can drift.
3. **Filenames carry a slug.** `PB-NNNN-<slug>.md`, slug minted from the summary
   at creation and frozen thereafter.

## Entry format

Each entry is one file: `docs/superpowers/backlog/PB-NNNN-<slug>.md`.

**Slug rules:** kebab-case, 3–6 words distilled from the summary (e.g.
`PB-0023-delivery-recording.md`). Minted once at creation and **frozen** — a
later summary edit never renames the file, so `Promoted-from:` lines, spec
references, and `git log --follow` stay stable.

**Frontmatter** (YAML) carries exactly the machine-read fields the monolith's
field lines carry today:

```yaml
---
id: PB-0023
status: open          # open | done | wontfix
decision: promoted · 2026-08-03   # undecided | kept-open · <date> | promoted · <date> | promoted-now · <date>
origin: standalone · 2026-08-03 · manual
summary: Nothing in the repo records what actually shipped
resolution: ...       # present only when set
---
```

**Body** holds the prose under three headings:

- `## Value` — the entry's value prose, verbatim semantics as today.
- `## Suggestion` — the suggestion prose.
- `## Notes` — where gate and sweep annotations accrete. Growth lands in the one
  file it concerns and is invisible to every reader that does not open it.

**Lifecycle rules carry over unchanged:** entries are never deleted; closed
(`done` / `wontfix`) entries stay in place as files with their `resolution:` set.
`resolution:` values append rather than overwrite where the existing transition
table says so.

## Reads

There is no index file. Readers use the directory:

- **Launch check** (`promoted-now`, every top-level run start):
  `grep -l 'decision: promoted-now' docs/superpowers/backlog/*.md`. Only matched
  files are opened.
- **Open listings** (sweep, `/backlog` bare view): `grep -l 'status: open'` plus
  the filename scan for IDs and slugs; frontmatter head-reads for summaries.
- **Advisor de-dup / resurfacing:** reads all open entries' bodies, as today —
  same content volume, N files instead of one.
- **Single-entry lookup** (`/backlog PB-0023`): glob `PB-0023-*.md`, read it.
- **Empty or absent directory** = empty backlog. Nothing scaffolds the
  directory; the first `capture`/append creates it.

## Writes

- **Minting:** next ID = max `PB-NNNN` across all filenames in the directory
  (all statuses counted) + 1, zero-padded to four digits. Under the declined-
  monolith shim, minting parses the monolith for the max ID as today.
- **Transitions:** every status flip, decision stamp, or resolution line edits
  exactly one file. The shared decision-outcome table in
  `2026-07-24-self-actuating-backlog-design.md` § "The decision question sets"
  is unchanged in semantics; only the write target changes.
- **Concurrent minting** in two worktrees can still produce the same next ID.
  That resolves at merge as a visible filename collision (one file renames, one
  frontmatter `id:` edit) rather than a monolith text conflict. Rare enough not
  to design around; the merge conflict is the detection mechanism.

## Migration

**Trigger:** any backlog-touching read that finds `docs/superpowers/product-backlog.md`
present in the old monolith format and `docs/superpowers/backlog/` absent.

**Offer, once:** "This repo's product backlog is a single file; split it into one
file per entry?" Then:

- **Yes:** split mechanically. Prose is preserved verbatim; frontmatter is
  derived from the existing field lines; slugs are minted from summaries; the
  monolith is deleted in the same single commit (git history retains it). The
  run then proceeds against the new layout.
- **No:** stamp `migration-declined: <date>` in the monolith's header block and
  never re-offer (a later explicit user request can still trigger the split).
  The run proceeds against the old format.

**Dual-format shim:** every reader carries one line of detection — "if the
monolith exists and `backlog/` does not, read the monolith" — which is the whole
ongoing tax of a declined migration. Writers under the shim write the monolith
format.

**Conflicted state:** if both the monolith and a non-empty `backlog/` directory
exist (e.g. a merge artifact), the directory wins, and the run emits a one-line
warning naming the leftover monolith so the user can delete or re-merge it.

## Doc-index interaction

`docs/superpowers/backlog/` joins `product-backlog.md` in the doc-index
exclusion list. Entry files must not appear in reconcile's walk or the orphan
block.

## Touched surfaces

- `skills/product-advisor/SKILL.md`, `agents/product-advisor.md`,
  `commands/product-advisor.md` — minting, append, de-dup, sweep, capture.
- `skills/backlog/SKILL.md` — listings, lookup, transitions, reconcile
  exclusion.
- `skills/brainstorming/SKILL.md`, `skills/writing-plans/SKILL.md`,
  `skills/subagent-driven-development/SKILL.md` — launch-check and gate wording
  (the grep-based read replaces "read `product-backlog.md`").
- `tests/backlog/` — fixtures move to the new layout; add one fixture for the
  migration offer and one for the declined-monolith shim.

Historical specs and plans that mention the old path are records, not code, and
are not edited. This repo's own 27-entry backlog migrates through the same offer
path once the skills land — the first live test of the migration.

## Testing

- Fixture tests: new-layout listing, lookup, transition, and minting cases;
  migration-offer fixture (monolith present, directory absent); declined-shim
  fixture (stamped monolith read correctly, minting still works).
- Live check: this repo's own migration, verified by diffing the split files'
  concatenated prose against the pre-split monolith.

## Non-goals

- No index file of any kind.
- No change to entry lifecycle, the decision-outcome table, advisor eligibility,
  or sweep semantics — this is a storage-layout change only.
- No renaming of entries after mint, even when summaries change.
- No auto-migration without the one-time offer.
