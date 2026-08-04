# `/backlog` Browsing and Whole-Document Tracking — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use spandapowers:subagent-driven-development (recommended) or spandapowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship a zero-dispatch `/backlog` command that browses product-backlog items and whole documents together, plus a document index that self-registers and surfaces topic-matched prior art at brainstorm run-start.

**Architecture:** One new skill (`skills/backlog/SKILL.md`) owning four modes — `browse`, `surface`, `register`, `reconcile` — with a thin command delegating to it. A new `docs/superpowers/doc-index.md` holds one line per document plus a `## Declined` block. Three existing skills gain call sites; the config surface gains two enumerated rows. No subagent dispatch in any mode.

**Tech Stack:** Markdown skill and command files, `git` plumbing (`hash-object`, `log --diff-filter=A`), POSIX `grep`/`ls`, and the repo's existing `tests/skill-triggering/` headless-Claude harness (bash + `jq`).

**Spec:** `docs/superpowers/specs/2026-07-27-backlog-browsing-and-doc-index-design.md` — authoritative. This plan cites section numbers rather than duplicating expository prose; the spec is committed in-repo and every engineer has it. Where a rule is load-bearing and easy to get subtly wrong (exact commands, exact table rows, exact clause edits), the plan reproduces it in full.

---

## RESUME STATE — read this first

**ALL 14 TASKS ARE DONE, including the paid live sessions (run 2026-08-04). Final verification
passed.** Every step is ticked `- [x]` below. Do not re-run anything.

| Task | State | Commits |
|---|---|---|
| 1 — Config surface | done | `b6a6309`, `ed5cf5f`, `436a47c` |
| 2 — Skill data layer | done | `8158216`, `e4a1f92`, `7fd3c1a`, `f0fa568` |
| 3 — Ranking | done | `a813271`, `e90c1b9`, `518d2be`, `de419a7` |
| 13 — Mechanical fixtures | done, **out of order** | `627d912` |
| — `--all` amendment | done | `f1cf5d7` |
| 4 — Browse mode | done | `7471dba` |
| 5 — Reconcile | done | `c391df1` |
| 6 — Register | done | `bd724f5` |
| 7 — Surface | done | `3544a6c` |
| 8 — Write paths, errors | done | `9f51352` |
| 9 — `/backlog` command | done | `a072d9f` |
| 10 — `observed:` increment | done | `263a55c` |
| 11 — brainstorming | done, human-reviewed | `800d842` |
| 12 — writing-plans | done, human-reviewed | `fa692b8` |
| 14 — Harness + live tests | done | `a13753b`, `c756a89`, + live-run record |

**The paid sessions ran on 2026-08-04 and all three pass.** Running them surfaced two more
defects, both fixed:

- **Harness portability (`c756a89`):** GNU `timeout` does not exist on stock macOS, so
  `run-test.sh` died with `timeout: command not found` before `claude` ever launched — and the
  `|| true` swallowed it, misreporting the dead session as "skill NOT triggered". The fix adds a
  `timeout` → `gtimeout` → perl `alarm`+`exec` fallback, plus a loud exit-2 `HARNESS ERROR` when
  the log contains no stream-json at all, so an environment failure can never again read as a
  trigger verdict.
- **Turn budget:** the zero-match test's 3-turn cap died at `error_max_turns` — the Skill call
  plus locating and reading the backlog consumed all three turns before the session could answer.
  Raised to 6 in `tests/backlog/live/README.md` (the positive `query.txt` command has the same
  shape and was raised on the same evidence, but remains unexecuted).

Results: backward-compat run passed with no content-assertions block; zero-match printed the
honest one-liner and no PB ids; the spec→plan chain produced no supersession prompt, verified
non-vacuous — the session read the spec, the backlog, and the existing plan for the same spec.

**Two plan defects were found by running things, and both are fixed above:** the `--all` flag
carried four senses rather than one (`f1cf5d7`), and the final-verification backlog check asserted
a condition that fails on correct work (`3f6caea`).

**Task 13 was pulled forward, deliberately.** It asserts only Task 2's committed content
(the three `SKILL.md` pins) plus fixtures it builds itself, so it had no dependency on
Tasks 4–12. Running it early tested the inbound pipeline — the fragment already found
defective twice — against 346 stable lines instead of against the same pipeline buried
under five more sections. It is now a live regression guard for Tasks 4–8: `run-fixture-tests.sh`
fails if an editing pass reworks `show-toplevel`, `[ -n "$R" ]` or the `sed` normalisation out
of the skill. **Run it after every commit in Tasks 4–8** — it costs nothing.

`skills/backlog/SKILL.md` is at 346 lines with seven sections, ending at `## Ranking`.
Tasks 4–8 append to it in order.

**The spec was amended during implementation.** Tasks 2 and 3 uncovered four defects in
spec-pinned content; the fixes were applied to the skill, the spec and this plan together. The
spec is still authoritative — it is simply now correct where it was not.

**One instruction changed the defect yield more than anything else, so keep it:**
*if a task's content contains a shell command or any executable fragment, RUN IT against a
fixture with a known answer before committing it.* Every defect that mattered was found by
running something; none were found by reading. Ten rounds of document review passed a pipeline
that silently no-ops, a guard clause that never fires, an age command with no repo-root pin, and
an ordering chain whose first two keys are absent from live data.

**Known hazard for Tasks 4–8:** they all append to one file. A whole-section splice will clobber
concurrent line edits elsewhere in that file — this happened once and was caught on self-review.
Rebase onto in-flight edits rather than re-splicing.

**Tasks 11 and 12 edit `skills/brainstorming/SKILL.md` and `skills/writing-plans/SKILL.md`** —
the skills the Superpowers workflow itself runs under. Get human eyes on those before they land.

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
| `skills/brainstorming/SKILL.md` | modify | Six edits — precondition (e), run-start, step 6, step 8.1, step 9, step 10 (two sites, three edits: both widenings plus the new resolution wording) |
| `skills/writing-plans/SKILL.md` | modify | Three edits (plan-save `register`, Advisory-Pass commit broadening, Execution Handoff carve-out) |
| `tests/backlog/check-config-rows.sh` | create | Asserts the two config rows land in all four touch points |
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

- [x] **Step 1: Write the failing check**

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
check "backlog_registration prose explains quiet" "$CFG" 'quiet.*register, never prompt'
echo "commands/config.md:"
# The scaffold list is NOT enumerated here — commands/config.md points at the
# Recognized-values table so there is only ever one list to keep true.
check "scaffold points at the Recognized values table" "$CMD" 'Recognized values'
exit $fail
```

```bash
chmod +x tests/backlog/check-config-rows.sh
```

- [x] **Step 2: Run it to verify it fails**

Run: `./tests/backlog/check-config-rows.sh`
Expected: the five `config/spandapowers.md` checks all `FAIL:`, exit status 1. The
`commands/config.md` pointer check may already pass if that file happens to name the table — its
job is to stop a future engineer re-introducing an enumerated copy, not to fail first.

- [x] **Step 3: Add the two rows to the `limits` table**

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

- [x] **Step 4: Add the per-key prose**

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

- [x] **Step 5: Add the two `Recognized values` rows**

In `config/spandapowers.md` § `### Recognized values`, extend the table:

```markdown
| `backlog_surfacing` | exactly `enabled` or `disabled` |
| `backlog_registration` | exactly `enabled`, `quiet`, or `disabled` |
```

- [x] **Step 6: Update the scaffold list**

In `commands/config.md`, in the section describing the `scaffold` argument, after the existing
description, add:

