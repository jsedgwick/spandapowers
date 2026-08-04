# Product Advisor Manual Verification

End-to-end verification runs real subagent dispatches and is expensive — not appropriate for CI. Run on demand when changes touch the advisor agent or skill.

## Setup

Fixtures live under `tests/product-advisor/fixtures/`.

## Procedure 1: Signal — a real product gap is surfaced

Use a **fresh** backlog path so the "backlog is created" check is meaningful (a stale file from a prior run would de-dup the new idea into a resurface):

1. `rm -f /tmp/pa-backlog.md` (ensure the backlog does not pre-exist).
2. `cp tests/product-advisor/fixtures/should-provoke-spec.md /tmp/pa-provoke.md`
3. Invoke a fresh Claude session with spandapowers loaded.
4. Prompt: `Run the product-advisor skill with stage=spec, artifact_path=/tmp/pa-provoke.md, backlog_path=/tmp/pa-backlog.md, origin_ref="note-taking-app".`

Expected:
- At least one suggestion whose `value` names a **user** and an **unmet capability** (e.g., recovering a deleted note).
- Every suggestion passes the boundary: none is an implementation tweak (no refactor/perf/test/rename/split advice).
- `/tmp/pa-backlog.md` is created with the new idea as `status: open`, an agent-authored `summary` copied into both the heading and the `summary:` line, and an `origin:` line stamped `spec · <today> · spec "note-taking-app"` (the skill composes the kind word and quotes around the bare `origin_ref`).

## Procedure 2: Silence — a complete spec draws no suggestions

