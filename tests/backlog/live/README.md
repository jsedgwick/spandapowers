# Live-session tests for the backlog feature

**These spend real money.** Each invocation runs a headless Claude session. Run them deliberately,
not in a loop.

They exist because the things they check are host judgement, not pure functions of file content:
relevance banding, "stays silent" behaviour, and whether a prompt fires at all. The mechanical
checks live in `../run-fixture-tests.sh` and are free.

## Run them from this directory, against the repo root

Every command below passes `$ROOT` as the harness's sixth argument — the working directory the
headless session runs in. **Without it the session runs in an empty temp directory** containing only
`prompt.txt`: there is no backlog to print ids from and no spec to read, so the positive assertions
cannot match and the negative ones pass vacuously. Set it once:

```bash
ROOT="$(git rev-parse --show-toplevel)"
```

The session runs with `--dangerously-skip-permissions` in that directory. Start from a clean
`git status` and check it again afterwards.

## The positive claims

```bash
# /backlog reaches the skill and prints PB ids
../../skill-triggering/run-test.sh backlog ./prompts/query.txt 3 'PB-[0-9]{4}' '' "$ROOT"
```

## The negative assertions — these matter most

The failure mode that kills this feature is noise: a supersession prompt on every plan, or three
documents surfaced for every topic. The tests worth writing are the silences.

```bash
# Zero-match query prints the honest one-liner and NOT a padded list
../../skill-triggering/run-test.sh backlog ./prompts/zero-match.txt 3 \
  'nothing in the backlog or index touches' 'PB-[0-9]{4}' "$ROOT"

# No supersession prompt on the spec -> plan chain
../../skill-triggering/run-test.sh writing-plans ./prompts/spec-to-plan-chain.txt 6 \
  '' 'supersede' "$ROOT"
```

A forbid-only assertion is only meaningful if the session could have produced the forbidden string.
For the spec → plan test that means the spec must be readable — which is exactly what `$ROOT` buys.
If you ever see that test pass in under a few turns with no file reads in the log, it did not run.

## What has and has not been run

The harness extension itself (`../../skill-triggering/run-test.sh`, the 4th/5th/6th positional
arguments) was verified **without** spending a session: `bash -n` for syntax, the usage block for
argument handling, and the assertion block exercised against a synthetic `stream-json` log covering
both a matching and a non-matching pattern plus a log containing no JSON at all. That last case
confirms the `|| true` on the `jq` pipe is load-bearing — without it a log of interleaved stderr
kills the script under `set -e` with no verdict, which is indistinguishable from a real failure.

**None of the three live tests below has been run yet.** They are written and unexecuted.

## Still to be written

These need fixture repos rather than this one, because they depend on index state:

- **No supersession prompt on the idea-doc → spec chain** — `brainstorming` passes the originating
  idea doc as predecessor. This is the case the design cycle that produced this feature would
  itself have tripped.
- **At most one supersession prompt per `register` call**, even with several strong `live` matches.
- **No document section when every document is referenced.**
- **Nothing printed on a zero-match surface** at brainstorm run-start.
- **No re-offer of a declined path whose content has not changed.**

Each needs a scratch repo with a hand-built `doc-index.md`, which is why they are not one-liners
against this tree.

### Parsing cases that moved tiers

The design spec's § "Testing" lists these under its free fixture tier. They are **parsing**, and
parsing here is done by a host agent reading `skills/backlog/SKILL.md`, not by code — so no fixture
can execute them and they belong to this tier instead. Carried here so they are not silently
dropped:

- **An escaped `\|` in a `keywords` value and in a `hook` value.** The escape rule governs both
  fields and neither is otherwise exercised.
- **The `## Declined` parse boundary** — a well-formed declined row must produce **zero** warnings.
  If the boundary is missed it reads as a malformed 5-column index row and warns on every single
  invocation, which is the most user-visible failure the feature can have.
- **A `superseded-by` chain** — followed one hop only, never resolved transitively.
- **Missing `observed:` and missing `decision:`** — read as `1 · <origin date>` and `undecided`,
  with **no warning**, since absence is normal on pre-existing entries.
- **A duplicate index line for one path** — first wins, warn naming the path.
- **Importance ordering and collapse arithmetic** — deterministic given a fixture, but only an
  agent produces the ordering, so they are asserted here rather than mechanically.

Assert these with a scratch repo plus the `expect` / `forbid` arguments
`../../skill-triggering/run-test.sh` takes as its 4th and 5th positional arguments — the
warning-count claims in particular are output-content assertions, which is precisely what that
extension exists for.
