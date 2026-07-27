---
description: "Print the merged spandapowers configuration with per-row provenance, replay any resolution warnings, and show how many subagent dispatches the current settings imply per feature cycle. Costs zero subagent dispatches."
---

Resolve and print the plugin's operational configuration. **Do not dispatch any subagent for
this — no Task tool call, no model invoked.** This command is pure resolution plus printing,
and that is what makes it usable as a habit rather than a considered action. Do not "improve"
it by dispatching an agent to explain the output.

## Default invocation

Resolve both config sections across all three layers, in precedence order **user > project >
shipped**, exactly as a run start would and using the same rules:

1. `~/.claude/spandapowers.md` — user, optional
2. `<repo>/.spandapowers/config.md` — project, optional
3. `<plugin-root>/config/spandapowers.md` — shipped defaults

Locate the plugin root exactly as the run-start resolvers do, in this order: **(a)** the
**grandparent of a spandapowers skill's base directory**, when the harness states that directory —
the `using-superpowers` bootstrap normally puts one in context at session start; **(b)** when none
is stated, resolve **`../../config/spandapowers.md` relative to a loaded spandapowers skill file's
own directory** — a skill lives at `<plugin-root>/skills/<name>/SKILL.md`, so the plugin root is
two directories above it; **(c)** only when both fail, fail loudly naming the expected path.

**Do not invoke a skill just to obtain a base directory** — that would start a real run and break
this command's zero-dispatch contract. Step (b) exists precisely so you never need to.

Do **not** rely on `$CLAUDE_PLUGIN_ROOT`. It is set for hook execution; it was measured **unset**
in a skill's tool environment and in a dispatched subagent (Claude Code 2.1.220 — see
`docs/superpowers/plans/2026-07-27-environment-findings.md`). A slash-command body is a third
context, not separately probed, so treat the variable as unavailable rather than assuming it
differs here.

Fallback is per row. If the shipped file is missing or unreadable, fail loudly naming the
expected path.

**Print the merged tables with a provenance column** — `user` / `project` / `shipped` — so the
answer to "why is this value 3?" sits on the same line as the value:

```
models
  role               model    from
  reviewer-a         opus     shipped
  reviewer-b         sonnet   shipped
  fixer              opus     shipped
  implementer        sonnet   user
  ...

limits
  key                  value            from
  burndown.rounds      3                user
  burndown.stages      spec,plan,impl   shipped
  advisor.stages       spec             project
  workflow_escalation  enabled          shipped
  ...
```

**Replay every warning the resolution produced**, each naming its originating file:

- an unparseable row, in the form
  `~/.claude/spandapowers.md: burndown.stages = "spec,pln" is unparseable, falling back`;
- a collapsed `reviewer-a` / `reviewer-b` pair, in the run's exact words:
  `reviewer-a and reviewer-b both resolve to <model> — cross-model review diversity is disabled. Proceeding as configured.`
  This string is **character-for-character the one the run-start resolution blocks emit**; a
  paraphrase here defeats the point of replaying it;
- an **empty `*.stages` cell**, which is not a separate warning class — it is the unparseable-row
  warning above with an empty value, in the same form:
  `~/.claude/spandapowers.md: advisor.stages = "" is unparseable, falling back`.

**Why the empty cell is worth calling out** (advisory prose, not part of the replay): an empty
`*.stages` cell **falls back rather than disables**, which is the single most costly
misconfiguration available — the user meant "run nothing" and got the next layer's stage list
instead. To disable a pass, write the literal `none`, never a blank cell. Say so alongside the
warning when the merged table shows one; do not report the pass as disabled.

**Print the derived consequence.** Compute and state the dispatch count the current settings
imply:

- per burndown: `burndown.rounds x 3 + 2`
- per cycle: that summed over the stages in `burndown.stages`, plus one advisor dispatch per
  stage in `advisor.stages`

At the shipped defaults that is `(7 x 3 + 2) x 3 + 3` = **72**. Print it as:

```
At these settings, a full spec/plan/impl cycle is up to 72 config-governed subagent dispatches.
(Excludes SDD's per-task implementer and task-reviewer dispatches, which scale with the plan's
task count and are not knowable before a plan exists.)
```

**The exclusion line is required** — without it the figure reads as a total, which it is not.

## `scaffold` argument

`/spandapowers:config scaffold` — and the plain request "set up my config file" — writes a
starter config file containing **every recognized key, commented out, at its shipped value**, so
the user edits a correct file rather than authoring one from memory. This removes most of the
typo class the warn-on-fallback rules exist to catch.

"Every recognized key" means **every key in `config/spandapowers.md`'s `## models` and `## limits`
tables** — those two tables are the single source of truth for *which* keys exist,
and § "Recognized values" lists the legal values for them. Adding a row to `models` or `limits` is
what makes `scaffold` emit the key.

Default target is the user layer, `~/.claude/spandapowers.md`. Write the project layer,
`<repo>/.spandapowers/config.md`, on request.

**Never overwrite an existing file without explicit confirmation.** The user file holds their
spend ceiling; silently replacing it with defaults would raise their volume without their
knowing.

## Name

Invoke this as **`/spandapowers:config`** — the namespaced form. The bare `/config` collides with
Claude Code's own built-in `/config`, so always write and say the namespaced name. (The file is
`commands/config.md` rather than `commands/spandapowers-config.md` to avoid the
`/spandapowers:spandapowers-config` stutter.)

## Availability

`commands/` is excluded from the downstream **Codex** plugin, but `.cursor-plugin/plugin.json`
does ship it — so this command is not Claude-Code-only, and its resolution steps above must work
wherever it lands. **The portable path is the plain-language affordance** — "show me my config", "what
settings am I running" — documented in `config/spandapowers.md` and the README, which ship
everywhere. An agent on any harness can perform the same resolve-and-print on request.
