# Environment findings

**Build:** Claude Code 2.1.220
**Date:** 2026-07-27
**Probed by:** the SDD orchestrator (host session) plus one dispatched probe subagent.

These answer the two environment questions the configurable-models spec
(`docs/superpowers/specs/2026-07-26-configurable-models-and-limits-design.md`,
§ "Resolution order") requires be settled empirically before implementation.

---

## Question 1 — how a skill locates the plugin root

**Answer: the skill's own base directory, grandparent.** NOT `$CLAUDE_PLUGIN_ROOT`.

**This inverts the spec's stated preference** ("Prefer `$CLAUDE_PLUGIN_ROOT` if both work"). Only
one of the two candidates works, so there is no preference to exercise.

### Evidence

`$CLAUDE_PLUGIN_ROOT` is **unset** in the environment a skill's tool calls run in:

```
$ echo "CLAUDE_PLUGIN_ROOT=${CLAUDE_PLUGIN_ROOT:-<UNSET>}"
CLAUDE_PLUGIN_ROOT=<UNSET>
```

**Why the spec expected otherwise, and why that expectation was wrong.** The spec cited
`hooks/hooks.json` line 9 and `hooks/session-start` line 49 as prior art. That prior art is real
but does not generalize: the harness sets `CLAUDE_PLUGIN_ROOT` for **hook execution**, which is a
different environment from a skill's tool calls. The variable was never available to skills; no
existing skill in this repo reads it, which is why the gap went unnoticed.

The surviving mechanism — the skill base directory — is confirmed. Every `Skill` invocation is
prepended by the harness with an explicit base-directory line, and its grandparent is the plugin
root:

```
Base directory for this skill: /Users/james/.claude/plugins/cache/spandapowers/spandapowers/5.0.8-btc.4/skills/using-superpowers

$ SKILLDIR=".../skills/brainstorming"; cd "$SKILLDIR/../.." && pwd
/Users/james/.claude/plugins/cache/spandapowers/spandapowers/5.0.8-btc.4

$ ls "$ROOT"
agents AGENTS.md assets CLAUDE.md CODE_OF_CONDUCT.md commands docs
gemini-extension.json GEMINI.md hooks LICENSE package.json README.md
RELEASE-NOTES.md scripts skills tests
```

The derived root contains the full plugin, so `<root>/config/spandapowers.md` is reachable once
Task 2 creates it.

### Consequence for the implementation

Every skill that resolves config locates the plugin root as **the grandparent of its own base
directory**, which the harness states at invocation. Do **not** read `$CLAUDE_PLUGIN_ROOT` from a
skill — it is empty there, and a resolver that depends on it fails on this build.

The halt condition in the plan's Task 1 Step 4 does **not** fire: one mechanism works.

---

## Question 2 — can a dispatched subagent reach the plugin root

**Answer: REACHABLE.**

### Evidence

A dispatched subagent was asked to run the same probes. Both routes work from inside a subagent:

1. **Direct filesystem read** — the plugin root listed identically from the subagent, returning
   the same 17 entries as the host session.
2. **Harness-provided base directory** — the subagent invoked the `Skill` tool and the harness
   prepended the same line, verbatim in form to the host's:

   ```
   Base directory for this skill: /Users/james/.claude/plugins/cache/spandapowers/spandapowers/5.0.8-btc.4/skills/using-superpowers
   ```

`$CLAUDE_PLUGIN_ROOT` was unset in the subagent too — consistent with question 1, and irrelevant
since the working mechanism is the base directory, which the subagent does receive.

### Branch selected: REACHABLE

Per the spec's pre-specified branches:

- **The research delegate resolves config for itself.** It is a dispatched subagent, and dispatched
  subagents can reach the plugin root.
- **The interpolation carve-out narrows to pure prompt templates only** — files whose text executes
  inside a subagent without that subagent invoking a skill (`code-reviewer.md`). No other dispatcher
  passes `resolved_config` in.
- **No dispatcher passes `resolved_config` to the delegate.**

### Consequence for the plan's three branch points

| plan site | action under REACHABLE |
|---|---|
| **Task 9 Step 3** | **Skip entirely.** Do not add the "session-hosted only" conditional input to `writing-plans/SKILL.md` or `subagent-driven-development/SKILL.md`. They always resolve at run start. |
| **Task 14 Step 5** | Use the **REACHABLE** branch: add "**You resolve config yourself.**" to `delegate-prompt.md`. Do **not** write the `## resolved_config` hand-off block. |
| **Task 18 Step 4** | **Apply it.** The delegate is a resolver, so `delegate-prompt.md` gains the full run-close spend report for its own internal cycle. |

---

## Question 3 — token and wall-clock observability

Settled in the spec itself (§ "Token observability — settled, not open") rather than here, and
re-confirmed by every dispatch in this run: each `Task` result returns a usage block carrying
`subagent_tokens`, `tool_uses` and `duration_ms`. Verified on the same build, 2.1.220.
