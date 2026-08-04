# Product-advisor cross-repo evidence review

Written 2026-08-04. A transcript-level audit of every session where the product-advisor ran or
PB items were worked, across five repos: spandapowers (8 sessions), SteadyShip2 (5 heavy sessions
audited of 17), listentothese2/ltt3 (4), albumbrainz (4), spotify_history_tools + moss +
lidarr-ingest (5), rewrite (1). Plus file forensics on all four product-backlog files
(168 entries). This document is the grounding evidence for backlog-simplification work — it
supports `docs/superpowers/specs/2026-08-04-file-per-issue-backlog-design.md` and the
conversational-decision-prompts spec (worktree `feat/conversational-decision-prompts`,
session `f7511946`, spec committed, plan not yet written).

## Headline verdict

**The advisor agent and the backlog ledger earned their keep. The lifecycle machinery around
them is where every observed failure lives.** Keep the advisor and the ledger; delete the dead
lifecycle; fix three mechanics (schema authority, ID allocation, post-cycle resurfacing).

## Evidence that the advisor works (out-of-sample, real products)

- **Content quality.** SteadyShip2: "a user on four medications who takes three every single
  day scores 0% adherence" (PB-75, drove real engine work); mood-instability blindness (PB-76);
  invisible dose titrations in the prescriber PDF (PB-13); non-daily schedules making compliant
  injectable users read as non-compliant (PB-8 — shipped as two merged tranches, 387 tests).
  listentothese2: PB-0001's "wire the crudest brief→recommendation now" re-sequenced the whole
  project via a $0.96 spike ("worth every cent"); the two-listener export collision caught in
  moss forced a real schema change. Suggestions shipped **verbatim** — the off-day quiet-card
  copy "No doses due today · Lamotrigine next due Thu 30 Jul" went from advisor output to
  shipped UI word-for-word.
- **Cost.** One dispatch per pass, 43–165k tokens, 2–5 min: **4–10% of a cycle's review spend**
  (burndowns in the same runs: 0.7–3M tokens). The hidden adjacent cost is fold-in fixers
  (100–182k tokens each), which can exceed the pass that produced the idea.
- **Honest done-ledger.** Every spot-checked `done` resolution in all four repos names a real
  artifact (spec section, commit, code symbol) that exists and matches. SteadyShip2 converted
  34 of 84 entries (40%) into verifiable shipped changes.
