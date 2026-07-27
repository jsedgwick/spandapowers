# Spandapowers

> A personal fork of [obra/superpowers](https://github.com/obra/superpowers). Installs under the `spandapowers:` namespace so it can coexist with the upstream `superpowers` plugin (or replace it).

Spandapowers is a complete software development methodology for your coding agents, built on top of a set of composable skills and some initial instructions that make sure your agent uses them.

## How it works

It starts from the moment you fire up your coding agent. As soon as it sees that you're building something, it *doesn't* just jump into trying to write code. Instead, it steps back and asks you what you're really trying to do. 

Once it's teased a spec out of the conversation, it shows it to you in chunks short enough to actually read and digest. 

After you've signed off on the design, your agent puts together an implementation plan that's clear enough for an enthusiastic junior engineer with poor taste, no judgement, no project context, and an aversion to testing to follow. It emphasizes true red/green TDD, YAGNI (You Aren't Gonna Need It), and DRY. 

Next up, once you say "go", it launches a *subagent-driven-development* process, having agents work through each engineering task, inspecting and reviewing their work, and continuing forward. It's not uncommon for Claude to be able to work autonomously for a couple hours at a time without deviating from the plan you put together.

There's a bunch more to it, but that's the core of the system. And because the skills trigger automatically, you don't need to do anything special. Your coding agent just has Superpowers.


## Sponsorship

If Superpowers has helped you do stuff that makes money and you are so inclined, I'd greatly appreciate it if you'd consider [sponsoring my opensource work](https://github.com/sponsors/obra).

Thanks! 

- Jesse


## Installation

### Claude Code

This fork is distributed only from its own repo (not from any external marketplace), so installation is a two-step register-then-install:

```bash
/plugin marketplace add btc/spandapowers
/plugin install spandapowers@spandapowers
```

After install, skills and slash commands appear under the `spandapowers:` namespace — e.g. `spandapowers:brainstorming`, `/spandapowers:brainstorm`.

**Coexists with upstream.** Because the namespace differs from upstream `superpowers`, you can keep both installed side-by-side. If you'd rather replace upstream, uninstall it first:

```bash
/plugin uninstall superpowers@superpowers-marketplace   # or @claude-plugins-official
```

### Updating

```bash
/plugin marketplace update spandapowers
/plugin update spandapowers@spandapowers
```

### Other harnesses (Codex, Cursor, Gemini, Copilot, OpenCode)

Upstream Superpowers is published to those platforms' marketplaces; this fork is not. To use the fork there, point the harness's plugin loader at this Git repo directly. See upstream [obra/superpowers](https://github.com/obra/superpowers) for per-harness install patterns and substitute this repo's URL.

## The Basic Workflow

1. **brainstorming** - Activates before writing code. Refines rough ideas through questions, explores alternatives, presents design in sections for validation. Saves design document.

2. **using-git-worktrees** - Activates after design approval. Creates isolated workspace on new branch, runs project setup, verifies clean test baseline.

3. **writing-plans** - Activates with approved design. Breaks work into bite-sized tasks (2-5 minutes each). Every task has exact file paths, complete code, verification steps.

4. **subagent-driven-development** or **executing-plans** - Activates with plan. Dispatches fresh subagent per task with two-stage review (spec compliance, then code quality), or executes in batches with human checkpoints.

5. **test-driven-development** - Activates during implementation. Enforces RED-GREEN-REFACTOR: write failing test, watch it fail, write minimal code, watch it pass, commit. Deletes code written before tests.

6. **requesting-code-review** - Activates between tasks. Reviews against plan, reports issues by severity. Critical issues block progress.

7. **finishing-a-development-branch** - Activates when tasks complete. Verifies tests, presents options (merge/PR/keep/discard), cleans up worktree.

**The agent checks for relevant skills before any task.** Mandatory workflows, not suggestions.

## What's Inside

### Skills Library

**Testing**
- **test-driven-development** - RED-GREEN-REFACTOR cycle (includes testing anti-patterns reference)

**Debugging**
- **systematic-debugging** - 4-phase root cause process (includes root-cause-tracing, defense-in-depth, condition-based-waiting techniques)
- **verification-before-completion** - Ensure it's actually fixed

**Collaboration** 
- **brainstorming** - Socratic design refinement
- **writing-plans** - Detailed implementation plans
- **executing-plans** - Batch execution with checkpoints
- **dispatching-parallel-agents** - Concurrent subagent workflows
- **requesting-code-review** - Pre-review checklist
- **receiving-code-review** - Responding to feedback
- **using-git-worktrees** - Parallel development branches
- **finishing-a-development-branch** - Merge/PR decision workflow
- **subagent-driven-development** - Fast iteration with two-stage review (spec compliance, then code quality)

**Meta**
- **writing-skills** - Create new skills following best practices (includes testing methodology)
- **using-superpowers** - Introduction to the skills system

## Philosophy

- **Test-Driven Development** - Write tests first, always
- **Systematic over ad-hoc** - Process over guessing
- **Complexity reduction** - Simplicity as primary goal
- **Evidence over claims** - Verify before declaring success

Read [the original release announcement](https://blog.fsck.com/2025/10/09/superpowers/).

## Contributing

The general contribution process for Superpowers is below. Keep in mind that we don't generally accept contributions of new skills and that any updates to skills must work across all of the coding agents we support.

1. Fork the repository
2. Switch to the 'dev' branch
3. Create a branch for your work
4. Follow the `writing-skills` skill for creating and testing new and modified skills
5. Submit a PR, being sure to fill in the pull request template.

See `skills/writing-skills/SKILL.md` for the complete guide.

## Updating

Superpowers updates are somewhat coding-agent dependent, but are often automatic.

## Configuring models and review volume

Spandapowers reads its operational policy — which model each dispatch role uses, and how much review work runs — from up to three files:

| layer | path | notes |
|---|---|---|
| **user** | `~/.claude/spandapowers.md` | optional, personal, not checked in, Claude Code only |
| **project** | `<repo>/.spandapowers/config.md` | optional, checked into your repo, readable on every harness, **never created for you** |
| **shipped** | `<plugin-root>/config/spandapowers.md` | the defaults |

**Precedence is `user > project > shipped` — your personal file wins.** This deliberately inverts the git-config convention, because your personal file is a spend ceiling: a repo you clone must not be able to raise it.

Each layer is **partial and per-row** — a user file that changes one model inherits everything else. The user and project files are read live; changing the shipped file requires a version bump so the plugin snapshot picks it up.

**Upgrading from a pre-config release: the shipped default models changed.** They moved off Fable to `opus` (`reviewer-a`, `fixer`, `implementer`, `task-reviewer`, `research-delegate`, `advisor`) and `sonnet` (`reviewer-b`). If you have no config files, that change lands on your first run after upgrading — a real cost and behavior change. To keep the old behavior, set the roles explicitly in your user or project file.

**Harness caveat.** The shipped layer is a hard dependency: a run that cannot read it stops before dispatching anything. Finding it works by asking the harness for the invoked skill's own base directory, which is **verified on Claude Code**; on a harness that does not state one, the resolver falls back to locating `config/spandapowers.md` relative to the skill file's own position. If a run on your harness fails saying it cannot find the shipped config, that is a bug worth reporting rather than working around.

See `config/spandapowers.md` for the full key list, recognized values, and defaults.

**`/spandapowers-config`** prints your merged configuration with a per-row provenance column, replays any warnings, and shows how many subagent dispatches your current settings imply per feature cycle. It costs nothing to run, and `/spandapowers-config scaffold` writes a starter file with every key commented out at its default. On harnesses without slash commands, ask in plain language for the same thing.

Every run closes with a **spend report** attributing dispatch count, wall-clock and tokens by role and by pass (dispatch count, wall-clock and tokens — **no dollar estimate is computed**) — so you can see which knob is actually worth turning.

## License

MIT License - see LICENSE file for details

## Community

Superpowers is built by [Jesse Vincent](https://blog.fsck.com) and the rest of the folks at [Prime Radiant](https://primeradiant.com).

- **Discord**: [Join us](https://discord.gg/35wsABTejz) for community support, questions, and sharing what you're building with Superpowers
- **Issues**: https://github.com/obra/superpowers/issues
- **Release announcements**: [Sign up](https://primeradiant.com/superpowers/) to get notified about new versions