```markdown
"Every recognized key" means **every key in `config/spandapowers.md`'s `## models` and `## limits`
tables** — those two tables are the single source of truth for *which* keys exist,
and § "Recognized values" lists the legal values for them. Adding a row to `models` or `limits` is
what makes `scaffold` emit the key.
```

**Point at the two key tables, not at § "Recognized values".** That section is a *value* table, not a
key list: it has no row for any of the seven `models` roles (they are covered by one catch-all row
literally named `model rows`), and one of its rows names two keys at once
(`` `burndown.stages`, `advisor.stages` ``). An agent emitting one key per row of it would scaffold a
bogus `model rows` entry and silently drop all seven model roles.

**Do not enumerate the keys here.** `commands/config.md` deliberately says "every recognized key"
without listing them, so there is exactly one list to keep true. A second, hand-maintained copy
would drift the next time a config row is added — including the two rows this very task adds. The
spec's touch point 4 is satisfied by making the pointer explicit, not by duplicating the list.

- [x] **Step 7: Run the check to verify it passes**

Run: `./tests/backlog/check-config-rows.sh`
Expected: six `ok:` lines, exit status 0.

- [x] **Step 8: Verify the dispatch arithmetic is untouched**

Run: `grep -n '72' commands/config.md`
Expected: the existing `= **72**` line and its exclusion note, unchanged. Spec § "Configuration": this feature adds zero dispatches, so the figure must not move.

- [x] **Step 9: Commit**

```bash
git add config/spandapowers.md commands/config.md tests/backlog/check-config-rows.sh
git commit -m "feat(config): backlog_surfacing and backlog_registration rows"
```

---

### Task 2: `skills/backlog/SKILL.md` — frontmatter, overview, and the data layer

**Files:**
- Create: `skills/backlog/SKILL.md`

- [x] **Step 1: Write the frontmatter and overview**

```markdown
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
```

**The `description` is trigger-shaped on purpose.** `skills/writing-skills/SKILL.md` names a
what-it-does summary as a tested trap — "descriptions that summarize workflow create a shortcut
Claude will take" — and this skill has four modes, three of which fire from other skills rather than
from a user sentence. Do not rewrite the description into a mode summary; the trigger phrasing is
what makes both the `/backlog` route and the plain-language route ("show me the backlog") reach it,
which is the affordance Task 9 relies on for harnesses that ship no `commands/` directory.

- [x] **Step 2: Write the index schema section**

Append:

````markdown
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
````

- [x] **Step 3: Write the `## Declined` block section**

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
````

- [x] **Step 4: Write the indexable-set and inbound-count section**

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
````

- [x] **Step 5: Verify the structure**

Run:
```bash
grep -c '^## ' skills/backlog/SKILL.md
grep -n 'grep -vxF -- docs/superpowers/doc-index.md' skills/backlog/SKILL.md
grep -n 'terminates at the first' skills/backlog/SKILL.md
grep -n 'show-toplevel' skills/backlog/SKILL.md
```
Expected: at least 4 `##` headings; the registry-exclusion filter present; the parse-boundary rule present; the pinned repo-root invocation present.

- [x] **Step 6: Commit**

```bash
git add skills/backlog/SKILL.md
git commit -m "feat(backlog): index schema, declined block, inbound counting"
```

---

### Task 3: `skills/backlog/SKILL.md` — ranking

**Files:**
- Modify: `skills/backlog/SKILL.md`

- [x] **Step 1: Append the ranking section**

````markdown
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

> **Amended 2026-08-03, after Task 3 shipped.** This paragraph replaced an earlier one that made
> `checked` an ordering key under `--all`. `skills/backlog/SKILL.md` was edited in place at the same
> time, so Task 3 stays done — do not re-run it.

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
````

- [x] **Step 2: Verify**

Run each separately — the bare words `direct` and `related` occur throughout ordinary prose, so an
alternation over them proves nothing:

```bash
grep -n '^| `direct` |'          skills/backlog/SKILL.md
grep -n '^| `related` |'         skills/backlog/SKILL.md
grep -n 'so the order is \*\*total\*\*' skills/backlog/SKILL.md
grep -n 'items print before documents'  skills/backlog/SKILL.md
```
Expected: exactly one hit from each command — the two band table rows, the totality statement, and
the cross-noun rule.

- [x] **Step 3: Commit**

```bash
git add skills/backlog/SKILL.md
git commit -m "feat(backlog): relevance bands and importance ordering"
```

---

### Task 4: `skills/backlog/SKILL.md` — browse mode and arguments

**Files:**
- Modify: `skills/backlog/SKILL.md`

- [x] **Step 1: Append the arguments section**

````markdown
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
````

- [x] **Step 2: Append the two output modes**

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
````

- [x] **Step 3: Verify**

```bash
grep -nE 'Neither falls back|cuts where inbound|stays open' skills/backlog/SKILL.md
```
Expected: three hits — the no-fallback rule, the document-section cutoff, and the stays-open rule.
The pattern is `Neither falls back` because that is the wording Step 1 writes; do not edit the prose
to match a different pattern.

- [x] **Step 4: Commit**

```bash
git add skills/backlog/SKILL.md
git commit -m "feat(backlog): browse mode, arguments, and output shapes"
```

---

### Task 5: `skills/backlog/SKILL.md` — reconcile mode

**Files:**
- Modify: `skills/backlog/SKILL.md`

- [x] **Step 1: Append the reconcile section**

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

So **batching is the default guidance, not the fallback**: offer the backfill
**ten documents at a time, newest first**, and ask whether to continue after each batch. Taking them
all at once remains available for anyone who wants it; declining entirely is always available, and
the declined-path memory means the offer does not then nag.
````

- [x] **Step 2: Verify**

Run: `grep -nE 'renamed\?|previously declined|ten documents at a time|never fires the supersession' skills/backlog/SKILL.md`
Expected: all four rules present.

- [x] **Step 3: Commit**

```bash
git add skills/backlog/SKILL.md
git commit -m "feat(backlog): reconcile, rename detection, declined memory, batched backfill"
```

---

### Task 6: `skills/backlog/SKILL.md` — register mode

**Files:**
- Modify: `skills/backlog/SKILL.md`

- [x] **Step 1: Append the register section**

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
````

- [x] **Step 2: Verify**

Run: `grep -nE 'single strongest match|predecessor artifact|degrade|unconditional with respect' skills/backlog/SKILL.md`
Expected: all four rules present.

- [x] **Step 3: Commit**

```bash
git add skills/backlog/SKILL.md
git commit -m "feat(backlog): register mode, supersession prompt, chain exclusion"
```

---

### Task 7: `skills/backlog/SKILL.md` — surface mode

**Files:**
- Modify: `skills/backlog/SKILL.md`

- [x] **Step 1: Append the surface section**

````markdown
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
````

- [x] **Step 2: Verify**

```bash
grep -nE 'sets .PB-NNNN. in run state|still fires|prints nothing at all' skills/backlog/SKILL.md
```
Expected: the run-state rule, the three `still fires` rows of the per-signal table, and the
silent-on-no-match rule all present.

- [x] **Step 3: Commit**

```bash
git add skills/backlog/SKILL.md
git commit -m "feat(backlog): surface mode and per-signal suppression"
```

---

### Task 8: `skills/backlog/SKILL.md` — remaining write paths, errors, commits

**Files:**
- Modify: `skills/backlog/SKILL.md`

- [x] **Step 1: Append the remaining write paths**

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

- [x] **Step 2: Verify the whole skill file is coherent**

Assert the sections by name, not by count. A bare `grep -c '^## '` reads **14** on a correctly-built
file, because the literal `## Declined` line inside the fenced sample in Task 2 Step 3 matches too —
a count assertion here fails on correct work and teaches the engineer to ignore it.

