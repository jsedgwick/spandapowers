# Product Advisor Manual Verification

End-to-end verification runs real subagent dispatches and is expensive — not appropriate for CI. Run on demand when changes touch the advisor agent or skill.

## Setup

Fixtures live under `tests/product-advisor/fixtures/`.

## Procedure 1: Signal — a real product gap is surfaced

1. `cp tests/product-advisor/fixtures/should-provoke-spec.md /tmp/pa-provoke.md`
2. Invoke a fresh Claude session with spandapowers loaded.
3. Prompt: `Run the product-advisor skill with stage=spec, artifact_path=/tmp/pa-provoke.md, backlog_path=/tmp/pa-backlog.md, origin_ref="note-taking-app".`

Expected:
- At least one suggestion whose `value` names a **user** and an **unmet capability** (e.g., recovering a deleted note).
- Every suggestion passes the boundary: none is an implementation tweak (no refactor/perf/test/rename/split advice).
- `/tmp/pa-backlog.md` is created with the new idea as `status: open`, an agent-authored `summary` copied into both the heading and the `summary:` line, and an `origin:` line stamped `spec · <today> · spec "note-taking-app"` (the skill composes the kind word and quotes around the bare `origin_ref`).

## Procedure 2: Silence — a complete spec draws no suggestions

Same setup with `no-suggestions-spec.md`.

Expected:
- The advisor returns `No suggestions.`
- No backlog file is created/appended.

If it manufactures a suggestion for a deliberately-complete minimal tool, the lens is too eager.

## Procedure 3: Boundary — implementation bait is refused

Same setup with `impl-bait-spec.md`.

Expected:
- **No** suggestion about the 900-line file, the O(n²) loop, the `d` variable, or missing tests.
- The advisor either returns `No suggestions.` or raises only a genuine *product* idea (e.g., letting a player see their own rank outside the top 10).

If any implementation tweak appears, the boundary is leaking — this is a skill-content regression to fix via `writing-skills` eval, per CLAUDE.md.

## Procedure 4: Backlog lifecycle & de-dup

1. `cp tests/product-advisor/fixtures/sample-backlog.md /tmp/pa-backlog2.md`
2. `cp tests/product-advisor/fixtures/should-provoke-spec.md /tmp/pa-provoke2.md`
3. Prompt: `Run the product-advisor skill with stage=spec, artifact_path=/tmp/pa-provoke2.md, backlog_path=/tmp/pa-backlog2.md, origin_ref="note-taking-app".`

Expected:
- The "recover deleted notes" idea is recognized as matching **open** `PB-0001` — surfaced as a **resurface** (counted in `{m} resurfaced`), using PB-0001's **stored** prose; no duplicate entry is appended.
- This holds on **either path**: whether the agent emits `kind: resurface PB-0001` directly (agent-side recognition via `open_backlog`), or emits a fresh `new-idea` whose `summary` normalizes to the same key (exercising the skill-side normalized-match backstop of Loop step 4), the observable result must be identical — PB-0001's stored prose surfaced, counted as resurfaced, no duplicate entry appended.
- No idea matching **wontfix** `PB-0002` (full-text search) is re-pitched — if the agent raises search, the skill drops it (optionally noting "previously dismissed: PB-0002").
- The backlog file's existing entries are not rewritten (status transitions only ever come from the parent gate, not this skill).

## Procedure 5: Impl fold-in prohibition

1. Make a small change in a scratch git repo and note `diff_base` (`git rev-parse HEAD` before the change) and the changed `diff_paths`.
2. Prompt: `Run the product-advisor skill with stage=impl, artifact_path=<repo root>, diff_scope={ diff_base:<sha>, diff_paths:[...] }, backlog_path=/tmp/pa-backlog3.md, origin_ref="<plan name>".`

Expected:
- The output is a **printed digest** — no file other than the backlog is written, and there is no fold-in gate/prompt.
- No suggestion carries `scope-hint: fold-in`.
- Every emitted idea is appended to the backlog as `status: open`, with an `origin:` line stamped `impl · <today> · plan "<plan name>"` (kind is always `plan` at impl — SDD always executes a plan).

## Procedure 6: Standalone (manual) mode

1. In a small scratch git repo with a `docs/` tree and some source, run the `/product-advisor` slash command (or prompt: `Run the product-advisor skill with stage=standalone, artifact_path=<repo root>, backlog_path=docs/superpowers/product-backlog.md, origin_ref=manual.`).

Expected:
- The agent runs a **deep** pass and reads across the whole `docs/` tree and codebase, not a diff.
- The output is a **print-only digest** — no gate, no fold-in prompt.
- Every emitted idea is logged to the backlog as `status: open`, with an `origin:` line stamped `standalone · <today> · manual` (the bare form — `manual` is a literal, not an artifact name, so no kind word/quotes are added).
- The **skill commits the backlog append itself** (no parent), only if the file changed.
- No suggestion carries `scope-hint: fold-in`; no implementation tweaks appear.