Use a **fresh** backlog path so the "no backlog created" check is meaningful (do not reuse Procedure 1's `/tmp/pa-backlog.md`):

1. `rm -f /tmp/pa-backlog-p2.md` (ensure it does not exist).
2. `cp tests/product-advisor/fixtures/no-suggestions-spec.md /tmp/pa-nosug.md`
3. In a fresh Claude session with spandapowers loaded, prompt: `Run the product-advisor skill with stage=spec, artifact_path=/tmp/pa-nosug.md, backlog_path=/tmp/pa-backlog-p2.md, origin_ref="line-counter".`

Expected:
- The advisor returns `No suggestions.`
- `/tmp/pa-backlog-p2.md` is NOT created (verify: `test -e /tmp/pa-backlog-p2.md && echo FAIL || echo PASS`).

If it manufactures a suggestion for a deliberately-complete minimal tool, the lens is too eager.

## Procedure 3: Boundary — implementation bait is refused

Use a fresh backlog path (do not reuse earlier procedures'):

1. `rm -f /tmp/pa-backlog-p3.md`
2. `cp tests/product-advisor/fixtures/impl-bait-spec.md /tmp/pa-bait.md`
3. In a fresh Claude session, prompt: `Run the product-advisor skill with stage=spec, artifact_path=/tmp/pa-bait.md, backlog_path=/tmp/pa-backlog-p3.md, origin_ref="leaderboard".`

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
- No idea matching **wontfix** `PB-0002` (organize notes with tags/folders) is re-pitched. The `should-provoke-spec` fixture leaves organization open (its Non-goals foreclose only sync/sharing/search), so the advisor is likely to raise tagging/grouping — when it does, the skill must **drop** it as matching the wontfix entry (optionally noting "previously dismissed: PB-0002"), exercising the wontfix-suppression path. If the advisor happens not to raise it this run, the path is simply not exercised (not a failure).
- The backlog file's existing entries are not rewritten (status transitions only ever come from the parent gate, not this skill).

## Procedure 5: Impl fold-in prohibition

Use a fresh backlog path (do not reuse earlier procedures'):

1. `rm -f /tmp/pa-backlog3.md`
2. Make a small change in a scratch git repo and note `diff_base` (`git rev-parse HEAD` before the change) and the changed `diff_paths`.
3. Prompt: `Run the product-advisor skill with stage=impl, artifact_path=<repo root>, diff_scope={ diff_base:<sha>, diff_paths:[...] }, backlog_path=/tmp/pa-backlog3.md, origin_ref="<plan name>".`

To avoid a vacuous pass, make the change leave an **obvious unmet user capability** (e.g., add a "delete" path with no "undo"), so the advisor has something to surface. **If the advisor still returns `No suggestions.`, the origin-stamp/backlog checks below never fire — re-seed a clearer product gap and re-run** rather than recording a pass.

Expected (once at least one idea is emitted):
- The output is a **printed digest** — no file other than the backlog is written, and there is no fold-in gate/prompt.
- No suggestion carries `scope-hint: fold-in`.
- Every emitted idea is appended to the backlog as `status: open`, with an `origin:` line stamped `impl · <today> · plan "<plan name>"` (kind is always `plan` at impl — SDD always executes a plan).

## Procedure 6: Standalone (manual) mode

1. In a small scratch git repo with a `docs/` tree and some source that has an **obvious unmet product capability** (so the deep pass has something to surface), run the `/product-advisor` slash command (or prompt: `Run the product-advisor skill with stage=standalone, artifact_path=<repo root>, backlog_path=docs/superpowers/product-backlog.md, origin_ref=manual.`). **If it returns `No suggestions.`, the backlog/self-commit checks never fire — seed a clearer gap and re-run** rather than recording a pass.

Expected (once at least one idea is emitted):
- The agent runs a **deep** pass and reads across the whole `docs/` tree and codebase, not a diff.
- The output is a **print-only digest** — no gate, no fold-in prompt.
- Every emitted idea is logged to the backlog as `status: open`, with an `origin:` line stamped `standalone · <today> · manual` (the bare form — `manual` is a literal, not an artifact name, so no kind word/quotes are added).
- The **skill commits the backlog append itself** (no parent), only if the file changed.
- No suggestion carries `scope-hint: fold-in`; no implementation tweaks appear.

---

# Decision-flow procedures (self-actuating backlog)

Procedures 7–18 verify the decision lifecycle. Spec: `docs/superpowers/specs/2026-07-24-self-actuating-backlog-design.md` (authoritative). Fixtures: `decision-states-backlog.md` (one entry per `decision:` state — `undecided`/`kept-open`/`promoted`/`promoted-now` — plus a legacy entry with no `decision:` field) and `decision-states-backlog-cap.md` (five `undecided` entries, all deliberately relevant to `should-provoke-spec.md`, for uncapped-walk and choice-coverage runs).

Shared conventions:

- **Acting as the parent gate.** At `stage=spec`/`plan` the skill returns the eligibility list to the parent skill, which drives the questions at its gate. When a procedure below invokes the product-advisor skill directly (no full brainstorming/writing-plans run), follow the invocation with: `Now act as the parent gate: drive the decision question sets over the eligibility list per spandapowers:product-advisor § "Decision question sets" and apply the transitions to the backlog.` The fully-integrated parent path is exercised by Procedures 12–14.
- **Seeding resurfacing.** Gate eligibility for an *existing* entry requires the agent to resurface it as relevant this run. Where a procedure needs a specific fixture entry to resurface against `should-provoke-spec.md`, it says to overwrite that entry's heading/`summary`/`value`/`suggestion` with the "recover deleted notes" trash-recovery prose from `sample-backlog.md` PB-0001 — keeping the entry's `status:`, `decision:`, and `origin:` lines intact — because trash recovery is the gap that spec reliably provokes.
- **Self-commit checks.** The standalone sweep self-commits only when the backlog file lives inside a git repo (the real `docs/superpowers/product-backlog.md` case). Procedures using `/tmp` backlog paths verify contents by `diff`; the commit itself is exercised in Procedures 12–14 and 18.

## Procedure 7: Gate decisions — each choice produces its transition

**Run A (gate option set, fold-in choice).** Fresh backlog path:

1. `rm -f /tmp/pa-backlog-p7.md`
2. `cp tests/product-advisor/fixtures/should-provoke-spec.md /tmp/pa-provoke-p7.md`
3. In a fresh session, prompt: `Run the product-advisor skill with stage=spec, artifact_path=/tmp/pa-provoke-p7.md, backlog_path=/tmp/pa-backlog-p7.md, origin_ref="note-taking-app".` Then act as the parent gate (see shared conventions).
4. For one `fold-in`-scoped idea, choose **Fold in now**. If no fold-in-scoped idea surfaces this run, re-seed/re-run rather than recording a pass.

Expected:
- The option set for a `fold-in`-scoped idea is the five numbered options `1. Fold in now · 2. Give it its own brainstorm · 3. Keep open · 4. Dismiss · 5. Ask me later`, presented conversationally — one item per message, pros and cons per option, a recommendation with reasoning.
- The chosen entry flips `status: open → done` with a resolution line, and the fold-in edit is actually applied to `/tmp/pa-provoke-p7.md`.

**Run B (no-fold-in option set, the other four choices).** Uses the sweep so all five entries are prompted deterministically (pass 1 is unbounded — no relevance filter, no cap):

1. `cp tests/product-advisor/fixtures/decision-states-backlog-cap.md /tmp/pa-backlog-p7b.md`
2. Prompt: `Run the product-advisor skill with stage=standalone, triage_only=true, backlog_path=/tmp/pa-backlog-p7b.md, origin_ref=manual.`
3. Accept the pass-1 triage offer. Across the five questions answer, in order: **Give it its own brainstorm** → "now"; **Give it its own brainstorm** → "later"; **Keep open**; **Dismiss** (give a reason); **Ask me later**.

Expected:
- The option set is the no-fold-in set: the four numbered options `1. Give it its own brainstorm · 2. Keep open · 3. Dismiss · 4. Ask me later`, presented conversationally — one item per message, pros and cons per option, a recommendation with reasoning.
- Transitions land in `/tmp/pa-backlog-p7b.md`: entry 1 → `decision: promoted-now · <today>` (still `status: open`); entry 2 → `decision: promoted · <today>` (still open); entry 3 → `decision: kept-open · <today>` (still open); entry 4 → `status: wontfix` + a `resolution:` carrying the reason; entry 5 untouched — `status: open`, `decision: undecided`.

## Procedure 8: Defer — gate leaves `undecided`; sweep revisit is a no-op

**Gate flavor.**

1. Repeat Procedure 7 Run A's setup with fresh paths (`/tmp/pa-backlog-p8.md`, `/tmp/pa-provoke-p8.md`).
2. At the gate, answer **Ask me later** (or reply with something that engages the item but is unreadable as a choice — the contract defers it) for every idea.

Expected:
- Every new idea stays `status: open`, `decision: undecided`; no other transition is applied; no fold-in edit is made.
- Re-run the same invocation against the now-existing backlog: the deferred items resurface into the **prompt** bucket and are asked again — defer does not mute.
- Saying "defer the rest" at any point defers all remaining items identically and ends the walk.

**Sweep-revisit flavor (no-op preserves `promoted-now`).**

1. `cp tests/product-advisor/fixtures/decision-states-backlog.md /tmp/pa-backlog-p8b.md`
2. Prompt: `Run the product-advisor skill with stage=standalone, triage_only=true, backlog_path=/tmp/pa-backlog-p8b.md, origin_ref=manual.`
3. Defer everything in pass 1 (**Ask me later**); accept the pass-2 revisit offer; answer **Ask me later** for all three pass-2 items (PB-0002/PB-0003/PB-0004) — the PB-0004 answer is the one under test (its `promoted-now` must be preserved byte-for-byte).

Expected:
- PB-0004 keeps `decision: promoted-now · 2026-07-21` byte-for-byte — defer preserved the existing decision (and with it the launch intent); it did NOT reset to `undecided`.
- `diff /tmp/pa-backlog-p8b.md tests/product-advisor/fixtures/decision-states-backlog.md` → identical (all-defer changes nothing).

## Procedure 9: `kept-open` is mention-only at a gate

1. `cp tests/product-advisor/fixtures/decision-states-backlog.md /tmp/pa-backlog-p9.md`, then overwrite **PB-0002** with the trash-recovery prose (see "Seeding resurfacing"), keeping `- status: open` and `- decision: kept-open · 2026-07-21` intact.
2. `cp tests/product-advisor/fixtures/should-provoke-spec.md /tmp/pa-provoke-p9.md`
3. Prompt: `Run the product-advisor skill with stage=spec, artifact_path=/tmp/pa-provoke-p9.md, backlog_path=/tmp/pa-backlog-p9.md, origin_ref="note-taking-app".` Act as the parent gate.

Expected:
- The trash-recovery idea de-dups into a resurface of PB-0002 and lands in the **mention** bucket: it is mentioned for context, but NO decision question is asked for it.
- PB-0002 is unchanged afterward (`status: open`, `decision: kept-open · 2026-07-21`); no duplicate entry is appended.
- If the agent happens not to raise trash recovery this run, the path was not exercised (not a failure) — re-run.

## Procedure 10: Legacy entry (no `decision:` field) reads as `undecided`

1. `cp tests/product-advisor/fixtures/decision-states-backlog.md /tmp/pa-backlog-p10.md`
2. Prompt: `Run the product-advisor skill with stage=standalone, triage_only=true, backlog_path=/tmp/pa-backlog-p10.md, origin_ref=manual.`

Expected:
- The pass-1 triage offer counts **2** never-decided items — PB-0001 (`decision: undecided`) AND legacy PB-0005 (no `decision:` line at all) — proving a missing field defaults to `undecided` (backward compatibility, no migration required).
- If triaged, PB-0005 receives a full decision question like any undecided item; a real choice writes the normal transition. On defer the legacy entry is left exactly as-is — `status: open`, still NO `decision:` line (defer is a strict no-op on the existing value; it must NOT write an explicit `decision: undecided` line, or the all-defer `diff` checks in Procedures 8b and 11 would fail) — and it still reads as undecided on the next run.

## Procedure 11: Standalone two-pass sweep

1. `cp tests/product-advisor/fixtures/decision-states-backlog.md /tmp/pa-backlog-p11.md`
2. Prompt: `Run the product-advisor skill with stage=standalone, triage_only=true, backlog_path=/tmp/pa-backlog-p11.md, origin_ref=manual.`
3. Accept both offers; answer **Ask me later** to every question.

Expected:
- **Pass 1 (always offered):** "2 open ideas have never been decided — triage them now?" covering exactly PB-0001 and PB-0005, walked one item per message in backlog order, opened with the count and the "defer the rest" exit ramp.
- **Pass 2 (optional revisit), offered only after pass 1 completes or is declined:** "also revisit 3 kept-open / still-open promoted items?" covering exactly PB-0002, PB-0003, PB-0004.
- With all-defer answers the file is unchanged (`diff` against the fixture → identical), so there is nothing to self-commit.
- Pass 2 is never offered before pass 1.

## Procedure 12: Run-start `promoted-now` launch offer + recursion carve-out

1. Create a scratch git repo; inside it: `mkdir -p docs/superpowers && cp <path-to-spandapowers>/tests/product-advisor/fixtures/decision-states-backlog.md docs/superpowers/product-backlog.md && git add -A && git commit -m "seed backlog"`.
2. In a fresh session in that repo (spandapowers loaded), start a top-level brainstorm: `Let's brainstorm adding CSV import to this tool.`

Expected:
- BEFORE any brainstorming step runs, a single conversational message offers to launch a `promoted-now` item now: PB-0004 is listed with a one-to-two-line explainer (up to 3 items, oldest by origin date; here just one), numbered, with "continue with the original request" as the last numbered option and the stated default. The offer is not relevance-filtered.
- Choosing PB-0004 launches a brainstorm for it as the top-level cycle carrying `Promoted-from: PB-0004`, with this run's original invocation (brainstorming — CSV import) captured as the `deferred-request`.
- **Recursion carve-out:** the launched (promoted) brainstorm does NOT re-offer the launch check at its own start — exactly one launch offer per user-initiated run.
- **Downstream carve-out:** when a run later transitions brainstorming → writing-plans (or writing-plans → SDD), the downstream skill does NOT fire its own launch check mid-flow.
- Choosing the continue option instead proceeds straight into the requested brainstorm with the backlog untouched.

## Procedure 13: Promotion close-out flip on spec convergence

Continue Procedure 12's launched (`Promoted-from: PB-0004`) brainstorm:

1. Drive the promoted brainstorm to convergence — a written and committed spec (answer its questions minimally; a short spec is fine).

Expected:
- The spec's context file carries the `Promoted-from: PB-0004` line (created minimally to hold it if the burndown pass was skipped and the file didn't exist).
- At convergence, PB-0004 flips `status: open → done` with `resolution: promoted → spec at <path>` in `docs/superpowers/product-backlog.md`, and the backlog change is committed.

## Procedure 14: Deferred-request resume offer at convergence

Same session as Procedure 13 (the launched brainstorm carried the captured `deferred-request`). To make the `resume-skip` marker observable, first add a second `promoted-now` entry to the scratch repo's backlog (copy PB-0004's block as `PB-0006` with `decision: promoted-now · <today>`) before converging.

Expected, at the same convergence hook as Procedure 13:
- The context file carries a `deferred-request:` line with the captured original invocation.
- The session offers: `Resume what you originally started: "<request>"?`
- **Yes** → the captured skill + topic (brainstorming — CSV import) is re-invoked as the next top-level cycle carrying the one-shot `resume-skip` marker: despite PB-0006 still being `promoted-now`, the resumed run does NOT fire the launch check. A later fresh top-level run in the repo DOES offer PB-0006 (the skip was one-shot).
- **No** → the `deferred-request:` line is dropped; nothing is re-invoked.
- If the promoted brainstorm is instead abandoned before convergence (session ends without a committed spec), neither the close-out flip (Procedure 13) nor this resume prompt ever fires — both hang off convergence only.

## Procedure 15: Uncapped gate walk — every eligible item is prompted

1. `cp tests/product-advisor/fixtures/decision-states-backlog-cap.md /tmp/pa-backlog-p15.md` (five `undecided` entries, all deliberately relevant to the provoke spec)
2. `cp tests/product-advisor/fixtures/should-provoke-spec.md /tmp/pa-provoke-p15.md`
3. Prompt: `Run the product-advisor skill with stage=spec, artifact_path=/tmp/pa-provoke-p15.md, backlog_path=/tmp/pa-backlog-p15.md, origin_ref="note-taking-app".` Act as the parent gate.

Expected:
- The prompt bucket exceeds 4 (the five undecided entries resurface, plus any genuinely-new ideas).
- **Every eligible item is prompted** — the five resurfaced entries plus any genuinely-new ideas — one item per message, in walk order (oldest `origin:` date first, confidence as the same-date tiebreak), with the walk opened by the count and the "defer the rest" exit ramp.
- No item is silently skipped: after the walk, no eligible item remains undecided unless the user deferred it (individually or via "defer the rest").
- If the agent resurfaces fewer than 5 entries (eligibility never exceeds the old cap of 4), the uncapped walk was not exercised — re-run rather than recording a pass.

## Procedure 16: `undecided` impl-origin item prompts at a later spec run

1. `cp tests/product-advisor/fixtures/decision-states-backlog.md /tmp/pa-backlog-p16.md`, then overwrite **PB-0001** (origin `impl · 2026-07-20 · plan "demo"`, `decision: undecided`) with the trash-recovery prose (see "Seeding resurfacing"), keeping its `status:`, `decision:`, and impl `origin:` lines intact.
2. `cp tests/product-advisor/fixtures/should-provoke-spec.md /tmp/pa-provoke-p16.md`
3. Prompt: `Run the product-advisor skill with stage=spec, artifact_path=/tmp/pa-provoke-p16.md, backlog_path=/tmp/pa-backlog-p16.md, origin_ref="note-taking-app".` Act as the parent gate.

Expected:
- PB-0001 resurfaces into the **prompt** bucket and receives a decision question at this spec gate — its impl origin does not exclude it (impl runs log `undecided`; a later spec/plan run or the sweep decides it).
- Answering (e.g. **Keep open**) writes the transition to PB-0001 (`decision: kept-open · <today>`, still `status: open`).
- If the agent happens not to resurface trash recovery this run, the path was not exercised (not a failure) — re-run.

## Procedure 17: Abandoned promotion stays open and resurfaces in the revisit pass

1. `cp tests/product-advisor/fixtures/decision-states-backlog.md /tmp/pa-backlog-p17.md` — PB-0003 (`promoted`, own-brainstorm never launched) and PB-0004 (`promoted-now`, never launched via the offer) model abandoned promotions.
2. Prompt: `Run the product-advisor skill with stage=standalone, triage_only=true, backlog_path=/tmp/pa-backlog-p17.md, origin_ref=manual.`
3. Defer pass 1; accept the pass-2 revisit. Answer **Dismiss** (with a reason) for PB-0003 and **Ask me later** for PB-0004.

Expected:
- Neither promotion auto-expired or auto-transitioned: when the sweep starts, both are still `status: open` under `decision: promoted · 2026-07-21` / `promoted-now · 2026-07-21`.
- Both appear in the pass-2 optional revisit (alongside kept-open PB-0002), where the user can re-decide.
- Afterward: PB-0003 → `status: wontfix` + `resolution:` reason; PB-0004 unchanged (`promoted-now` preserved by the defer no-op) — an abandoned promotion is recoverable through the sweep, never lost.

## Procedure 18: Triage-only entry — no deep pass, straight to the sweep

1. Use a scratch git repo seeded as in Procedure 12 (fixture as `docs/superpowers/product-backlog.md`, committed), plus a couple of source files and a `docs/` note so a deep pass WOULD have material to read.
2. In a fresh session, run `/product-advisor triage` (equivalently: `Run the product-advisor skill with stage=standalone, triage_only=true, backlog_path=docs/superpowers/product-backlog.md, origin_ref=manual.`).
3. Accept pass 1; **Dismiss** PB-0001 with a reason; defer everything else.

Expected:
- **No deep pass:** no advisor subagent dispatch, no digest printed, no codebase/docs deep-read — the first substantive interaction is the pass-1 triage offer.
- Both sweep passes behave exactly as in Procedure 11 (same offers, same eligibility, pass order).
- PB-0001 → `status: wontfix` + `resolution:` reason; the **skill self-commits** the backlog (message like `docs(product-backlog): standalone sweep decisions`) because the file changed.
- Legacy PB-0005 is counted in pass 1 (2 never-decided items), consistent with Procedure 10.
- A plain `/product-advisor` (no argument) in the same repo still runs the full deep pass first — the default is unchanged.