```bash
head -4 skills/backlog/SKILL.md
for s in "Overview" "Modes" "The index file" "What is indexable" \
         "Inbound reference count" "Ranking" "browse\` mode" "reconcile\` mode" \
         "register\` mode" "surface\` mode" "Remaining write paths" "Commits" \
         "Error handling"; do
  grep -q "^## .*$s" skills/backlog/SKILL.md && echo "  ok: $s" || echo "  MISSING: $s"
done
grep -nE 'TODO|TBD|FIXME' skills/backlog/SKILL.md || echo "no placeholders"
wc -l skills/backlog/SKILL.md
```
Expected: valid YAML frontmatter with `name: backlog`; thirteen `ok:` lines and no `MISSING:`;
`no placeholders`.

- [x] **Step 3: Run the skill through `writing-skills`**

The spec's § "Constraints carried" requires the new skill to follow `skills/writing-skills`, and
this is the first point at which the file is complete enough to check. Invoke
**`spandapowers:writing-skills`** over `skills/backlog/SKILL.md` and apply what it returns.

**What must survive the pass verbatim.** Tasks 2–7 verified each of these by exact `grep`, and every
one of those greps ran *before* this step, so a reworded clause would sail through:

- `description` stays **trigger-shaped** (Task 2 Step 1). If the pass suggests condensing it into a
  summary of the four modes, that is the exact trap `writing-skills` itself documents — keep the
  triggers.
- `grep -vxF -- docs/superpowers/doc-index.md` — the registry exclusion in the inbound pipeline.
- `show-toplevel`, ``[ -n "$R" ]`` and ``sed 's#^\./##'`` — the pins that make the inbound count
  independent of where the command was invoked from. Without all three, the exclusion filters
  silently no-op. The `[ -n "$R" ]` in particular looks like belt-and-braces and is not: without
  it the `|| exit` never fires, because `cd ""` returns 0.
- `terminates at the first` — the `## Declined` parse boundary.
- ``| `direct` |`` and ``| `related` |`` — the two band table rows.
- `so the order is **total**` and `items print before documents` — the ordering rules.
- `Neither falls back`, `cuts where inbound`, `stays open` — the browse rules.
- `renamed?`, `previously declined`, `ten documents at a time`, `never fires the supersession`.
- `single strongest match`, `predecessor artifact`, `unconditional with respect`.
- `sets `PB-NNNN` in run state`, `still fires`, `prints nothing at all`.
- `ask about neither and say so in one line` — in **both** `register` and `surface`.

Accept wording changes anywhere else; refuse them here and say so in the reply.

- [x] **Step 4: Re-run the earlier tasks' assertions against the post-pass file**

A reworded load-bearing clause must fail the build, not pass silently. Re-run every verification
command from Tasks 2–7 unchanged:

```bash
grep -n 'grep -vxF -- docs/superpowers/doc-index.md' skills/backlog/SKILL.md
grep -n 'show-toplevel' skills/backlog/SKILL.md
grep -nF -- '[ -n "$R" ]' skills/backlog/SKILL.md
grep -nF "sed 's#^\./##'" skills/backlog/SKILL.md
grep -n 'terminates at the first' skills/backlog/SKILL.md
grep -n '^| `direct` |'  skills/backlog/SKILL.md
grep -n '^| `related` |' skills/backlog/SKILL.md
grep -n 'so the order is \*\*total\*\*' skills/backlog/SKILL.md
grep -n 'items print before documents'  skills/backlog/SKILL.md
grep -nE 'Neither falls back|cuts where inbound|stays open' skills/backlog/SKILL.md
grep -nE 'renamed\?|previously declined|ten documents at a time|never fires the supersession' skills/backlog/SKILL.md
grep -nE 'single strongest match|predecessor artifact|degrade|unconditional with respect' skills/backlog/SKILL.md
grep -nE 'sets .PB-NNNN. in run state|still fires|prints nothing at all' skills/backlog/SKILL.md
grep -c 'ask about neither and say so in one line' skills/backlog/SKILL.md
```

Expected: the same hits those tasks expected, plus **2** for the last command (one in `register`, one
in `surface`). Any that now reads zero means the `writing-skills` pass reworded a clause the design
depends on — restore that clause's exact wording before committing.

- [x] **Step 5: Commit**

```bash
git add skills/backlog/SKILL.md
git commit -m "feat(backlog): checked, decisions, commits, error handling"
```

---

### Task 9: `commands/backlog.md`

**Files:**
- Create: `commands/backlog.md`

- [x] **Step 1: Write the command**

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

Invoke as `/spandapowers:backlog`. On harnesses that ship no `commands/` directory — the downstream
**Codex** plugin excludes it, though `.cursor-plugin/plugin.json` does ship it — the portable route
is plain language: "show me the backlog", "what have we said about clustering". Both reach the same
skill, which is where all the work lives.
```

**No section headings in this file.** Spec § "Architecture" says the command follows the shape
`commands/product-advisor.md` already uses — plain prose. `commands/config.md`'s `## Name` section
exists because the bare `/config` collides with a Claude Code built-in and users need telling to
type the namespaced form; `/backlog` has no such collision, so the heading would be cargo-culted
structure. The one portable-path sentence is folded into the prose instead.

- [x] **Step 2: Verify**

Run:
```bash
head -3 commands/backlog.md
grep -c 'Task tool call' commands/backlog.md
wc -l commands/backlog.md
```
Expected: valid frontmatter; the zero-dispatch prohibition present; well under `commands/config.md`'s 120 lines, since this one delegates.

- [x] **Step 3: Commit**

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

- [x] **Step 1: Read the clause you are amending**

Run: `grep -n 'do not modify the entry body' skills/product-advisor/SKILL.md`
Expected: one hit, inside step 4's `re-observation` branch. The full clause reads:

> match with an `open` entry → **re-observation**: treat as `resurface PB-NNNN` (counted in `{m} resurfaced`); surface the entry's **stored** prose, discard the fresh derivation, do not modify the entry body (an observation date may optionally be appended). No duplicate entry.

- [x] **Step 2: Replace that clause**

Change it to:

```markdown
     - match with an `open` entry → **re-observation**: treat as `resurface PB-NNNN` (counted in `{m} resurfaced`); surface the entry's **stored** prose, discard the fresh derivation, and do not modify the entry body **except its `observed:` line, which is the one carve-out**: increment its count and set its date to `current_date`. If the entry has no `observed:` line (every entry written before this change), **write one**, as `observed: 2 · last {current_date}` — the missing line reads as `1`, and this is its second observation. No duplicate entry.
```

The carve-out must be explicit. Without it the sentence contains two contradictory instructions and
the stricter one wins, so the increment silently never happens. The create-if-absent half matters
just as much: every entry that predates this change lacks the line, so an increment-only rule would
have nothing to increment on exactly the entries most likely to be re-observed.

- [x] **Step 3: Add `observed:` to what step 5 writes**

Step 5 ("Persist") enumerates the fields a genuinely-new entry is written with — `PB-NNNN`,
`status: open`, the verbatim `summary:`, the `origin:` stamp, the `value`/`suggestion` prose, and
`decision: undecided`. **`observed:` is absent from that list, so without this edit no entry is ever
born with the line** and Step 2's re-observation branch has nothing to find.

In `skills/product-advisor/SKILL.md` step 5, in the sentence listing what each new entry carries,
add `observed:` alongside `decision:`. The existing sentence

> Each new entry is written `decision: undecided` (the spec/plan gate decides it in the same run, subject to the 4-item cap; impl leaves it `undecided`; standalone may decide it via the sweep).

becomes:

```markdown
Each new entry is written `observed: 1 · last {current_date}` (its first observation is the one that created it — the same `{current_date}` the `origin:` stamp uses, obtained by running `date +%Y-%m-%d`, never recalled) and `decision: undecided` (the spec/plan gate decides it in the same run, subject to the 4-item cap; impl leaves it `undecided`; standalone may decide it via the sweep).
```

- [x] **Step 4: Add the field to the backlog schema block**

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

- [x] **Step 5: Note the commit condition is unchanged**

Add one sentence to § "Parent commit ownership", **after the four per-stage bullets, at the end of
the section**. Do not insert after the intro paragraph: it ends "Every stage has a named committer:"
and the bullets are what that colon introduces.

```markdown
An `observed:` increment dirties `product-backlog.md`, so it is picked up by each parent's existing
"commit the backlog only if dirty" condition. **No new commit and no new commit condition.**
```

- [x] **Step 6: Verify**

Run:
```bash
grep -n 'observed:' skills/product-advisor/SKILL.md
grep -c 'one carve-out' skills/product-advisor/SKILL.md
grep -c 'Each new entry is written `observed:' skills/product-advisor/SKILL.md
```
Expected: `observed:` hits covering all four sites — the step-4 carve-out clause, the step-5 write
list, the schema sample entry, and the field bullet; `1` for the carve-out; `1` for the write list.
Read the line numbers rather than counting hits: the field bullet names the field more than once. If the
step-5 hit is missing, entries are still being created without the line and the increment is dead
code.

- [x] **Step 7: Commit**

```bash
git add skills/product-advisor/SKILL.md
git commit -m "feat(product-advisor): persist observed: count on re-observation"
```

---

### Task 11: `skills/brainstorming/SKILL.md` — six edits

**Files:**
- Modify: `skills/brainstorming/SKILL.md`

**Three of the sites below carry the identical widened launch-parameter phrasing** — step 8.1, the
step 10 context-file guard, and the step 10 close-out flip. Missing any one silently loses the link
on some runs — which is exactly the defect the spec's burndown caught twice. Do all three.

- [x] **Step 1: Add `backlog` to precondition (e)'s dispatch list**

Precondition (e) carries an **enumerated** list of config-consuming skills, and Steps 2 and 3 below
add two `backlog` invocations (`surface` and `register`) that consume config keys. Leave the list
alone and it is stale the moment this lands. Change:

> e. Forward `resolved_config` to every skill you dispatch that consumes a config key — `burndown-reviews`, `product-advisor`, `delegating-research-spikes`. Dispatches that consume no key get nothing.

to:

```markdown
   e. Forward `resolved_config` to every skill you dispatch that consumes a config key — `burndown-reviews`, `product-advisor`, `delegating-research-spikes`, `backlog`. Dispatches that consume no key get nothing.
```

`backlog` is invoked, not `Task`-dispatched — it is host reasoning and costs zero dispatches — but it
reads `backlog_surfacing` and `backlog_registration` from the forwarded value and must never
re-resolve them, so it belongs in this list.

- [x] **Step 2: Add the run-start surfacing precondition**

Insert **after the `Top-level detection` paragraph and the `This check is INDEPENDENT of
advisor_intent` paragraph that closes the launch-check block** — that is, at the end of the
precondition blocks, immediately before checklist item 1. Do not insert directly after the
**Promoted-now launch check** paragraph itself: that would separate the check from the two
paragraphs that qualify it.

```markdown
**Topic surfacing (run start, precondition).** After the `promoted-now` launch check resolves —
order matters, because launching a promoted item changes the run's topic — invoke the `backlog`
skill in `surface` mode with the run's topic **and `resolved_config`** (the same value you forward
to every other config-consuming dispatch, per precondition (e) above — `surface` reads
`backlog_surfacing` from it and must never re-resolve it), unless `backlog_surfacing` resolves to
`disabled` or a suppression signal applies (the per-signal table lives in `skills/backlog/SKILL.md`
§ "Suppression, stated signal by signal"; the launch check's skip list is **not** inherited
wholesale). It prints at most 3 documents and 3 items, or nothing at all on no match, and may ask
one item-link question and one document-read offer. On yes to the former it sets `PB-NNNN` in run
state; on yes to the latter it reads that one document. It writes no file. Zero dispatch:
`surface` is host reasoning, not a `Task` call, so precondition (e)'s forwarding rule applies
without the dispatch count moving.

