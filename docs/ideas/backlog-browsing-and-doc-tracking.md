# Transfer prompt — `/backlog` browsing + whole-document tracking

*(Paste into a fresh chat in `/Users/james/spandapowers`. Start with `/spandapowers:brainstorming`.)*

---

I want to brainstorm a `/backlog` command for spandapowers. **The evidence below was measured
on 2026-07-27 against real repos. Treat it as established; do not re-derive it.**

## Decisions already made — do not relitigate these

1. **`/backlog` is its own command**, not a third mode of `/product-advisor`. Putting a free,
   read-only browse behind a command whose every other mode spends money and forces decisions
   is a large part of why nobody browses.
2. **It surfaces both** product-backlog items (`PB-NNNN`) **and whole documents**, in one
   place. Two nouns, one command. A separate `/docs` command is not wanted.
3. **Storage stays markdown-in-repo.** Linear was considered and deferred — I am not using it
   yet, though I might. Do not design a storage abstraction for it. The file being canonical
   is what lets subagents `Read` a path with no auth, no network, inside a worktree, and in
   headless/cron runs where an interactively-authenticated MCP may be absent; it is also what
   makes the backlog diff in PRs. If Linear is adopted later, the migration is a **one-way
   projection** — a standalone script that reads `product-backlog.md` and pushes to Linear —
   which needs no forethought and no change to spandapowers. Build for the file, plainly.

   The one genuine advantage Linear would have is **cross-repo**: I have four repos with four
   separate backlogs and no view across them. `/backlog` does not solve that unless it learns
   to read sibling repos, which is worth considering as scope but is not a reason to move
   storage.

Everything else below is open.

## The root cause

The product backlog resurfaces because something *pulls* it: `brainstorming`'s run-start
precondition reads `docs/superpowers/product-backlog.md` for `promoted-now` items, and the
spec/plan gates drive decisions over eligible entries.

**Two things have no such pull:**

1. **The backlog itself, outside a gate.** Every existing path into it forces decisions.
   There is no way to just *look*.
2. **Whole documents.** Handoffs, spikes, research notes, idea docs. Nothing indexes them,
   nothing resurfaces them, nothing records when one supersedes another.

## What already exists — do not re-propose these

Read `skills/product-advisor/SKILL.md` and `commands/product-advisor.md` before designing.

- `/product-advisor` — deep pass over `docs/` + codebase → print-only digest → logs ideas as
  `status: open` → **two-pass triage sweep** → self-commits.
- `/product-advisor triage` — `triage_only=true`; skips the deep pass, enters directly at the
  sweep.
- The sweep's two passes: (1) triage all `undecided` open items, (2) optionally revisit
  `kept-open` / still-open `promoted` items. Batched ≤4 per `AskUserQuestion`, unbounded.
- Backlog schema: `status: open|done|wontfix`, `decision: undecided|kept-open|promoted|promoted-now · <date>`,
  `summary` (the de-dup key, verbatim), `origin`, `value`, `suggestion`, `resolution`.
- Lifecycle and transitions: `docs/superpowers/specs/2026-07-24-self-actuating-backlog-design.md`.

## Part 1 — `/backlog`, a browse-and-discuss command

**The gap:** triage is *decision-forcing*. It walks you through `AskUserQuestion` over every
undecided item. That is the right tool when you intend to rule on things and the wrong one
when you want to read, search, or argue about what is already there. Today, opening the
backlog to answer "what have we said about clustering?" means either grepping a 916-line file
by hand or committing to a triage sweep.

**The shape I want**, modelled on `/config`, which is the existing precedent for a useful
zero-dispatch command:

- **No subagent dispatch.** Like `/config`, this should be pure read + print + conversation,
  cheap enough to be a habit rather than a considered action. Resist any urge to "improve" it
  by dispatching an agent.
- **Read-only by default.** Browsing must never mutate `decision:` or `status:`. If a
  discussion concludes in a real decision, it should be possible to apply it — but that is an
  explicit action, not a side effect of looking.
- **Conversational after the print.** The command opens the backlog *into the chat* so it can
  be discussed: "why is PB-0009 still open?", "what overlaps with PB-0023?", "show me
  everything touching the scout".
- Plausible arguments to work out: bare (summary view), `PB-0027` (one item in full),
  a free-text filter, `--status`/`--decision` filters. Do not over-specify; pick what earns
  its place.
- **It must span both nouns.** A free-text query like `/backlog clustering` should return the
  matching `PB-NNNN` items *and* the matching documents, ranked together — not two lists
  stapled end to end. Working out what "ranked together" means across two very different
  record shapes is the interesting part of this design.

## Part 2 — whole-document tracking

**Measured on 2026-07-27**, four of my repos:

| repo | `.md` under `docs/` |
|---|---|
| listentothese2 | 54 |
| SteadyShip2 | 32 |
| spotify_history_tools | 19 |
| albumbrainz | 9 |

In `listentothese2` alone, **16 documents have zero inbound references from any other doc** —
including `ROADMAP.md` and 12 of the plans under `docs/superpowers/plans/`.

### The worked example that justifies this

On 2026-07-27 I spent a long session with Claude brainstorming audio-DSP grounding for the
ltt3 recommender. It:

- asked "where would the audio come from?" three times and treated it as the open blocking
  question;
- measured ffmpeg DSP throughput at ~1.1 s/track;
- rented a RunPod GPU and spent **$3.85** empirically evaluating MOSS-Music, concluding "skip it";
- recommended Essentia with a vague "check the licence".

`docs/ideas/listener-audio-grounding.md`, written **before** that session and opening with the
line *"Research is already done — do not redo it"*, already contained:

- **Deezer previews: 98% coverage measured on the real 498-track history**, no auth, CORS `*`,
  185/min — the answer to the blocking question;
- **ffmpeg full graph at 1.11–1.28 s/track** — the same number;
- **"MOSS-Music-8B … Skip it,"** with a stronger argument (by MOSS's own README benchmark,
  Gemini-3.1-Pro beats it on instrumentation, production and scene; MOSS's lead is structure
  and lyrics, both irrelevant to headphone matching);
- **`essentia.js` is AGPL-3.0 with CC BY-NC-SA non-commercial pretrained models**;
- a **legal posture** — fetch → analyse in memory → persist only derived numeric features,
  never audio bytes — that the session never raised at all.

The session did produce genuinely new work (a between/within variance analysis the older doc's
n=5 table could not have revealed, AutoEq coverage measured against the live catalog at 85%,
and an empirical rather than benchmark-based MOSS refutation). But a meaningful fraction was
rediscovery, and the Deezer finding would have reframed the entire session had it surfaced.

**Note the irony to design against:** `docs/ideas/*.md` in that repo are *already written as
transfer prompts* — "paste into a fresh chat". The mechanism was invented by hand. Nothing
fires it.

### The design constraint that matters most

**An index of 114 documents is noise, not a feature.** Printing a list at brainstorm start
would be ignored within a week. The value is entirely in *topic-matched surfacing*: at
brainstorm start, match the stated topic against the index and surface the two or three docs
that bear on it — the same shape as the existing `promoted-now` launch check, keyed on topic
rather than status.

Sketch to argue with, not to implement as given:

- `docs/superpowers/doc-index.md` — one line per doc: path, `status` (`live` /
  `superseded-by: <path>` / `done`), topic keywords, one-line hook. Same discipline as the
  `MEMORY.md` index: one line, never content.
- Appended when a doc is created; a `superseded-by` edge recorded when one replaces another.
  Without supersession this becomes another 114-line pile.
- Surfaced at `brainstorming`'s run-start precondition, beside the backlog check.
- Probably a `document-advisor` sibling to `product-advisor` — but consider whether
  `product-advisor`'s existing deep pass over the whole `docs/` tree should simply also
  maintain the index, since it is already reading every file.

## Questions I have not resolved

1. Who writes an index entry — the skill that creates the doc, or a sweep that notices new
   files? A sweep is more robust to docs created outside spandapowers (my handoffs are
   hand-written and would otherwise never be indexed).
2. How is topic-matching done without a dispatch? Keyword overlap is cheap and dumb; an agent
   is accurate and costs money. `/config`'s zero-dispatch discipline is the tension, and it
   binds hardest here because `/backlog` is meant to be a habit.
3. Does the doc index belong in the backlog file, beside it, or somewhere else entirely?
   `/backlog` spanning both nouns is an argument for one file; their record shapes are very
   different, which is an argument against.
4. Does `/backlog` own the doc index's *maintenance*, or only its *reading*? Reading-only
   keeps it zero-dispatch and read-only, but then something else has to keep the index honest
   — probably `product-advisor`'s deep pass, which already walks the whole `docs/` tree.
5. Should surfacing at `brainstorming`'s run-start cover documents only, or documents **and**
   topic-matched backlog items? The existing check is status-driven (`promoted-now`); topic
   matching would be a genuine extension of it, not a parallel mechanism.

## Constraints

- **Never Fable.** Opus or Sonnet only; there is a PreToolUse hook enforcing it.
- Config lives in `config/spandapowers.md`, resolved user > project > shipped. Any new pass
  needs a `*.stages` row and must honour the literal `none` to disable.
- `git push` needs my explicit say-so.
- Follow `skills/writing-skills` for any new skill; commands are thin and delegate to skills
  (see `commands/product-advisor.md` — the command invokes, the skill does everything).
