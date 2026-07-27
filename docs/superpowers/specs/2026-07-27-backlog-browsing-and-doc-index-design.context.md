# Context — `/backlog` browsing and whole-document tracking

Predecessor context for the burndown review of
`2026-07-27-backlog-browsing-and-doc-index-design.md`.

## Original request

The user invoked `spandapowers:brainstorming` with the argument "find the backlog handoff doc".
The doc was `docs/ideas/backlog-browsing-and-doc-tracking.md` — a transfer prompt written on
2026-07-27 and explicitly instructing that a brainstorm start from it. The request was therefore:
locate that handoff and brainstorm the feature it describes.

The handoff carries measured evidence marked "treat as established; do not re-derive": four repos
with 54 / 32 / 19 / 9 markdown files under `docs/`; 16 documents in one repo with zero inbound
references; and a worked example in which a session spent $3.85 of rented GPU rediscovering
findings an existing, unsurfaced idea doc already held.

Mid-run the user added two requirements not present in the handoff:

1. Topic-matched surfacing must also fire at brainstorm start, not only via the command.
2. Bare `/backlog` presents items in descending importance.

And one process instruction: work in a worktree.

## Decisions locked before the brainstorm (from the handoff, not relitigated)

- `/backlog` is its own command, not a third `/product-advisor` mode.
- It spans both `PB-NNNN` items and whole documents in one place. No separate `/docs` command.
- Storage stays markdown-in-repo. Linear was considered and deferred. **No storage abstraction
  is to be built** — a later Linear adoption is a one-way projection script needing no
  forethought.

## Decisions locked during the brainstorm

Each was put to the user as an explicit choice and answered.

| Decision | Chosen | Notes |
|---|---|---|
| Scope | One spec covering both parts | User rejected decomposition into a sequence. |
| Topic-matching | Host agent, in-context | The recommended option. The handoff's "keyword vs. dispatched agent" framing was rejected as a false binary — `/config` shows zero-dispatch ≠ zero-reasoning. |
| Item importance | Decision bucket, then re-observation count, then age | Adds one persisted field, `observed:`. |
| Index upkeep | Self-register at doc-write time + on-demand reconciliation | Rejected: advisor's deep pass owning it (stale between runs); a host sweep at every run-start (writes on a read path). |
| Index location | Separate file, `docs/superpowers/doc-index.md` | Decided by the assistant with reasoning stated, not put to the user; user did not object. |
| Cross-repo | **Out entirely, no accommodation** | User explicitly rejected the recommended "out but leave a seam" option. No repo column, no path indirection, no config row. |
| Supersession | Asked once at registration (default No) + manual marking | Must not misfire on the spec → plan chain. |
| Bare view | Both nouns; documents ranked by inbound count ascending so orphans surface | User chose this over "PB items only" (recommended) and over a capped tail. |
| Ranking | Relevance-primary, importance tiebreak; one interleaved list with a "why it matched" line | Approach A of three offered; user did not object. |

Two things the assistant added on its own judgment, both flagged to the user:

- A `checked:` field, because the user's bare-view choice would otherwise float the same orphan
  documents to the top of every invocation forever, turning the habit into noise.
- Inbound reference count is **computed at read time, not stored**, because a stored count goes
  stale on every edit of any document.

## Non-goals — explicit

- Cross-repo aggregation. Explicitly rejected *with no seam left for it*, which is stronger than
  ordinary deferral. A reviewer suggesting "just leave a repo column" is contradicting a stated
  user decision.
- Any storage abstraction, Linear adapter, or sync layer.
- A separate `/docs` command.
- Indexing documents outside `docs/`.
- **Any subagent dispatch, in any mode.** The zero-dispatch contract is absolute; `/config`'s
  command body says explicitly not to "improve" such a command by dispatching an agent.
- `--status` / `--decision` filter flags.
- Backfilling `observed:` onto the 16 existing backlog entries.

## Known open items carried into the spec

- **PB-0004 is subsumed**, not deferred. Its summary — "Detect organic brainstorms of open
  backlog items and offer to link them" — is exactly the run-start item-match link offer. It is a
  fold-in candidate at the review gate.
- **No clean test baseline was captured.** `package.json` has no `scripts`, and the suite is
  largely live headless Claude sessions that cost money per run. Recorded in the spec as a
  caveat; a baseline should be captured before implementation.
- The `backlog_surfacing` boolean deviates from the handoff's "any new pass needs a `*.stages`
  row honouring `none`" constraint. The deviation and its reasoning are stated in the spec rather
  than glossed.

## Environment

- Config resolved entirely from the shipped layer; no user or project file exists.
  `reviewer-a=opus`, `reviewer-b=sonnet` (distinct), `burndown.rounds=7`,
  `burndown.stages=spec,plan,impl`, `advisor.stages=spec,plan,impl`.
- Work branch `feat/backlog-browsing-and-doc-index`, worktree at
  `.worktrees/feat/backlog-browsing-and-doc-index`.
- Never Fable: Opus or Sonnet only, enforced by a PreToolUse hook.