**One activation line, once.** Self-registration only ever indexes documents written *after*
install, and everything that pre-dates it reaches the index solely through `/backlog`'s reconcile
backfill — a command nothing in the flow otherwise mentions. In a repo that already has documents,
which is every repo this feature was measured in, that leaves it inert until the user independently
discovers the command. So: when surfacing runs, finds **nothing**, and `doc-index.md` is absent or
holds fewer rows than there are indexable documents, print one line —
`no document index yet; /backlog will build one` — and record the decline exactly as reconcile's
`## Declined` block records its own, so it is never printed twice. One line, on one run, at the
moment the user is most likely to want prior art.
```

- [x] **Step 3: Add `register` to step 6**

Change checklist item 6 from:

```markdown
6. **Write design doc** — save to `docs/superpowers/specs/YYYY-MM-DD-<topic>-design.md` and commit
```

to:

```markdown
6. **Write design doc** — save to `docs/superpowers/specs/YYYY-MM-DD-<topic>-design.md`, invoke the `backlog` skill in `register` mode for that path (passing the originating idea or handoff document as `predecessor path` when this run was seeded from one, else *none*, and `resolved_config`, from which `register` reads `backlog_registration`), and commit — the index line rides this commit, no new commit is created
```

- [x] **Step 4: Widen step 8 sub-step 1 — the PRIMARY write site**

In checklist step 8, sub-step 1, change:

> If this run was launched carrying `Promoted-from: PB-NNNN`, write that as a `Promoted-from: PB-NNNN` line in this file

to:

```markdown
If this run was launched carrying `Promoted-from: PB-NNNN` **or has a `PB-NNNN` set in run state by run-start topic surfacing**, write that as a `Promoted-from: PB-NNNN` line in this file
```

- [x] **Step 5: Add the eligibility exclusion at step 9**

Append **at the end of checklist item 9** — after its closing sentence "Do NOT add a second pause —
the decision questions ride the existing spec-review gate." The phrase "Hold that eligibility list
for the user-review gate (next step)" is mid-sentence; splitting there breaks the clause that
follows it.

```markdown
**Exclude a surfacing-linked `PB-NNNN` from that list.** If run-start topic surfacing linked this run to an entry, that entry is already bound to this run's outcome and the close-out at step 10 owns it. Leaving it in the list would let a "keep open" or "dismiss" answer at the gate be overwritten moments later by the close-out flip. `product-advisor`'s own eligibility computation is untouched — the exclusion is a fact about this run, not about the entry.
```

- [x] **Step 6: Widen both step 10 sites**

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

- [x] **Step 7: Verify all six edits landed**

**Count occurrences, not lines.** Two of the three widening sites — the step 10 **Context-file
existence guard** and the step 10 **close-out flip** — live on the *same physical line* of
`skills/brainstorming/SKILL.md` (step 10's promotion close-out paragraph is one long line). A
`grep -c` counts matching lines and would read **2** on a fully correct file, sending you hunting a
site that is not missing.

Run:
```bash
grep -o 'set in run state by run-start topic surfacing' skills/brainstorming/SKILL.md | wc -l
grep -c 'linked at brainstorm start' skills/brainstorming/SKILL.md
grep -c 'surface. mode' skills/brainstorming/SKILL.md
grep -c 'register. mode' skills/brainstorming/SKILL.md
grep -c 'research-spikes., .backlog' skills/brainstorming/SKILL.md
```
Expected: **3** for the widening (step 8.1, step 10 guard, step 10 flip); 1 for the new resolution wording; 1 each for the two mode invocations; 1 for `backlog` in precondition (e)'s enumerated list.

If the first number is not exactly 3, one of the three sites was missed — find it before committing.
To see which, run `grep -n 'set in run state by run-start topic surfacing' skills/brainstorming/SKILL.md`:
it should report **two distinct line numbers**, the second one twice over in the `-o` count.

- [x] **Step 8: Commit**

```bash
git add skills/brainstorming/SKILL.md
git commit -m "feat(brainstorming): run-start surfacing, register, and run-state link widening"
```

---

### Task 12: `skills/writing-plans/SKILL.md` — three edits

**Files:**
- Modify: `skills/writing-plans/SKILL.md`

**The commit is instructed twice, in two sections, and both must be amended.** § "Product Advisory
Pass" states it once and § "Execution Handoff" states it again with its own omit clause. Editing only
the first leaves the file saying "unconditional with respect to the three omit conditions" in one
section and "Omit all of this on any of three" in the other — and on a `No suggestions.` run, the
commonest path of all, the executor follows the second and the plan file plus its `doc-index.md` line
sit uncommitted with no owner. Steps 2 and 3 are one fix at two sites; do not do either alone.

- [x] **Step 1: Add `register` at the plan-save step, and add `backlog` to the run-start dispatch list**

Two edits, both in `skills/writing-plans/SKILL.md`. First, the plan-save step. Change:

```markdown
**Save plans to:** `docs/superpowers/plans/YYYY-MM-DD-<feature-name>.md`
- (User preferences for plan location override this default)
```

to:

```markdown
**Save plans to:** `docs/superpowers/plans/YYYY-MM-DD-<feature-name>.md`
- (User preferences for plan location override this default)
- After saving, invoke the `backlog` skill in `register` mode for that path, passing **the spec you wrote this plan from** as `predecessor path` and **`resolved_config`** (the same value you already forward to every config-consuming dispatch; `register` reads `backlog_registration` from it and must never re-resolve it). The predecessor input is what stops the supersession prompt misfiring on the spec → plan chain, which is a continuation and not a replacement. The index line is committed at the Execution Handoff (below) — writing-plans creates no plan-save commit. Zero dispatch: `register` is host file editing, not a `Task` call.
```

Second, the run-start config-resolution list. `skills/writing-plans/SKILL.md`'s run-start block
carries an **enumerated** list of config-consuming skills — the exact sibling of `brainstorming`'s
precondition (e), which Task 11 Step 1 updates for the same reason. The edit above adds a
config-consuming `backlog` invocation, so leaving the list alone makes it stale the moment this
lands. Change:

> 5. Forward `resolved_config` to every skill you dispatch that consumes a config key — `burndown-reviews`, `product-advisor`, `delegating-research-spikes`. Dispatches that consume no key get nothing.

to:

```markdown
5. Forward `resolved_config` to every skill you dispatch that consumes a config key — `burndown-reviews`, `product-advisor`, `delegating-research-spikes`, `backlog`. Dispatches that consume no key get nothing.
```

`backlog` is invoked, not `Task`-dispatched — it is host reasoning and costs zero dispatches — but
`register` reads `backlog_registration` from the forwarded value and must never re-resolve it, so it
belongs in this list.

- [x] **Step 2: Broaden the commit in § "Product Advisory Pass"**

In § "Product Advisory Pass", the commit sentence currently reads:

> Then, only if `docs/superpowers/product-backlog.md` exists and is dirty … stage and commit it, with any accepted fold-in plan edits, or on its own. On any of **three** cases nothing was written, so skip the commit: a `No suggestions.` run; an intent skip (`advisor_intent == skip`); or a **config-gated skip** …

Add immediately after that sentence:

```markdown
**The plan file and its `doc-index.md` line are committed here too, and that commit is unconditional with respect to the three omit conditions above.** `writing-plans` has no other commit site — its "Step 5: Commit" is part of the plan *template*, an instruction to whoever later executes the plan — so an index line appended at plan-save would otherwise sit uncommitted with no named owner, on the commonest path of all (a `No suggestions.` advisor run). Stage and commit whenever **any** of the plan file, `docs/superpowers/doc-index.md`, or `docs/superpowers/product-backlog.md` is dirty, folding the backlog in only if it too is dirty.
```

- [x] **Step 3: Carve the commit out of § "Execution Handoff"'s omit clause**

This is the second statement of the same commit. In § "Execution Handoff", the sentence currently
reads:

> Apply each choice's transition (the decision-outcome set in the Product Advisory Pass section above), perform any fold-in edits to the plan, then commit the backlog if dirty — all before dispatching the execution skill. This exchange is the plan-stage advisory gate. Omit all of this on any of three: a `No suggestions.` run, an intent skip (`advisor_intent == skip`), or a config-gated skip where the invoked skill returned its "skipped by config" notice.

Replace it with:

```markdown
Apply each choice's transition (the decision-outcome set in the Product Advisory Pass section above) and perform any fold-in edits to the plan — all before dispatching the execution skill. This exchange is the plan-stage advisory gate. **Omit the decision questions, the transitions and the fold-in edits** on any of three: a `No suggestions.` run, an intent skip (`advisor_intent == skip`), or a config-gated skip where the invoked skill returned its "skipped by config" notice. **The commit is not one of the things omitted.** Whatever the advisor did or did not return, stage and commit here whenever **any** of the plan file, `docs/superpowers/doc-index.md`, or `docs/superpowers/product-backlog.md` is dirty — folding the backlog in only if it too is dirty — before dispatching the execution skill.
```

The three omit conditions now scope to the advisory work only. The commit is stated once per section
and says the same thing in both, which is the whole point of doing Steps 2 and 3 together.

- [x] **Step 4: Verify**

Run:
```bash
grep -c 'unconditional with respect to the three omit conditions' skills/writing-plans/SKILL.md
grep -c 'predecessor path' skills/writing-plans/SKILL.md
grep -o 'resolved_config' skills/writing-plans/SKILL.md | wc -l
grep -c 'commit the backlog if dirty' skills/writing-plans/SKILL.md
grep -c 'The commit is not one of the things omitted' skills/writing-plans/SKILL.md
grep -o 'doc-index.md' skills/writing-plans/SKILL.md | wc -l
grep -c 'research-spikes., .backlog' skills/writing-plans/SKILL.md
```
Expected: 1 each for the first two. The third must be **one greater** than it was before this task —
capture the count before editing, since `writing-plans` already forwards `resolved_config` to
several dispatches.

The fourth is the carve-out assertion and must read **0**: the unqualified "commit the backlog if
dirty" phrasing must no longer appear anywhere in the file, because every surviving instance is a
site still telling the executor to skip the plan-file commit on a `No suggestions.` run. (`grep -c`
prints `0` and exits 1 when nothing matches — that exit status *is* the pass here.) The fifth is 1,
and the sixth is **3** — one broadened commit condition per section (Steps 2 and 3), plus the
descriptive "its `doc-index.md` line" mention inside Step 2's Advisory-Pass paragraph. If the fourth
is not 0 or the sixth is under 3, one of the two sites was missed; do not commit until both are
amended.

The seventh is **1** — `backlog` appended to the run-start config-consuming list (Step 1's second
edit). A `0` means that list is already stale.

- [x] **Step 5: Commit**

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
the reconcile set difference, the rename pairing, the `## Declined` parse boundary as it affects
those counts, and declined-fingerprint expiry. Parsing of *field content*, ordering and banding are
agent behaviour and belong to Task 14.

