# Context — Self-Actuating Backlog spec

## Original request

Make the product-advisor backlog self-actuating: instead of relying on the user to
manually manage `docs/superpowers/product-backlog.md`, present a decision question
set for each NEW advisor suggestion and each RESURFACED open item, so every item
always gets an explicit decision (fold-in / own-brainstorm / keep-open / dismiss)
at a natural pause — driving `open → done`/`wontfix`/stay-open automatically. This
refines the hard half of PB-0001.

## Locked-in design decisions

- **Option C (deferred queue via relevance), chosen by the user:** decision
  prompts fire at spec/plan gates where a pause already exists; impl/standalone
  stay non-blocking print-only digests. Rather than dumping the whole queue at the
  start of a run, prompts are **relevance-filtered** — piggyback on the existing
  resurfacing mechanism (the agent already emits `resurface PB-NNNN` for relevant
  open items). Only new items + undecided-and-relevant items prompt.
- **Catch-all = standalone sweep (user chose over age-based/none):** the
  user-triggered `/product-advisor` standalone run offers to triage ALL still-
  `undecided` items after its digest. No automatic/age-based nagging.
- **Volume** bounded by relevance → one question per item, up to 4 per run. If
  more than 4 are eligible in a run, prompt the 4 highest-confidence and leave the
  rest `undecided` (they resurface next relevant run or in the sweep). The
  standalone sweep is exempt from the cap — it triages every undecided item,
  batched ≤4 per question call. (Refined during round-1 burndown from the earlier
  "triage multi-select fallback", which is infeasible under AskUserQuestion's
  4-option cap.)
- **Own-brainstorm → ask "now or later" per item (user chose over tag-only /
  launch-now).** Refined during round-2 burndown to a single, persisted,
  cross-session mechanism: "now" (`promoted-now`) surfaces a launch offer at the
  START of the next top-level run (brainstorming/writing-plans/SDD), repeating
  until acted on; "later" (`promoted`) surfaces only in the sweep's revisit pass.
  Never nested, never preempting in-flight work.
- **Decided items go quiet:** `kept-open` resurfaces as a mention but never
  re-prompts; revisit via the sweep's revisit pass.
- **New `decision:` field** on backlog entries: `undecided` | `kept-open · date`
  | `promoted · date` | `promoted-now · date`. Missing field = `undecided`
  (backward compatible with the existing PB-0001..0003). All new items persist
  `undecided`; spec/plan gate decides them same-run.
- **Agent unchanged** — all decision logic host-side (skill + parents); agent
  stays read-only.
- **Five surfaces change:** product-advisor skill (decision field + eligibility
  list + standalone sweep), brainstorming (spec-gate decision flow + promotion
  close-out + run-start launch check), writing-plans (Execution-Handoff decision
  flow + run-start launch check), subagent-driven-development (run-start launch
  check), and the standalone command (invocation unchanged; sweep behavior lives
  in the skill).
- **Promotion close-out:** a promoted item's launched brainstorm is tagged with
  the PB-id so its spec completion flips the entry to `done`.

## Explicit non-goals

- Not a separate triage command/TUI (decisions ride existing pauses + the sweep).
- Not automatic/age-based nagging.
- Not a change to the advisor agent.
- No new dependencies.
