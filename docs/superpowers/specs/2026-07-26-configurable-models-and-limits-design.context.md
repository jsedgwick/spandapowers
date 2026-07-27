# Context — Configurable Models and Volume Limits

## Original request

"Remove or ideally make configurable ALL directives to use fable, it's no longer included in
Claude plans and is very expensive." The user guessed brainstorm/write-plans/execute would be
Opus and the reviewers Opus/Sonnet, and explicitly asked for a recommendation, noting they are
not an expert on this repo (they have made one unrelated change to it).

Mid-brainstorm the user expanded scope: "should we be doing a broader configurability design for
this plugin, e.g. I think # of burndown cycles is a really important one."

## Correction surfaced during the brainstorm

The user's guess was one layer off: `brainstorming`, `writing-plans`, and `executing-plans` never
pinned a model for themselves — they run on the session model. All model pinning lives in
dispatched subagents. Their only Fable token was the `fixer_model=fable` argument passed to
`burndown-reviews`, which this design removes.

## Locked-in decisions (chosen by the user via explicit questions)

1. **Mechanism: shared config file + role names.** Not a straight revert, and not a
   SessionStart-hook injection. Skills reference role names; one file maps roles to models.
2. **Granularity: per-dispatch-kind, 7 roles.** Not two tiers, not four cost-profile groups.
   Rationale: lets the high-volume roles (`reviewer-a`/`b`, `fixer`, `implementer`) be turned
   down independently of the low-volume judgment ones.
3. **Location: plugin default + user override.** `~/.claude/spandapowers.md` overrides
   `<plugin>/config/spandapowers.md`, partial and per-row. Driven by the fact that skills execute
   from a versioned snapshot cache, so an in-plugin edit needs a version bump to take effect
   while the user file is read live.
4. **Scope: models + four volume knobs.** `burndown.rounds`, `burndown.stages`,
   `advisor.stages`, `workflow_escalation`. Folded into this cycle rather than a second one,
   because they share the resolution mechanism entirely.
5. **Defaults use no Fable** — pre-swap tiering (`opus` primary, `sonnet` diversity second).
   Fable stays a fully supported configured value.
6. **`advisor` collapses to one role.** The existing light=Fable/deep=Opus inversion does not
   survive a tier shift coherently; depth stays stage-driven and unchanged.
7. **`fixer` becomes tunable** and the `fixer_model` parameter is deleted outright.

## Bounding principle

**Config controls how much work runs, never how the work is judged.** The user was offered a
full audit of every hardcoded constant and declined it in favor of this line.

Explicitly rejected as config: crash retry-once count, high-escalation-rate threshold, the 4-item
decision-question cap, SDD reviewers per task, advisor de-dup normalization.

## Non-goals

- Reverting the 2026-06-10 Fable swap as such.
- Modifying historical specs.
- Changing `model: inherit` in any agent frontmatter.
- New harness support or third-party dependencies.

## Open items for review

- The I2 rewrite touches tuned behavior-shaping content in `subagent-driven-development`
  (the "no more capable model than Fable" justification). The imperative is preserved verbatim;
  only the justification clause changes. This is the highest-risk edit in the design.
- The round-number generalization touches seven inline literals in `burndown-reviews/SKILL.md`;
  two adjacent "Do NOT hardcode" warnings already exist and must be preserved and extended.