**Two traps this task exists to avoid, both of which the first draft of it fell into.** An
assertion that compares a freshly-computed `git hash-object` against another freshly-computed
`git hash-object` cannot fail under any implementation — it proves SHA-1 is a function, not that
declines expire. And a set-difference that parses the whole index file swallows the `## Declined`
rows, which is the very bug the skill's parse-boundary rule is written to prevent. Both are fixed
below; do not simplify them back.

- [x] **Step 1: Build the inbound fixture tree**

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

- [x] **Step 2: Write the failing test runner**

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
# For properties whose real requirement is "at least one". Six later tasks append
# to SKILL.md; a second legitimate mention of a pinned string must not fail as
# loudly as zero. Non-numeric or empty input (a missing file) counts as 0.
assert_ge1() { # description, actual count
  case "${2:-}" in ''|*[!0-9]*) n=0 ;; *) n="$2" ;; esac
  if [ "$n" -ge 1 ]; then echo "  ok: $1"; else echo "  FAIL: $1 — expected at least 1, got '${2:-}'"; fail=1; fi
}

# The exclusion chain from skills/backlog/SKILL.md § "Inbound reference count",
# reading `grep -rl` output on stdin. Split out so the regression check below can
# feed it each output form directly, which is the only way to test it in
# isolation from the invocation that produced the input.
exclude_and_count() { # path
  sed 's#^\./##' \
    | grep -vxF -- "$1" \
    | grep -vxF -- docs/superpowers/doc-index.md \
    | wc -l | tr -d ' '
}

# Mirrors the shipped pipeline. One substitution: the shipped version pins cwd
# with `git rev-parse --show-toplevel`, but this fixture tree is a subdirectory
# of this repo rather than its own git root, so `show-toplevel` would resolve to
# the real repo root and search the wrong tree. The fixture root is substituted
# for the git root; every other element is identical. Both pins — the cd and the
# literal relative `docs/` root — are load-bearing, and neither takes a caller
# argument on purpose: that is precisely what stops an absolute or `./`-prefixed
# search root reaching the filters.
inbound() { # path, fixture root
  ( cd "$2" || exit
    grep -rl --include='*.md' -F -- "$1" docs/ | exclude_and_count "$1" )
}

echo "inbound counting:"
R="$HERE/fixtures/inbound"
ALPHA=docs/superpowers/specs/2026-01-01-alpha-design.md
assert_eq "cited twice by one plan + once by a context file = 2 distinct sources" \
  2 "$(inbound "$ALPHA" "$R")"
assert_eq "indexed but otherwise uncited = 0 (registry must be excluded)" \
  0 "$(inbound docs/superpowers/specs/2026-01-03-orphan-design.md "$R")"

# Regression, 2026-07-27. Both `grep -vxF` filters match whole lines against
# repo-relative paths, so they silently no-op on absolute or `./`-prefixed
# input: every document then gained +2, the orphan block could never fire, and
# nothing in the output distinguished a broken run from a correct one. Measured
# on a fixture with a known answer of 2, the pre-fix pipeline returned 2 from
# the repo root with a relative root, 4 with an absolute root, and 4 from inside
# docs/.
#
# READ THIS BEFORE EDITING THE CHECKS BELOW. The defect is a function of the
# *form of the path list* the filters receive, not of the caller's working
# directory. Varying only the cwd does not reproduce it — the pre-fix helper
# also cd'd to an absolute fixture root, so it too returned 2 from everywhere,
# and a cwd-only invariance check passes against the broken pipeline. Verified,
# not assumed. So the discriminating checks are the two below it: the
# `./`-prefixed list, and the pins in the skill that make the absolute form
# unreachable. Do not delete those in favour of the cwd loop.
echo "inbound counting is invocation-invariant:"
a="$(inbound "$ALPHA" "$R")"
b="$(cd / && inbound "$ALPHA" "$R")"
c="$(cd "$R/docs" 2>/dev/null && inbound "$ALPHA" "$R")"
if [ "$a" = "$b" ] && [ "$b" = "$c" ] && [ "$a" = 2 ]; then
  echo "  ok: same count (2) from every working directory (guards the internal cd)"
else
  echo "  FAIL: inbound count is invocation-dependent ($a from the fixture root, $b from an absolute cwd, $c from inside docs/; expected 2 everywhere) — the exclusion filters are not firing"
  fail=1
fi
# DISCRIMINATOR 1 — the `./`-prefixed form. Pre-fix, with no `sed`
# normalisation, every line survived both filters and this returned 4.
assert_eq "exclusion filters survive ./-prefixed grep output (pre-fix: 4)" 2 \
  "$(printf './%s\n' "$ALPHA" \
       docs/superpowers/plans/2026-01-02-alpha.md \
       docs/superpowers/specs/2026-01-01-alpha-design.context.md \
       docs/superpowers/doc-index.md | exclude_and_count "$ALPHA")"
# Why the absolute form is not asserted the same way: it cannot be normalised
# after the fact — an absolute list carries no repo-relative prefix to strip —
# so it is prevented rather than tolerated. This probe honours a caller-supplied
# search root, i.e. it is the invocation the pre-fix text permitted, and it
# demonstrates the cost: 4 where the pinned `inbound` gives 2. It is a
# characterisation of why the pin exists, which is why the pin itself is what
# gets asserted, next. The expected 4 is the corrected chain's answer for an
# absolute root, deliberately pinned: if the absolute case is ever normalised
# rather than prevented, change this expectation to 2.
probe_unpinned() { # path, fixture root, caller-supplied search root
  ( cd "$2" || exit
    grep -rl --include='*.md' -F -- "$1" "$3" | exclude_and_count "$1" )
}
assert_eq "an absolute search root defeats the filters — hence the pin" \
  "2 4" "$(inbound "$ALPHA" "$R") $(probe_unpinned "$ALPHA" "$R" "$R/docs/")"
# DISCRIMINATOR 2 — the pins themselves. If a later editing pass reworks these
# two lines out of the skill, the absolute form becomes reachable again and
# this is the only thing that fails.
SKILL="$HERE/../../skills/backlog/SKILL.md"
assert_ge1 "SKILL.md pins cwd to the repo root before counting" \
  "$(grep -c 'show-toplevel' "$SKILL")"
assert_ge1 "SKILL.md guards the pin with a non-empty check (cd \"\" returns 0)" \
  "$(grep -cF -- '[ -n "$R" ]' "$SKILL")"
assert_ge1 "SKILL.md normalises a ./ prefix before the exclusion filters" \
  "$(grep -cF -- "sed 's#^\./##'" "$SKILL")"

echo "reconcile set difference:"
R2="$HERE/fixtures/reconcile"
indexable() { ( cd "$1" && find docs -name '*.md' \
    ! -name '*.context.md' ! -name 'product-backlog.md' ! -name 'doc-index.md' | sort ); }
# The `/^## /q` is the parse boundary, and it is the whole point of this test:
# rows under `## Declined` are 4-column declined rows, not index rows. Without
# the quit, the declined rows below are read as indexed paths and every count
# below is wrong — the exact failure the skill's § "Parse boundary" warns about.
indexed() { ( cd "$1" && sed -n '/^## /q; /^| docs\//p' docs/superpowers/doc-index.md \
    | awk -F'|' '{gsub(/ /,"",$2); print $2}' | sort ); }
