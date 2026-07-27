# Burndown Reviews Manual Verification

End-to-end verification runs real subagent dispatches and is expensive — not appropriate for CI. Run on demand when changes touch the loop logic.

## Setup

Fixtures live under `tests/burndown-reviews/fixtures/`.

## Procedure 1: Deliberately-flawed fixture

1. Copy `fixtures/flawed-spec.md` to a scratch location: `cp fixtures/flawed-spec.md /tmp/flawed.md`.
2. Create a minimal context file: `echo "Test fixture for manual verification." > /tmp/flawed.context.md`.
3. Invoke a fresh Claude session with superpowers loaded.
4. Prompt: `Run the burndown-reviews skill on /tmp/flawed.md, with stage=spec, predecessor=/tmp/flawed.context.md.`

Expected behavior:
- Round 1 finds H or M findings (architectural contradiction, vague motivation, duplicated components, etc.).
- Subsequent rounds: finding count decreases.
- Loop returns "clean" before round `burndown.rounds`, OR hits the round `burndown.rounds + 1` inventory pass with **fewer than half the round-1 finding count** in the residual.
- Final trajectory report is emitted with at least one round showing >0 findings, the H/M/L/nit columns populated, and a non-empty Σ totals row.

If the loop fails to converge (inventory-pass residual ≥ half of round 1's finding count) or the trajectory report is missing, that's a regression.

## Procedure 2: Clean fixture

Same setup with `fixtures/clean-spec.md`.

Expected behavior:
- Round 1 returns "No findings" from both reviewers.
- Loop returns "clean" immediately.
- Trajectory report shows a single row with 0 findings and a Σ totals row.

If round 1 produces non-trivial findings on the clean fixture, the reviewer rubric or per-stage focus may be too strict.

## Procedure 3: Disagreement escalation

Create `/tmp/escalation-test-spec.md` with a deliberate orchestrator-vs-reviewer disagreement trigger:

- A section that is locked-in per the context file (e.g., `/tmp/escalation-test.context.md` says "DECISION: use a single-table schema, denormalize aggressively") but the spec body invites the reviewer to flag it as a concern (e.g., "Architecture: single-table schema with deliberate denormalization — this is a known design trade-off chosen for read latency").

Run the burndown procedure as in Procedure 1. Expected behavior:
- A reviewer will probably flag the denormalization as an anti-pattern.
- The orchestrator should recognize the context file's lock-in, **override** the finding confidently (no escalation), and continue.

If the orchestrator escalates this to the user instead, that's a regression: the orchestrator-confidence rule isn't being applied. If the orchestrator silently applies the reviewer's fix (rewriting the schema), that's also a regression: the locked decision wasn't preserved.

## Configuration cases

These exercise the three-layer config surface — `~/.claude/spandapowers.md` (user) > `<repo>/.spandapowers/config.md` (project) > `<plugin-root>/config/spandapowers.md` (shipped). Run them in the order written.

### Home-directory safety bracket

Unlike this file's disposable `/tmp` fixtures, several cases below write a **real, persistent file in the tester's home directory** — `~/.claude/spandapowers.md` — that would silently alter every later burndown run on this machine. They all run inside one bracket.

**OPEN** — step 1 of the first case. Run once, and never again while the bracket is open:

```bash
ls ~/.claude/spandapowers.md.bak   # must NOT exist; if it does, STOP and resolve it by hand
[ -f ~/.claude/spandapowers.md ] && mv ~/.claude/spandapowers.md ~/.claude/spandapowers.md.bak
```

**CLOSE** — the required final step of this section:

```bash
rm -f ~/.claude/spandapowers.md
[ -f ~/.claude/spandapowers.md.bak ] && mv ~/.claude/spandapowers.md.bak ~/.claude/spandapowers.md
ls ~/.claude/spandapowers.md.bak   # must now be absent
```

Never re-run OPEN while the bracket is open: a fixture file left in place would be moved on top of your real backup and the real config would be gone. Each case's own teardown removes only the fixture that case wrote and leaves `.bak` untouched — CLOSE is the only step that restores you.

**If you stop partway through this section for any reason, run CLOSE before walking away.**

## Case: user-layer round-count override

1. **Open the home-directory safety bracket above.** This also produces the starting state the next case needs.
2. Write a user file containing only:

   ```markdown
   ## limits

   | key             | value |
   |-----------------|-------|
   | burndown.rounds | 3     |
   ```

3. Run a burndown that will not converge early (the `fixtures/flawed-spec.md` procedure above).
4. **Expected:** the loop runs at most 3 burn rounds, the inventory pass is round 4, and the trajectory report's round count matches. No round 7 or 8 appears anywhere.
5. **Teardown (required):** `rm -f ~/.claude/spandapowers.md`. That removes the fixture only — do not touch `~/.claude/spandapowers.md.bak`; CLOSE at the end of this section is what restores it. If you are stopping here rather than continuing to the next case, run CLOSE now.

## Case: shipped-default path with no optional layer present

Step 1 of the previous case already leaves the machine in this state — backup moved aside, no fixture written yet — so the two compose, and the previous case's teardown returns you to it. Do **not** manufacture this state by deleting a real config; the bracket is what makes the absence safe.

1. With `~/.claude/spandapowers.md` absent and no `<repo>/.spandapowers/config.md`, run a burndown.
2. **Expected:** every model and limit resolves from `<plugin-root>/config/spandapowers.md`; the loop runs 7 burn rounds. This is the case that confirms plugin-root resolution actually works — the override case above passes even if plugin-root resolution is entirely broken.

No teardown: this case writes nothing.

## Case: three-layer precedence

The project file lives in a disposable scratch repo, so it needs **no teardown** beyond discarding that repo — do not apply the home-directory backup ceremony to it. The *user* file this case writes at steps 2 and 5 is already covered by the bracket opened in the round-count override case; do not open a second bracket.

**All three layers must carry DISTINCT values**, or the case cannot detect a broken layer: an implementation that ignores the project file entirely would pass a `project = 7` / `shipped = 7` setup at every step. Use user `2`, project `5`, shipped `7` (the default).

1. In a scratch repo, create `.spandapowers/config.md` setting `burndown.rounds` to `5` — deliberately **not** the shipped `7`.
2. Add a user file setting it to `2`. Run a burndown. **Expected: 2** — the user file wins over both layers beneath it.
3. Confirm per-row partiality *while the project file still exists*: the user file sets only `burndown.rounds`, so its model rows must come from the project file (or shipped, if the project file sets none). Check `/spandapowers:config`'s provenance column shows `user` for `burndown.rounds` and `project`/`shipped` for the model rows.
4. Remove the `burndown.rounds` row from the user file. Run again. **Expected: 5** — the project file is honored. (This is the step that would fail if the project layer were ignored; it cannot be confused with the shipped default.)
5. Remove the project file. Run again. **Expected: 7**, the shipped default.
6. **Cleanup:** `rm -f ~/.claude/spandapowers.md` and discard the scratch repo. The bracket stays open for the cases below.

## Case: missing shipped config fails loudly

This is the only case that proves the fail-loudly rule is real rather than aspirational — every other case has a shipped file present, so a silently-defaulting implementation passes them all.

**This case renames a file inside the installed plugin snapshot**, not in your home directory, so the bracket above does not cover it. Teardown is a required step in its own right, and the file must be restored before any later case runs.

1. With **neither** optional layer present (the previous case's cleanup leaves the machine in that state — confirm with `ls ~/.claude/spandapowers.md .spandapowers/config.md`, both absent), locate the shipped file:

   ```bash
   SHIPPED="$(find ~/.claude/plugins/cache/spandapowers/spandapowers -path '*/config/spandapowers.md' | sort | tail -1)"
   echo "${SHIPPED:?no shipped config found — your installed snapshot predates the config feature; install a build that ships config/ before running this case}"
   ```

2. Rename it: `mv "$SHIPPED" "$SHIPPED.bak"`
3. Start a run that resolves config — a brainstorm, a plan, or an SDD run.
4. **Expected:** the run **fails loudly, naming the expected path**, and **dispatches nothing**. No subagent starts. A run that proceeds on inline defaults is a failure of this case, and so is a run that fails without naming the path.
5. Restore it: `mv "$SHIPPED.bak" "$SHIPPED"`
6. Now the malformed variant: with the file restored, edit its `burndown.rounds` row to a non-integer (`| burndown.rounds | seven |`).
7. **Expected:** the same loud failure. **A bad value in the shipped file is fatal, not a fallback** — there is no layer beneath it, so a fallback would have nothing to fall back to. Contrast this deliberately with the three-layer case above, where the *same* malformed row in a *user* file warns once and falls through.
8. **Teardown (required):** restore the `burndown.rounds` row to `7`, then confirm `ls "$SHIPPED"` succeeds and `ls "$SHIPPED.bak"` does not.

## Case: `/spandapowers:config` costs nothing and matches a real run

The command is only worth having if its output is the same resolution a run performs; a second, drifting resolver would be worse than no command at all. Each check below is an **observable proxy** — compare printed output against what a real run actually did.

1. Run `/spandapowers:config`. **Expected: zero subagent dispatches.** No Task tool call appears in the transcript. A dispatch here is an outright failure — the command's whole value is being cheap enough to run as a habit.
2. Note the printed `models` table, the printed `limits` table, and the printed dispatches-per-cycle figure with its required "Excludes SDD's per-task…" exclusion line.
3. Now run a real burndown to termination in the same repo, on the same config, and compare three pairs:
   - **rounds actually run** (from the trajectory report) **versus the printed `burndown.rounds`** — the run must never exceed the printed cap.
   - **the roles appearing in the run's spend report** (`reviewer-a`, `reviewer-b`, `fixer`, …) **versus the printed model table** — every role that dispatched must carry the model the table printed for it.
   - **the passes the run skipped as config-skipped** (from the run-close spend report's skip accounting) **versus the printed `burndown.stages` / `advisor.stages`** — a stage absent from the printed list must appear as config-skipped, and no other stage may.

   Any mismatch means the command and the run are resolving differently, which is the failure this case exists to catch.
4. Now exercise all three warnings, one at a time, confirming each is replayed by the command **and** that the command's warning text matches what a run emits. Each uses the user file, which the bracket already covers:
   - an **unparseable row** — set `burndown.stages` to `spec,pln` in the user file. Expected: `~/.claude/spandapowers.md: burndown.stages = "spec,pln" is unparseable, falling back`.
   - a **collapsed reviewer pair** — set `reviewer-a` and `reviewer-b` to the same model. Expected, character-for-character as a run emits it: `reviewer-a and reviewer-b both resolve to <model> — cross-model review diversity is disabled. Proceeding as configured.`
   - an **empty `*.stages` cell** — leave `advisor.stages` blank. Expected: the ordinary unparseable-row warning with an empty value, `~/.claude/spandapowers.md: advisor.stages = "" is unparseable, falling back` (an empty cell is a sub-case of that class, not a warning of its own). Confirm the command does not report the pass as disabled, and that it says the cell **falls back rather than disables**.
5. Test the scaffold overwrite guard: with `~/.claude/spandapowers.md` present and containing a value you can recognize, copy it aside (`cp ~/.claude/spandapowers.md /tmp/scaffold-guard-before.md`) and run `/spandapowers:config scaffold`. **Expected: it refuses to overwrite without explicit confirmation, and the existing file is byte-identical afterwards** — confirm with `diff /tmp/scaffold-guard-before.md ~/.claude/spandapowers.md`. Then decline the confirmation and diff again.
6. **Teardown (required):** `rm -f ~/.claude/spandapowers.md /tmp/scaffold-guard-before.md`, then close the bracket as below.

## Required: close the home-directory safety bracket

Whether or not every case above passed, finish the section by running CLOSE from the bracket at the top of this section. Then verify the machine is exactly as you found it:

```bash
ls ~/.claude/spandapowers.md.bak    # must be absent
ls ~/.claude/spandapowers.md        # present only if you had one before you started
```

If you had no user config when you began, both must now be absent. If you had one, its contents must match what it held before step 1 of the round-count override case.
