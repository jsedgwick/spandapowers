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

## Deep dive: listentothese2 (the best-case lab, audited exhaustively)

All 15 session files across four project dirs plus full git archaeology of the backlog
(26 commits, per-entry reconstruction) and a cross-transcript reference census of all 47
pre-2026-08-04 entries. LTT2 is the healthiest backlog of the five repos, which makes its
failure modes the load-bearing ones.

- **Entry lifecycle is same-day or never.** Of 15 entries ever touched after minting, 10
  were last touched the day they were born (median 0 days). 32/47 never edited post-mint;
   11 open entries never *mentioned* again in any session. The dead cohort is precisely
  the 2026-07-27 mid-day hand-logged batch. All 8 `done` closures were fold-into-spec —
  4 minted *already done* inside spec commits. The backlog has never driven a standalone
  implementation except the PB-0001 spike, which itself never closed PB-0001.
- **Two backlogs share one file.** Advisor-format strategic entries vs hand-logged
  debugging observations (the inline `**status:** · **severity:**` cohort, PB-0012–0017,
  0027, 0029, 0030, first appearing 2026-07-26 commit `3738cf1`). The hand-logged
  bug-shaped cohort is most of the dead pool — the product backlog got used as a general
  work tracker, and those entries have no consumption moment.
- **The impl-stage pass DID fire here — because of sequencing.** Session `2774a9b6`
  dispatched it concurrently with the impl burndown, *before* the user's "merge". Output
  PB-0040–0043, all grounded in the first real run's forensics; the highest conversion on
  record (PB-0040 fixed within days by the parallel main-repo session; PB-0044 became the
  next cycle's centerpiece). Advisor-before-finishing is the structural fix for the
  dead-letter impl pass.
- **The pen is contested, with consequences.** The impl dispatch ordered the advisor to
  append the backlog itself; the spec-stage advisor refused, citing its agent definition,
  and the orchestrator hand-appended via heredoc; the plan-stage dispatch pre-emptively
  said "you edit nothing" — and its two "PB-0048+" suggestions were never appended at all
  (routed into the plan; the IDs were later claimed by unrelated entries). Skill text and
  agent frontmatter disagree about who holds the pen, and entries fall through the gap.
- **Side-effect minting obscures provenance.** 16 of 47 entries were minted inside
  `spec:`/`plan:`/`test:`/`chore:` commits; one advisor batch physically landed in a hand
  commit with its describing message on the *next* commit; one commit message cites
  PB-0029 while minting PB-0031. One true ID collision (PB-0018 minted twice) was
  self-repaired in 10 minutes.
- **Engagement is back-loaded and conversational.** The user typed IDs for 14 of the last
  16 entries vs 8 of the first 31. The conversational gate walks (origin of
  "present these conversationally not with a picker", session `2774a9b6` line 1925,
  2026-08-04) produced the richest decision rationale in any repo — including a refutation
  ("no the gate is good i wa just tabbed away") recorded verbatim into the entry.
- **Launch checks fire, cost ~one grep, and have never had anything to offer** (three
  sites verified; zero `promoted-now` items have ever existed in this repo). LTT2's
  decisions are all `kept-open`-with-rationale — the promoted-now mechanism is unused even
  in the best-case repo.

## Driver confusion and wrong-order work

A second targeted sweep of the same transcript corpus (four hunters, one per repo family)
looked for the mirror-image failure class: moments where **James, the driver**, loses state
or does work in the wrong order. ~45 incidents catalogued with verbatim quotes and
timestamps; the patterns below each name the missing state-surface and the measured cost.
Incident-level detail lives in the four agent reports; the strongest exemplars are cited
inline.

### Pattern 1 — Decisions and progress live only in chat scrollback, so gaps kill them

- A pending AskUserQuestion sat unanswered for **6 days 22.7 hours** (chunk-catalog
  execute-the-plan gate, 03843f60, answered 2026-08-03) — nothing outside that tab's
  scrollback showed a decision was pending.
- After a 6-day gap: "GIVE exact command sequence after existing this chat to resume" —
  and the plan showed **0 of 76 checkboxes ticked with Tasks 1–3 complete**; a fresh
  session would have redone three tasks (41195ac7). This is PB-0023's delivery-recording
  case observed live.
- After a 40-hour gap: "fold in pb-6 and subagent execute" — PB-6 had shipped; then
  "merge then PB-9/12/14" re-requested a merge announced in the message directly above
  (SteadyShip2 a18796b2).
- "1 what offer?" — the "offer" was the driver's **own fold-in**, made 3h41m and one
  11-round burndown earlier (SteadyShip2 3cf7e0a8). "what gate?" — the driver's own
  commissioned centerpiece, re-explained twice 7 days apart (listentothese 2774a9b6).
- The rewrite brainstorm: **3h14m of locked decisions, zero bytes ever written to disk**;
  `/Users/james/rewrite` is still empty. Session abandoned mid-question; resuming means
  re-deriving from raw JSONL.
- Missing surface: persisted pending-decisions register; execution state in the artifact
  (delivery recording); a durable current-state/next-actions line. The reactive
  compensations already invented — `.resume.md` briefs, mid-brainstorm handoff docs,
  memory files — are this surface being hand-built per incident.

### Pattern 2 — Out-of-order work: deciding late what was answerable early

- The chunk-reviews feature was abandoned at Task 6 of 14 on a cost question **the spec's
  own §8 had answered on 2026-07-27** — the driver approved the spec without the cost
  verdict ever being put in front of him as a decision (2a37fd96). The definitional pivot
  ("chunking should be about components") came at Task 6; `component` appeared zero times
  in spec, plan, or skill.
- The calm-theme palette ruling was made **through a text widget mid-burndown**; the
  driver first saw the rendered result 10 minutes after merging the 12-task cycle, and
  spent the rest of the day on a second cycle redoing it ("the layout and coloring
  renders a bit... monochrome", SteadyShip2 2d176ed2). Wrong-order caused by deciding
  visuals without a visual.
- The moss demo hand-hack ("i just reallly want to demo moss, so lets do my thing first")
  broke 3 tests, shipped a wrong Python floor, and spawned three debugging sessions —
  while the 39-task plan containing the same capability was at Task 3. The lidarr
  `quick_add.py` one-off (built in 2m12s) invalidated the formal plan's cold-start ground
  truth: "Task 16 would have reported a false blocking bug."
- Mid-cycle incremental merges ("merge what you have to main so i can test") exist
  because **main is the only surface the driver can put on his phone** — and one such
  merge shipped a cross-cycle regression to the device ("when i open the app from a
  reminder i get stuck on the privacy cover"): two concurrent cycles touched app-launch
  behavior and "neither cycle's spec mentions the other."
- Missing surfaces: decision-relevant evidence replayed at the gate that commits to it
  (cost tables, rendered visuals, demo-readiness vs plan position); branch-testability
  without merging.

### Pattern 3 — Driver-initiated concurrency with no cross-session surface (the multiplier)

The single largest failure class. Every ID collision in this document, plus:

- **The same 11-task albumbrainz plan executed by two sessions at once** — Tasks 1–3
  implemented and double-reviewed twice, two definitions of the same function in one
  file, an explicit plea ("please close one of the two sessions before either continues")
  that went unheeded, a 13.8GB parquet corrupted by a mid-write kill, and the monthly
  spend limit hit mid-duplication.
- **A 22-commit merge onto the wrong branch** — the main checkout was sitting on another
  session's active branch (lidarr session, spotify repo).
- The same `demo.sh` bug pasted into **two fresh sessions 76 seconds apart** and fixed
  twice, uncoordinated; peak ~6 live sessions in one repo family.
- A spec's evidence base invalidated **mid-burndown** by the driver's other session's
  commits — including an H-severity "delete runs.db" instruction that would have
  destroyed a live parked run, caught only by a reviewer independently re-measuring
  (listentothese 2774a9b6 / 728fcbee).
- Sessions cannot tell the driver and his other sessions apart ("James added PB-0029 and
  PB-0030 in parallel" — it was his other session), and the driver cannot tell his
  sessions apart ("whats your session number" asked in both of two concurrent sessions;
  a shell command typed into a chat; "sorry i meant look at this / cd
  /Users/james/spotify_history_tools").
- **The driver is the only message bus**: hand-carried heads-ups between sessions,
  transfer prompts ("wquikly turn this into a transfer prompyt so the other one can pick
  it up"), one session committing another session's work product, and — the failure mode
  when ferrying is missed — one session spending 20 minutes designing scope belonging to
  a sibling thread ("reminders being worked on IN A sepwarate thread plz focus on
  insights").
- This session's own contribution: a live PB-0028 collision (analysis session vs
  file-per-issue gate, both minting PB-0028 within minutes on 2026-08-04; repaired at
  774be1d). The phenomenon reproduced *inside the analysis of the phenomenon*.
- Missing surfaces: atomic ID allocation; a cross-session registry of in-flight cycles,
  branches, dirty files, and pending gates; run/process ownership ("which session owns
  this pod/server/file").

### Pattern 4 — Instructions re-stated because persistence is invisible

- "No Fable" was re-typed on **at least five surfaces across three repos in one day** —
  after the enforcing hook already existed. In-flight sessions kept dispatching Fable up
  to 3h08m after the global fix, so the driver kept re-issuing defensively ("dont
  forget, no fable" — third time in one session).
- "how did i save this?" — answer, after a full config hunt: **nowhere**. The driver
  demonstrably cannot distinguish persisted config from same-session conversational
  constraints; the spandapowers `config` skill with provenance existed and was never
  invoked.
- Reviewer-budget preferences ("opus/sonnet, max 4 rounds") re-typed from scratch in
  three sessions across two repos in ~26 hours. The no-pickers instruction was stated at
  least three times and memorialized twice (a duplicate memory the assistant later had
  to consolidate).
- Missing surface: visible resolved-config-with-provenance at run start (exactly the
  feature 81920ed1 was building while exhibiting the failure), plus propagation of new
  standing instructions into already-open sessions.

### Pattern 5 — Driver absence is unmodeled

One unobservable fact — "is the driver looking?" — produced four distinct costs: a
41-minute gate silence misread as decision ambiguity and minted as a backlog item
(PB-0041, resolved "no the gate is good i wa just tabbed away"); a 44-minute stall on a
4-item decision batch; a background cascade that "sailed through decision points you were
supposed to get" while the driver live-tested in a browser; and runs parked indefinitely
at gates ($0.197 stranded at `awaiting-confirm` since 2026-08-03, blocking a task that
would delete it). PB-0002 (resume) and PB-0003 (signal the developer) are this pattern's
oldest open entries — filed 2026-07-24, kept-open twice, and the evidence has only
compounded since.

### What the confusion evidence demands

Almost every missing surface above already has an open artifact waiting on it — the
driver-confusion corpus is the demand signal for the existing queue: delivery recording
(PB-0023, specced) for execution state; file-per-issue (specced) for ID atomicity;
conversational prompts (specced) for decision context; PB-0002/PB-0003 for absence and
resume; PB-0026 for transfer prompts; `/backlog` for the pending-decision register. The
two genuinely new demands: a **cross-session registry** (in-flight cycles, branches,
dirty expensive files, pending gates, session identity — the driver himself proposed it:
"is this perhaps an oppurtunity to write a session management plugin"), and
**gate-time evidence replay** (cost tables, rendered visuals) so approvals are made
looking at what they commit to.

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