missing=$(comm -13 <(indexable "$R2") <(indexed "$R2") | grep -c . )
unindexed=$(comm -23 <(indexable "$R2") <(indexed "$R2") | grep -c . )
assert_eq "one indexed path no longer on disk" 1 "$missing"
assert_eq "one on-disk path not indexed"       1 "$unindexed"
assert_eq "exactly one of each => rename offer is available" \
  "yes" "$( [ "$missing" -eq 1 ] && [ "$unindexed" -eq 1 ] && echo yes || echo no )"
# The declined rows must not have leaked into the index parse. If the boundary
# is missed, indexed() returns the declined paths too and `missing` reads 3.
assert_eq "declined rows are not parsed as index rows" \
  1 "$(indexed "$R2" | grep -c . )"

echo "fingerprint expiry:"
FP_FILE="$R2/docs/README.opencode.md"
IDX="$R2/docs/superpowers/doc-index.md"
if [ ! -f "$FP_FILE" ] || [ ! -f "$IDX" ]; then
  echo "  FAIL: reconcile fixture is missing — fingerprint checks cannot run"; fail=1
else
  # The fingerprint LITERAL as committed in the fixture's ## Declined block.
  # Never recomputed: comparing git hash-object against itself cannot fail and
  # would assert nothing about the feature.
  recorded=$(sed -n '/^## Declined/,$p' "$IDX" \
    | awk -F'|' '$2 ~ /README\.opencode\.md/ && $3 ~ /unindexed/ {gsub(/ /,"",$5); print $5}')
  assert_eq "the fixture records a 40-char fingerprint for the declined unindexed row" \
    40 "${#recorded}"
  assert_eq "unmodified file still matches the recorded fingerprint (offer stays suppressed)" \
    "$recorded" "$(git hash-object "$FP_FILE")"
  # Mutate a COPY. The fixture is committed; an interrupt mid-test must not be
  # able to leave it dirty, so it is never written to in the first place.
  scratch="$(mktemp -d)"
  cp "$FP_FILE" "$scratch/README.opencode.md"
  printf 'edited\n' >> "$scratch/README.opencode.md"
  changed=$(git hash-object "$scratch/README.opencode.md")
  rm -rf "$scratch"
  if [ "$recorded" != "$changed" ]; then
    echo "  ok: edited content no longer matches the recorded fingerprint (offer goes live again)"
  else
    echo "  FAIL: edited content still matches the recorded fingerprint"; fail=1
  fi
fi

exit $fail
```

```bash
chmod +x tests/backlog/run-fixture-tests.sh
```

- [x] **Step 3: Run it to verify it fails on the missing reconcile fixture**

Run: `./tests/backlog/run-fixture-tests.sh`

Expected, precisely — the fixture directory does not exist yet, so:

- both inbound assertions `ok:`;
- all six invocation-invariance checks `ok:` — the cwd line, the `./`-prefix line, the
  absolute-root characterisation, and the three `SKILL.md` pin assertions. These depend only on the inbound fixture (built in Step 1) and on
  `skills/backlog/SKILL.md` (shipped in Task 2), so they pass from the first run; they are a
  regression guard, not part of this step's red state;
- **four** reconcile `FAIL:` lines — "one indexed path no longer on disk" (expected 1, got 0), "one
  on-disk path not indexed" (expected 1, got 0), "exactly one of each => rename offer is available"
  (expected yes, got no), and "declined rows are not parsed as index rows" (expected 1, got 0);
- **one** fingerprint `FAIL:` line — "reconcile fixture is missing — fingerprint checks cannot run";
- exit status 1.

That last guard exists because without it the fingerprint comparison passes **vacuously** on a
missing fixture: `git hash-object` on a nonexistent path yields the empty string, and the recorded
literal parsed out of a nonexistent index file is also empty, so `"" = ""` reports `ok:` for a check
that never ran. `stderr` noise from the failed `cd` and `git hash-object` is expected here.

- [x] **Step 4: Build the reconcile fixture**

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
| docs/README.opencode.md | unindexed | 2026-07-27 | 40c60a3c3404b9e1e16bcfe60a89b75a497263eb |
| docs/superpowers/never.md | missing | 2026-07-27 | |
EOF
cd -
```

Verify the recorded fingerprint literal is right before moving on — if the heredoc above is edited
even by a trailing space, the hash changes and the fingerprint assertions fail for the wrong reason:

```bash
git hash-object tests/backlog/fixtures/reconcile/docs/README.opencode.md
```
Expected: `40c60a3c3404b9e1e16bcfe60a89b75a497263eb`, matching the fixture's declined row. If it does
not match, **update the literal in the fixture to the printed value** — do not change the assertion
to recompute it, which is what made the original check vacuous.

`gone.md` is indexed but absent → one `missing`. `README.opencode.md` is present but unindexed →
one `unindexed`. Exactly one of each, so the rename offer must be available.

**Two declined rows, of two different kinds, on purpose.** The `unindexed` row is the only kind that
carries a fingerprint (it is the only kind whose path still names a file), so it is the only row that
can exercise the expiry rule at all. The `missing` row is there to keep the parse boundary honest:
both must stay out of the index parse, or `missing` computes as 2, `unindexed` as 0, and the
"declined rows are not parsed as index rows" assertion reads 3.

Note that `README.opencode.md` is simultaneously on disk, unindexed, **and** declined. That is the
real steady state after a user says no once — the reconcile set difference still reports it as
unindexed, and it is the fingerprint check, not the set difference, that suppresses the re-offer.

- [x] **Step 5: Run it to verify it passes**

Run: `./tests/backlog/run-fixture-tests.sh`
Expected: every line `ok:`, exit status 0.

- [x] **Step 6: Commit**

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

- [x] **Step 1: Extend the harness with output-content assertions**

`tests/skill-triggering/run-test.sh` already extracts assistant text with `jq` for display. Add
three optional arguments after `max-turns` — two assertion patterns and a working directory — and
use that same extraction to assert. All three default to the script's current behaviour.

Change the usage block and argument parsing at the top to:

```bash
SKILL_NAME="$1"
PROMPT_FILE="$2"
MAX_TURNS="${3:-3}"
EXPECT_PATTERN="${4:-}"    # optional: assistant output MUST match this ERE
FORBID_PATTERN="${5:-}"    # optional: assistant output must NOT match this ERE
WORK_DIR="${6:-}"          # optional: run the session here (default: the output dir)

if [ -z "$SKILL_NAME" ] || [ -z "$PROMPT_FILE" ]; then
    echo "Usage: $0 <skill-name> <prompt-file> [max-turns] [expect-ere] [forbid-ere] [work-dir]"
    echo "Example: $0 backlog ./prompts/query.txt 3 'PB-[0-9]{4}' '' \"\$(git rev-parse --show-toplevel)\""
    exit 1
fi
```

And change the `cd "$OUTPUT_DIR"` on the line before the `claude` invocation to:

```bash
cd "${WORK_DIR:-$OUTPUT_DIR}"
```

**Why this argument is required and not a nicety.** As it stands the harness `cd`s into
`/tmp/superpowers-tests/<ts>/skill-triggering/<skill>/`, a directory containing nothing but
`prompt.txt`. A session run there has no `product-backlog.md`, no `doc-index.md` and no spec, so:

- the positive assertion `'PB-[0-9]{4}'` **can never match** — there is no backlog to print ids from;
- `spec-to-plan-chain.txt` names a spec path the session cannot read, so its `'supersede'` forbid
  assertion passes **vacuously**, asserting nothing at all.

Defaulting `WORK_DIR` to empty preserves the existing behaviour exactly, so every current caller of
`run-test.sh` is unaffected. `PROMPT_FILE` is read before the `cd`, so relative prompt paths keep
working from wherever you invoke the script. `LOG_FILE` is an absolute path under `OUTPUT_DIR` and
is likewise unaffected.

