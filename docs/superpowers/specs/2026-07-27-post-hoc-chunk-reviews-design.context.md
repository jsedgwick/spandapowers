# Context — post-hoc chunk reviews design

## Original request

> spandapowers burndown reviews work really well but are REALLY expensive and slow. i'm thinking
> of doing post-hoc burndown reviews of logical chunks of the codebase on demand, so you can impl
> quickly but get benefits of burndown later at a coarser level than diffs so its faster. wdyt?

## Locked-in decisions

Each of these was chosen explicitly by the user during the brainstorm. They are settled inputs,
not open questions.

1. **Primary goal is wall-clock on the critical path**, not token spend. The user explicitly
   deprioritized "latency first but spend matters too" in favor of pure latency. Spend is
   addressed by picking narrower scopes, not by reducing rigor.

2. **Coverage gaps that diffs cannot see are a genuine second goal** — the user affirmed this as a
   real hole, not a nice-to-have.

3. **The run must be walk-away: no user prompts while it runs.** The user's words: "do them at a
   time you can just walk away and not hit user prompts." This is a hard constraint and drove the
   removal of both of the existing loop's pause points (step D disagreements, and the
   high-escalation-rate check).

4. **Output posture: the fixer edits code, with a gate.** The user chose this over report-only,
   over scratch-branch-you-review-the-diff, and over report-then-ask-to-apply.

5. **Gateless chunks still get edited**, with a reviewer re-verify dispatch as the gate. The user
   chose this over degrading gateless chunks to report-only, and over requiring a verify command
   before a chunk can be registered. Accepted consequence: the gate for gateless chunks is a model
   judgment rather than a green suite, and costs one extra dispatch per round.

6. **Charter is auto-generated on first run and cached**, with one approval prompt at kickoff.
   Chosen over an up-front hand-authored chunks file and over a fully ad-hoc git-derived
   predecessor.

7. **No stage-burndown defaults change.** The user chose "track review debt, don't change any
   defaults" over a new posture mode and over relying purely on the existing `burndown.stages`
   knob. Hence the ledger.

8. **A product-advisor pass runs after the fixer converges.** Raised unprompted by the user
   mid-brainstorm.

9. **The run happens in a git worktree.** Requested by the user after the loop design was
   presented; it replaced a plain dedicated-branch-in-the-main-tree approach and removed the
   clean-tree precondition risk.

10. **Chunks are auto-discovered and cataloged.** Requested by the user at the end, replacing an
    earlier "you name them, no auto-discovery" non-goal. This is why discovery, the partition
    requirement, `INDEX.md`, and the `--stale` sweep exist.

## Explicit non-goals

- Not changing any stage-burndown default (`burndown.stages` stays `spec,plan,impl`).
- Not a general code reviewer — that is `spandapowers:code-reviewer`. Findings must anchor to a
  stated charter element.
- Not resolving escalations autonomously — unresolved findings return as a report, never as edits.
- Not rewriting approved charters during re-catalog.

## Design decisions made by the assistant, not dictated by the user

These were presented and approved rather than requested, and are the most reasonable places for a
reviewer to push back:

- **Extending `burndown-reviews` with a fourth `chunk` stage rather than forking the loop.** The
  stated cost is that an already-dense skill file gets denser.
- **`stage=chunk` bypasses both `burndown.stages` and `advisor.stages`.**
- **Coverage must be a partition** (every tracked file in exactly one chunk, plus an `unassigned`
  bucket) rather than allowing overlapping chunks.
- **`burndown.chunk_rounds` defaults to 3, not 7.**
- **The `--stale` sweep uses one worktree and one branch**, not one per chunk.
- **The ledger line is written on the branch**, so a discarded review correctly leaves the chunk
  stale.

## Notes for the reviewer

The cost figures in §8 were derived during the brainstorm from the existing
`rounds × 3 + 2` formula and should be checked for arithmetic.

This repo has no universal test runner — `tests/` is mostly `MANUAL-VERIFICATION.md` eval
documents, with executable `.test.js` files only under `tests/brainstorm-server/`. That fact is
load-bearing for the whole gateless-chunk design and was verified during the brainstorm.
