# Context — Product Advisor spec

## Original request

Augment spandapowers with a "brainstorming agent" that runs continuously — like
`burndown-reviews`, but on the **product side, not the implementation side** (the
burndown reviewers already own implementation). It should observe at spec, plan,
and implementation checkpoints and deliver, at the end of a run, a list of
product/functional suggestions. It should be able to look over all the code in
the project and surface a great product idea to the user.

Explicit reinforcement from the human partner: this is for **PRODUCT /
functional ideas, not implementation tweaks** — make that boundary unmistakable.

## Locked-in design decisions

- **Staged blocking:** pause-while-cheap. spec and plan suggestions surface at the
  parent skill's *existing* review gate (fold-in offered); impl suggestions are an
  **end-of-run digest** (no gate, becomes backlog) because redirecting after code
  exists is expensive.
- **Persistent bidirectional backlog** at `docs/superpowers/product-backlog.md`:
  advisor writes new ideas AND reads open/wontfix entries to resurface relevant
  ones and never re-pitch dismissed ones. Stable `PB-NNNN` IDs, never deleted,
  status transitions only, full prose stored.
- **Depth/model:** light Fable pass at spec/plan; one deep Opus full-codebase read
  at impl. Cost-tuned to mirror the fork's philosophy.
- **Architecture (chosen over folding into burndown or a hook):** a dedicated
  `product-advisor` skill + `product-advisor` agent, co-invoked by each parent
  right after its existing `burndown-reviews` invocation. Mirrors the
  burndown-reviews / burndown-reviewer pattern. Runs AFTER burndown terminates,
  BEFORE the user-review gate.
- **Boundary is load-bearing:** every suggestion must name a user + a capability
  ("a user who wants to ___ can't currently ___"). Impl tweaks (refactors, tests,
  perf, renames, restructuring) are forbidden and owned by burndown. Negative
  examples in the agent file. `No suggestions.` (silence) is valid and encouraged.
- **Longer prose:** `value` and `suggestion` are full paragraphs, not one-liners,
  and stored in full in the backlog.
- **Non-blocking guarantee:** every failure mode degrades to "skip advisor, note
  it, continue" — the advisor can never block or break a run. Fold-in edits go
  through the parent skill, not the advisor (advisor is read-only vs artifacts).
- **Independent skip flag** `advisor_skip`, separate from `burndown_skip`.

## Explicit non-goals

- Not a second code reviewer (impl quality/correctness/tests/refactors are
  burndown's job; any impl-flavored output is a bug).
- Not a blocker (never gates convergence or aborts).
- Not auto-implementing ideas (proposes only; human decides; even fold-ins are
  applied by the parent, not the advisor).
- No new third-party dependencies.