**The session gets `--dangerously-skip-permissions` and now runs in your repo.** These tests read
the backlog and the index; a `/backlog` session can also *write* them if a browse conversation
concludes in an action. Run them on the feature worktree with a clean `git status`, and check
`git status` afterwards.

Then, immediately before the final `if [ "$TRIGGERED" = "true" ]` block, add:

```bash
# Content assertions over the assistant's actual output, not just the tool-use stream.
CONTENT_OK=true
if [ -n "$EXPECT_PATTERN" ] || [ -n "$FORBID_PATTERN" ]; then
    # `|| true` is load-bearing: the script runs under `set -e`, the log holds
    # stderr interleaved with the stream-json, and one grep-matched non-JSON
    # line makes jq exit non-zero — which would kill the script mid-run with no
    # verdict, indistinguishable from a real assertion failure. The pre-existing
    # extraction below the results header is guarded the same way, with `|| echo`.
    ASSISTANT_TEXT=$(grep '"type":"assistant"' "$LOG_FILE" \
        | jq -r '.message.content[]? | select(.type=="text") | .text' 2>/dev/null || true)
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

- [x] **Step 2: Verify the extension is backward-compatible**

Run: `./tests/skill-triggering/run-test.sh writing-plans ./tests/skill-triggering/prompts/writing-plans.txt`
Expected: behaves exactly as before — no `=== Content assertions ===` block, since both new arguments are empty. **This costs one live session.**

- [x] **Step 3: Write the live-test prompts**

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

- [x] **Step 4: Write the live-test README with the exact commands**

Create `tests/backlog/live/README.md`:

````markdown
# Live-session tests for the backlog feature

**These spend real money.** Each invocation runs a headless Claude session. Run them deliberately,
not in a loop.

They exist because the things they check are host judgement, not pure functions of file content:
relevance banding, "stays silent" behaviour, and whether a prompt fires at all. The mechanical
checks live in `../run-fixture-tests.sh` and are free.

## Run them from this directory, against the repo root

Every command below passes `$ROOT` as the harness's sixth argument — the working directory the
headless session runs in. **Without it the session runs in an empty temp directory** containing only
`prompt.txt`: there is no backlog to print ids from and no spec to read, so the positive assertions
cannot match and the negative ones pass vacuously. Set it once:

```bash
ROOT="$(git rev-parse --show-toplevel)"
```

The session runs with `--dangerously-skip-permissions` in that directory. Start from a clean
`git status` and check it again afterwards.

## The positive claims

```bash
# /backlog reaches the skill and prints PB ids
../../skill-triggering/run-test.sh backlog ./prompts/query.txt 3 'PB-[0-9]{4}' '' "$ROOT"
```

## The negative assertions — these matter most

The failure mode that kills this feature is noise: a supersession prompt on every plan, or three
documents surfaced for every topic. The tests worth writing are the silences.

```bash
# Zero-match query prints the honest one-liner and NOT a padded list
../../skill-triggering/run-test.sh backlog ./prompts/zero-match.txt 3 \
  'nothing in the backlog or index touches' 'PB-[0-9]{4}' "$ROOT"

# No supersession prompt on the spec -> plan chain
../../skill-triggering/run-test.sh writing-plans ./prompts/spec-to-plan-chain.txt 6 \
  '' 'supersede' "$ROOT"
```

A forbid-only assertion is only meaningful if the session could have produced the forbidden string.
For the spec → plan test that means the spec must be readable — which is exactly what `$ROOT` buys.
If you ever see that test pass in under a few turns with no file reads in the log, it did not run.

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

Assert these with a scratch repo plus the `expect` / `forbid` arguments
`../../skill-triggering/run-test.sh` takes as its 4th and 5th positional arguments — the
warning-count claims in particular are output-content assertions, which is precisely what that
extension exists for.
````

- [x] **Step 5: Run the two cheapest negative assertions**

From `tests/backlog/live/`, set `ROOT="$(git rev-parse --show-toplevel)"` and run the two commands
in the README's "negative assertions" section — **with the `"$ROOT"` argument**. Expected: both exit
0. **This costs two live sessions**, and both are meaningful only because the session now runs in a
tree that has a backlog and the spec in it. Check `git status` afterwards.

If the zero-match test fails by printing PB ids, the relevance floor is not being honoured — that is
a real defect in `skills/backlog/SKILL.md` § "Ranking", not a test problem.

- [x] **Step 6: Commit**

```bash
git add tests/skill-triggering/run-test.sh tests/backlog/live/
git commit -m "test(backlog): output-content assertions and live negative tests"
```

---

## Final verification

- [x] **Run the free checks**

```bash
./tests/backlog/check-config-rows.sh
./tests/backlog/run-fixture-tests.sh
```
Expected: both exit 0.

- [x] **Confirm no placeholders shipped**

```bash
grep -rnE 'TODO|TBD|FIXME' skills/backlog/ commands/backlog.md || echo "clean"
```
Expected: `clean`.

- [x] **Confirm the three widening sites all landed**

```bash
grep -o 'set in run state by run-start topic surfacing' skills/brainstorming/SKILL.md | wc -l
```
Expected: exactly `3`. **Use `grep -o | wc -l`, not `grep -c`.** Two of the three sites — the step
10 context-file guard and the step 10 close-out flip — are on the same physical line, so `grep -c`
counts lines and reads `2` on a fully correct file.

- [x] **Confirm nothing was created that should not have been**

```bash
test -f docs/superpowers/doc-index.md && echo "ERROR: index was scaffolded" || echo "ok: no index scaffolded"

# The two real prohibitions, asserted directly rather than via a whole-file diff.
extract() { git show "$1:docs/superpowers/product-backlog.md" | awk '/^## PB-0004/{f=1} f&&/^$/{exit} f'; }
diff <(extract "$IMPL_START") <(extract HEAD) >/dev/null \
  && echo "ok: PB-0004 not re-written" || echo "ERROR: PB-0004 modified"
n=$(git diff "$IMPL_START"..HEAD -- docs/superpowers/product-backlog.md | grep -c '^+- observed:')
[ "$n" = 0 ] && echo "ok: no observed: backfill" || echo "ERROR: $n observed: lines backfilled"
```
Expected: three `ok:` lines. Set `IMPL_START` to the commit this implementation began at.

**Amended 2026-08-03 — the original check failed on correct work.** It diffed
`product-backlog.md` against `git merge-base main HEAD` and expected **no diff at all**, on the
stated grounds that "the spec, the idea doc and the PB-0004 close-out are below the merge base".
They are not. The PB-0004 close-out and the spec-gate advisor entries were committed **on this
branch, above the merge base**, so the check reported a diff on a correctly-executed plan — and
would keep doing so no matter what the implementation did. A whole-file diff also cannot survive a
legitimate `/product-advisor` run, which appends entries and writes `decision:` lines through its
own designed path and is not part of this implementation at all.

The two things actually forbidden (§ "What this plan does NOT create") are narrower than "the file
is untouched": no `observed:` backfill, and no second write to the already-`done` PB-0004. Both are
now asserted directly. **Do not grep for the bare string `PB-0004` in the diff** — later entries
cite it in their prose, so that reports a false positive; compare the extracted entry body instead.

- [x] **Review the full diff**

```bash
git diff --stat "$(git merge-base main HEAD)"
```
Expected: the twelve entries in the File Structure table and nothing else — the test files are
among those twelve. Commits made before this plan started (the spec, the idea doc, the PB-0004
close-out) are below the merge base and correctly absent.

## Work branch

`feat/backlog-browsing-and-doc-index`, with its worktree at
`.worktrees/feat/backlog-browsing-and-doc-index`.
