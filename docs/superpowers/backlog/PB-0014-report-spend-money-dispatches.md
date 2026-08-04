---
id: PB-0014
status: open
decision: kept-open · 2026-08-03
origin: impl · 2026-07-27 · plan "configurable-models-and-limits"
summary: "Report spend in money, not just dispatches and tokens"
---

# PB-0014 — Report spend in money, not just dispatches and tokens

## Value

The entire motivation is cost, and the user's budget is in dollars — but every number reported is dispatches, wall-clock or tokens. Both `config/spandapowers.md` and the run-close report justify this the same way: the usage block carries no model attribution, so a cost figure could only be guessed. **That reasoning was true of the aggregate, but what actually shipped invalidates it** — the burndown emits a per-role table (`reviewer-a`/`reviewer-b`/`fixer`) with tokens per role, the parents emit the same for `advisor` and `research-delegate`, and `resolved_config` knows exactly which model each role resolved to. Model attribution now exists; it is just spread across two structures never joined. This bites precisely the user the feature was built for: someone deciding whether to move `reviewer-b` from opus to sonnet cannot evaluate that in the unit the decision is made in, because token counts across two price tiers are not comparable by eye — the cheaper model may well use *more* tokens. The report says what happened, not what it was worth.

## Suggestion

Add a clearly-labelled estimated-cost figure to the per-role tables — role, resolved model, tokens, estimated cost — plus a run total, computed by joining the per-role tokens the report already produces against the per-role model `resolved_config` already holds. The existing "any cost figure must be visibly labelled an estimate" rule is the right guardrail and carries over verbatim; input/output split and caching make it approximate and it should read as approximate. The high-value corollary is comparative: "`reviewer-a` (opus) — 61% of this run's estimated cost" teaches in one line what the config file currently needs paragraphs of prose to convey. Makes PB-0011 (cross-run history) substantially more valuable, since a cost series is legible where a token series is not. Main thing to decide first: price data needs a maintenance story (a shipped table that ages, or an explicit "prices as of" stamp).