- **User adoption.** The backlog became working vocabulary: "single review opus pass + PA sweep",
  "fix pb0012 then give cmd for instrumented pilot", "all open PB items to backlog except 0005",
  hand-committed entries (listentothese2 PB-0029). Across ~29 advisor passes: one factual error
  (PB-0022's era claim, caught in-gate, recorded as refuted), zero filler complaints.
- **Noise discipline held.** Self-pruning observed ("cross-checked prior art … which killed
  two"; "0 new — that ground is closed"). Weak tail is speculative-but-honest, not padded.

## The five antipatterns that replicate across repos

### 1. The entry schema never reaches the writer (root cause of all format drift)

The canonical entry format lives in `skills/product-advisor/SKILL.md`, addressed to the
*subagent's* dispatch context — but by the skill's own contract the **host** writes the file,
and the host only ever sees the underspecified command wrapper. Verified at albumbrainz's
file-creation moment (session `d4534750` rec 562–577): the string "PB-" had never entered the
session; the orchestrator improvised a title-keyed no-ID format. Every repo improvised
independently: `PB-0001` (spandapowers, listentothese2) / unpadded `PB-1` + bold fields
(SteadyShip2, created commit `463c9c1`) / no IDs (albumbrainz) / 16 field-set variants and an
invented `severity:` field (listentothese2). Drift caused little operational harm — hosts sniff
and match whatever format the file already has — but it silently disabled machinery (see §4).
**Fix: make the backlog file self-describing — canonical entry template in the file header,
where the actual writer demonstrably looks.** (File-per-issue's frontmatter schema is the same
fix in stronger form.)

### 2. Sequential ID allocation breaks under the real workflow

"Next = max+1 in one shared file" against parallel worktrees + concurrent sessions + a human
third writer produced **seven-plus collision events**:

- SteadyShip2: three renumber repairs (PB-15..21→22..28; PB-9..15→18..24→29..35 — renumbered
  *twice* in one cycle; PB-42/43→61/62), commits `ded6230`/`86f8642`; **one entry destroyed**
  (PB-45 referenced by PB-42/PB-46, defined nowhere — lost in renumbering); one **cross-session
  dedup failure** (main's PB-63 = worktree's PB-57, same idea, two IDs — dedup reads only the
  local file); and **one collision live as of 2026-08-04**: main PB-83–87 vs
  `.claude/worktrees/insights-ui` PB-83–87, different content, awaiting a fourth renumber.
- spandapowers: main PB-0016–0027 vs branch `idea/backlog-browsing-and-doc-tracking`
  PB-0016–0023 (different ideas, same IDs); main PB-0024–0027 vs worktree
  `feat/conversational-decision-prompts` PB-0024–0027 (ditto, live).
- spotify_history_tools: mid-session renumber ("my three additions collided … renumbering to
  PB-0016–0018"), plus a near-clobber when a second session created the file first.

Renumbering also orphans cross-references: SteadyShip2's privacy-lock spec/plan still cite the
old numbers. **Fix: kill max+1. Slug or per-file identity (file-per-issue), or merge-time
allocation.**

### 3. Batched AskUserQuestion decision gates failed on every repo they appeared

Origin of the ban: SteadyShip2 session `3cf7e0a8`, 2026-08-04 04:16 — "ask as prose, make a
memory of never using AskUserQuestion", after a stacked widget lost its referent across a
multi-hour gap ("1 what offer?"). Earlier: 4 of 7 widgets rejected/overridden in the advisor's
own design session (`abf90f8d`); 8 of 10 gates rubber-stamped "(Recommended)" in the
chunk-reviews cycle; two sweeps rejected in a row on 2026-08-03 ("let's just skip the decision
widget and walk thru one by one"); one widget stalled a pipeline seven days. The richest gate
decisions in the corpus were free-text one-liners: "fold in 2, 3, 4"; "fold in pb-6, pb-7,
backlog 8, subagent execute"; "1 and note the EARLIEST med plural if tied next due". The
conversational replacement is specced (worktree above) but **not implemented**, and its own
first live walk showed the next hazard: ~3k-char explainers answered with "2" — explainer
length must scale to stakes. Also unfixed there: the scope-hint option-set rule survives into
the new spec, yet **every fold-in ever accepted was `backlog`-scoped** — the sanctioned option
sets forbade the outcome users chose every time (100% deviation rate).

### 4. Half the lifecycle is dead code; the half users need doesn't exist

- **`promoted-now` launch check: fired zero times across five repos, ever.** Every promotion
  got downgraded to "later" (which the check cannot see); in albumbrainz the improvised schema
  cannot even contain the string, yet three later sessions dutifully ran the grep.
- **`observed:` counter: never adopted anywhere.** 0 entries carry it in all four repos
  (including spandapowers itself, 0/27) — the re-observation mechanism has never fired, and a
  whole feature (backlog ordering) was built sorting on the absent field.
- **impl-stage pass: mostly never fires.** Ran in ~1 of 6 eligible cycle-ends; users take
  manual control of merges ("merge what you have to main so i can test") and the pass silently
  vanishes. The spandapowers SDD run (`2a37fd96`) paid all advisor pre-flight and died at Task
  6/14 before the pass.
- **What's missing instead: post-cycle resurfacing and capture.** ~19 open items across two
  repos were never shown to the user again after their cycle closed; spotify's backlog untouched
  since Jul 27 despite Aug 3–4 work; albumbrainz sealed since Jul 26. Advisor-shaped user
  feedback ("focus on ux from the beginning - this should all be 1. usable and 2. pretty")
  arrived as a frustrated message with no route into the backlog; PB-0024 (spandapowers) was
  hand-authored for the same reason. `/backlog` (shipped 2026-08-04) and PB-0007's
  promoted-with-reduced-scope capture path ("just maybe llm call to assimilate it with other
  PBs", decided in `f7511946`, **decision uncommitted in the worktree**) are the right two
  replacements.
- **Graveyard rates among open items:** SteadyShip2 62%, listentothese2 ~66%, albumbrainz ~83%
  never touched after creation. spandapowers is nominally 0% only via bulk "kept-open" sweep
  stamps. This is the write-only inbox PB-0001 predicted on day one.

### 5. Status vocabulary too small for reality

Both heavy repos independently invented partial-resolution states: "partly closed elsewhere"
(SteadyShip2 PB-45's neighbor), "partly mitigated (grammar.test.ts)", "display-half folded"
(listentothese2 PB-0036). Not drift — a missing word. Related: spandapowers PB-0023 (delivery
recording, now specced) exists because `done` means "specced", not "shipped".

## Ceremony findings (secondary but consistent)

- ~3,400 lines of specs/skills/agent prose govern a 225-line backlog in spandapowers; the
  parent skills carry ~55 more lines of backlog bookkeeping each session.
- Flat-rate ceremony regardless of change size — PB-0024's own title ("the pipeline has one
  gear") — is user-felt: "this whole chat is really a small ux change" cost 8 burndown rounds /
  1.56M tokens and still didn't converge; chunk-reviews cost 5.6M tokens for two documents,
  then died at Task 6/14 on a cost question its own spec §8 had answered.
- The `/product-advisor` command wrapper always injects the standalone-run text even for
  pipeline passes; every session disclaims it ("The loaded text describes the standalone
  variant; this is the impl-stage pass").
- Advisor dispatch reliability: two passes died mid-run (session limit, API close after
  639s/126k tokens); resume cost is unrecorded.

## Provenance note

The user asked for two things at design time (`abf90f8d`, 2026-07-24): a product-lens reviewer,
and "don't rely on the user manually doing anything with backlog." Essentially the entire
tracker apparatus — IDs, statuses, decision states, dedup normalization, commit-ownership
matrix, sweeps, triage modes — was assistant-proposed or back-filled by burndown reviewers,
ratified with one-word approvals. The schema was never a user decision; it should not be
defended as one.

## The shoehorn question

Yes, it is an issue tracker — but not a vanity one: it is load-bearing cross-session product
memory the user demonstrably drives by ID, with an honest done-ledger and a 40% conversion rate
at its best. It is failing at exactly the three points where tracker-ness is genuinely hard —
ID authority, concurrent writes, post-cycle visibility. The choice is not tracker-vs-no-tracker;
it is real mechanics for those three (self-describing format / file-per-issue, collision-proof
identity, `/backlog` + capture as the resurfacing surface) versus continuing to carry ceremony
that pretends to solve them (launch checks, observed counters, decision-state taxonomy,
auto-impl passes).

## Recommended actions (state as of 2026-08-04)

1. **Reconcile live ID collisions before merges:** SteadyShip2 main vs `insights-ui` worktree
   (PB-83–87 both sides); spandapowers main vs `feat/conversational-decision-prompts` worktree
   (PB-0024–0027 both sides, plus PB-0007's uncommitted promotion decision).
2. **Resume session `f7511946`** to finish the advisory walk (2 items), commit its backlog
   decisions, and plan/implement conversational decision prompts — folding in the scope-hint
   option-set fix (one bullet) and stake-scaled explainer length.
3. **Execute file-per-issue** (`2026-08-04-file-per-issue-backlog-design.md`) — it is the
   structural fix for §1 and §2 and the edit-clobber class.
4. **Delete dead machinery** in the same pass: the `promoted-now`-only launch check (make
   `/backlog` the resurfacing surface, or have the check read `promoted` too), the `observed:`
   field and its ordering role, and auto-impl-stage passes (make impl/finishing offer the pass
   instead of mandating it).
5. **Ship the lightweight capture path** (PB-0007 as re-scoped: one assimilation call, no
   ceremony).
6. **Add a partial-resolution status word** (or free-prose status suffix, which is what users
   already do).
