---
name: brainstorming
description: "You MUST use this before any creative work - creating features, building components, adding functionality, or modifying behavior. Explores user intent, requirements and design before implementation."
---

# Brainstorming Ideas Into Designs

Help turn ideas into fully formed designs and specs through natural collaborative dialogue.

Start by understanding the current project context, then ask questions one at a time to refine the idea. Once you understand what you're building, present the design and get user approval.

<HARD-GATE>
Do NOT invoke any implementation skill, write any code, scaffold any project, or take any implementation action until you have presented a design and the user has approved it. This applies to EVERY project regardless of perceived simplicity.
</HARD-GATE>

## Anti-Pattern: "This Is Too Simple To Need A Design"

Every project goes through this process. A todo list, a single-function utility, a config change — all of them. "Simple" projects are where unexamined assumptions cause the most wasted work. The design can be short (a few sentences for truly simple projects), but you MUST present it and get approval.

## Checklist

You MUST create a task for each of these items and complete them in order:

**Run-start config resolution (precondition).** This skill is the top-level entry for its stage, so it owns *resolution*. Before any dispatch:

   a. Resolve both config sections across all three layers in precedence order **user > project > shipped** — `~/.claude/spandapowers.md`, then `<repo>/.spandapowers/config.md`, then `<plugin-root>/config/spandapowers.md`. Locate `<plugin-root>` in this order: **(a)** the **grandparent of this skill's own base directory**, when the harness states that directory at invocation (the Claude Code mechanism, confirmed in `docs/superpowers/plans/2026-07-27-environment-findings.md`); **(b)** when the harness states no base directory, resolve **`../../config/spandapowers.md` relative to the skill file's own directory** — a skill lives at `<plugin-root>/skills/<name>/SKILL.md`, so the plugin root is exactly two directories above it, and the config file is `config/spandapowers.md` beneath that root — because this plugin ships to harnesses that do not announce one, and config is a hard dependency on all of them; **(c)** only when both fail, apply the failure rule that follows. There is no environment variable to read for it, and a **guessed absolute path** is never an acceptable substitute — (b) is a relative resolution from a known anchor, not a guess. Fallback is per row. If the **shipped** file cannot be read by either (a) or (b), fail loudly naming the expected path and dispatch nothing. **A row that is present but unparseable in the *shipped* file is equally fatal — fail loudly naming the key and the file, and dispatch nothing.** It is not a fallback: there is no layer beneath it to fall back to.
   b. **Warn on every fallback, in the optional layers.** A row that is present but unparseable in the user or project file emits one line naming the key and its originating file — `<file>: <key> = "<value>" is unparseable, falling back` — and then falls back to the next layer. A *missing* row does **not** warn: absence from a partial file is normal. This is the same warning `/spandapowers:config` replays, and its text must match that command's.
   c. Hold the result as `resolved_config` for the whole run. Nothing re-reads the files mid-run.
   d. **Compare the resolved `reviewer-a` and `reviewer-b`. If they are equal, emit one warning:** `reviewer-a and reviewer-b both resolve to <model> — cross-model review diversity is disabled. Proceeding as configured.` This step is the **only** site that check lives at.
   e. Forward `resolved_config` to every skill you dispatch that consumes a config key — `burndown-reviews`, `product-advisor`, `delegating-research-spikes`, `backlog`. Dispatches that consume no key get nothing.

**Burndown intent detection (precondition).** Before starting any checklist step, determine the user's intent for the burndown review this run: `skip` on a clear skip intent (e.g. "skip the burndown for this one"); `force` **only** on an explicit affirmative instruction (e.g. "run the burndown on this"); otherwise `unset`. Treat ambiguous intent ("maybe skip it") as `unset` — the conservative default is not a skip. Pass the value as `burndown_intent`. (Same wording is used in writing-plans and subagent-driven-development to keep the contract consistent across all three parent skills.)

**Product-advisor intent detection (precondition).** Independently of `burndown_intent`, determine the user's intent for the product advisor this run: `skip` on a clear skip intent (e.g. "skip the product advisor", "no product ideas this run"); `force` **only** on an explicit affirmative instruction (e.g. "run the product advisor on this"); otherwise `unset`. Use the same detection discipline as `burndown_intent` (ambiguous intent = `unset`, never a skip). Pass the value as `advisor_intent`. A user may skip one review and keep the other — the two flags are independent.

**Promoted-now launch check (run start, precondition).** At the start of this run, read `docs/superpowers/product-backlog.md` for `promoted-now` items (not relevance-filtered). If any exist, offer to launch one now in a **single conversational message** (one decision, not an item walk): up to 3 items (oldest by origin date), each with a one-to-two-line explainer (what it is, why it was promoted, when), numbered `1..N`, with "continue with the original request" as the last numbered option and the **stated default**. A bare digit answers; a reply aimed at the offer but unreadable as a pick resolves to the default; a reply aimed at the agent is handled first and the offer re-made. On a pick, invoke `brainstorming` for that item as the top-level cycle, passing its `PB-NNNN` **and** capturing *this* run's own original invocation (skill + one-line topic) to pass as the `deferred-request` — so launching a promoted item never silently drops the user's original request. On the continue option, proceed.

**Top-level detection.** The check fires ONLY on a user-initiated top-level run. SKIP it entirely when any of the three suppression signals (passed as invocation parameters) is present: (a) this skill was invoked as a downstream transition/sub-step of another Superpowers skill (e.g. brainstorming→writing-plans, writing-plans→SDD); (b) the run carries a `Promoted-from: PB-NNNN` (recursion carve-out); (c) the run carries a one-shot `resume-skip` marker. See spec § "When the launch check runs (top-level detection)" in `docs/superpowers/specs/2026-07-24-self-actuating-backlog-design.md`.

This check is INDEPENDENT of `advisor_intent` — it is user-invited follow-through on an earlier "brainstorm now" choice, not an advisory prompt, so `advisor_intent == skip` does not suppress it. Full detail: spec § "Own-brainstorm → now" mechanics.

**Topic surfacing (run start, precondition).** After the `promoted-now` launch check resolves —
order matters, because launching a promoted item changes the run's topic — invoke the `backlog`
skill in `surface` mode with the run's topic **and `resolved_config`** (the same value you forward
to every other config-consuming dispatch, per precondition (e) above — `surface` reads
`backlog_surfacing` from it and must never re-resolve it), unless `backlog_surfacing` resolves to
`disabled` or a suppression signal applies (the per-signal table lives in `skills/backlog/SKILL.md`
§ "Suppression, stated signal by signal"; the launch check's skip list is **not** inherited
wholesale). It prints at most 3 documents and 3 items, or nothing at all on no match, and may ask
one item-link question and one document-read offer. On yes to the former it sets `PB-NNNN` in run
state; on yes to the latter it reads that one document. It writes no file. Zero dispatch:
`surface` is host reasoning, not a `Task` call, so precondition (e)'s forwarding rule applies
without the dispatch count moving.

**One activation line, once.** Self-registration only ever indexes documents written *after*
install, and everything that pre-dates it reaches the index solely through `/backlog`'s reconcile
backfill — a command nothing in the flow otherwise mentions. In a repo that already has documents,
which is every repo this feature was measured in, that leaves it inert until the user independently
discovers the command. So: when surfacing runs, finds **nothing**, and `doc-index.md` is absent or
holds fewer rows than there are indexable documents, print one line —
`no document index yet; /backlog will build one` — and record the decline exactly as reconcile's
`## Declined` block records its own, so it is never printed twice. One line, on one run, at the
moment the user is most likely to want prior art.

1. **Explore project context** — check files, docs, recent commits
2. **Offer visual companion** (if topic will involve visual questions) — this is its own message, not combined with a clarifying question. See the Visual Companion section below.
3. **Ask clarifying questions** — one at a time, understand purpose/constraints/success criteria
4. **Propose 2-3 approaches** — with trade-offs and your recommendation

   **Mid-brainstorm de-risk (high-risk/unknown only).** If the design hinges on
   consequential unknowns that can't be resolved without deep investigation —
   reading/running/verifying more than fits comfortably in this session's context,
   and separable from the design dialogue — invoke
   **REQUIRED SUB-SKILL:** Use spandapowers:delegating-research-spikes to delegate a
   rigorous background spike — pass it `resolved_config` (the sole source of the
   `research-delegate` model) and `burndown_intent` (which it forwards into its own
   host burndown) — then fold its findings back here and continue. This is
   an *interior* branch, not the terminal transition: after the spike, the
   brainstorm still ends by invoking writing-plans (the invariant holds).
5. **Present design** — in sections scaled to their complexity, get user approval after each section
6. **Write design doc** — save to `docs/superpowers/specs/YYYY-MM-DD-<topic>-design.md`, invoke the `backlog` skill in `register` mode for that path (passing the originating idea or handoff document as `predecessor path` when this run was seeded from one, else *none*, and `resolved_config`, from which `register` reads `backlog_registration`), and commit — the index line rides this commit, no new commit is created
7. **Spec self-review** — quick inline check for placeholders, contradictions, ambiguity, scope (see below)
8. **Burndown review pass (NEW)** — if `burndown_intent == skip` (re-check intent here; last-write wins), skip this step. Otherwise:
   1. Write `<artifact_basename>.context.md` alongside the spec containing a best-effort summary of the user's original request, locked-in design decisions, and explicit non-goals (sections may be empty if not produced during the brainstorm). If this run was launched carrying `Promoted-from: PB-NNNN` **or has a `PB-NNNN` set in run state by run-start topic surfacing**, write that as a `Promoted-from: PB-NNNN` line in this file; if a `deferred-request` was passed in, write it as a `deferred-request:` line — both are read back at the convergence hook (step 10).
   2. Confirm the file was actually created before invoking burndown-reviews: `[ -f <artifact_basename>.context.md ]`. If the file is missing, write a minimal placeholder ("(no context captured)") rather than passing a non-existent path to burndown-reviews — a missing predecessor file would silently fail at reviewer dispatch.
   3. Invoke the `burndown-reviews` skill with `stage=spec`, `artifact_path=<spec path>`, `predecessor=<context file path>`, `burndown_intent=<the detected intent>`, and `resolved_config`. Wait for the loop to terminate. The loop's trajectory report goes to the user as part of its return.
9. **Product advisory pass (NEW)** — if `advisor_intent == skip` (re-check intent here; last-write wins), skip this step. Otherwise invoke the `product-advisor` skill with `stage=spec`, `artifact_path=<spec path>`, `backlog_path=docs/superpowers/product-backlog.md`, `origin_ref=<spec name>`, `advisor_intent=<the detected intent>`, and `resolved_config`. It returns product suggestions (or "no suggestions") plus an eligibility list (prompt bucket + mention bucket). Hold that eligibility list for the user-review gate (next step): the gate drives one decision question per eligible (prompt-bucket) item per the self-actuating-backlog spec § "The decision question sets", and mentions the mention-bucket items without prompting. Do NOT add a second pause — the decision questions ride the existing spec-review gate. **Exclude a surfacing-linked `PB-NNNN` from that list.** If run-start topic surfacing linked this run to an entry, that entry is already bound to this run's outcome and the close-out at step 10 owns it. Leaving it in the list would let a "keep open" or "dismiss" answer at the gate be overwritten moments later by the close-out flip. `product-advisor`'s own eligibility computation is untouched — the exclusion is a fact about this run, not about the entry.
10. **User reviews written spec** — ask user to review the spec file before proceeding

    Each eligible item's choice is applied **immediately, as the walk reaches it** — the transition and any fold-in edit land before the next item is presented (per the conversational decision contract in the User Review Gate section below); the backlog commit still happens once, after the walk. The FULL decision-outcome set (authoritative table: the self-actuating-backlog spec § "The decision question sets"): fold-in → `status → done` (`resolution: folded into <spec>`) and apply the fold-in edit to the spec; keep-open → `decision → kept-open · <date>` (stays `open`); own-brainstorm → `decision → promoted-now · <date>` ("now") or `promoted · <date>` ("later"), stays `open`; dismiss → `status → wontfix` (`resolution:` the user's reason); defer/undecided ("Ask me later", or a reply that engages the item but is non-committal or unreadable as a choice; "defer the rest" defers every remaining item) → no-op, the item's existing `decision:` value is unchanged. Then, only if `docs/superpowers/product-backlog.md` exists and is dirty — whether from an advisor append *or* from your own status transitions just above (a `wontfix`/`done` change on a resurfaced idea dirties the file even when nothing new was appended) — stage and commit it, together with any accepted fold-in spec edits, or on its own. On any of **three** cases nothing was written, so skip the commit: a `No suggestions.` run; an intent skip (`advisor_intent == skip`); or a **config-gated skip**, where the invoked skill returned its "skipped by config" notice because the stage is not in `advisor.stages` (there is nothing to stage, and a bare `git add`+`git commit` would error or make an empty commit). Finally, report the advisor's result line to the user with the fold-in count filled in — `product-advisor: spec, {n} new, {m} resurfaced, {k} folded in` — using the `{n}`/`{m}` the skill returned and the `{k}` you resolved at the gate (this completes the skill's step-7 reporting contract, which leaves `{k}` to the parent). On a config-gated skip, report the invoked skill's "skipped by config" notice **verbatim, in place of the counted result line** — invent no counts, drive no gate questions, attempt no backlog commit.

    **Promotion close-out + resume offer (promoted launches only).** This spec's convergence (spec written, committed, and gate-approved) is also the close-out hook for a promoted launch — no new pause is added. **Context-file existence guard:** the context file is normally created by the burndown pass (step 8), which is skipped when `burndown_intent == skip` **or when the burndown was skipped by config** — so when this run carries `Promoted-from:` or a `deferred-request` — **or has a `PB-NNNN` set in run state by run-start topic surfacing** — and the context file does not exist, first create `<artifact_basename>.context.md` minimally to hold those lines, before convergence; otherwise the close-out flip and resume offer silently never fire. Then: if this run carries `Promoted-from: PB-NNNN` **or has a `PB-NNNN` set in run state by run-start topic surfacing**, flip that backlog entry `open → done` — with `resolution: promoted → spec at <path>` for a promoted launch, or `resolution: linked at brainstorm start → spec at <path>` for a surfacing-linked run, since nothing promoted the latter; the run found it — (fold it into the backlog commit above). If a `deferred-request:` line was captured, at this same hook offer: "Resume what you originally started: '<deferred request>'?" — on yes, re-invoke the captured skill (which may be `brainstorming`, `writing-plans`, or `subagent-driven-development`) with the captured topic as the next top-level cycle, **passing the one-shot `resume-skip` marker** on the re-invocation so the resumed run skips its own run-start launch check once (all three skills honor the marker; spec § "Resuming the deferred request"); on no, drop the line.

11. **Run-close spend report** — emit it here, after the user-review gate resolves and **before**
    the terminal transition below, which begins its own run. This is a checklist item like any
    other: complete it before item 12, or the report is never emitted at all. Emit:

    a. **By pass/stage** — dispatch count, wall-clock and tokens for each pass this run actually
       ran (burndown, advisor, research spike) and stage. Take the figures from each dispatch's
       usage block (`subagent_tokens`, `duration_ms`).
    b. **Per-role table for the roles this skill dispatched** — `advisor` and `research-delegate`,
       and only those: brainstorming dispatches no `implementer` and no `task-reviewer`, so those
       rows have no source here and are **omitted, not emitted empty**. The burndown's own three
       roles are **not** repeated either: they appear as a single burndown pass total pointing at
       the trajectory report's per-role table. Between them the two tables cover every role this
       run dispatched; no figure appears on both.
    c. **Rounds actually run versus the configured cap** — e.g. "burndown converged at round 3 of
       7 (saved 12 dispatches)". Early convergence is the single largest saving available and is
       otherwise invisible.
    d. **Which passes were skipped and why** — distinguishing **intent-skipped** ("skip the
       burndown" this run) from **config-skipped** (the stage is not in `*.stages`). Different
       user actions with different fixes: one recurs by default, the other was a one-off.

    **Never estimate.** No currency figure is reported — the usage block returns one
    undifferentiated token total with no model attached, so cost can only be derived, not
    measured. If a cost figure is ever shown it must be **visibly labelled an estimate**. If a
    build stops returning the usage block, say token figures are unavailable rather than silently
    omitting them.

    **No cross-run persistence.** Each run reports its own spend and nothing more; a feature cycle
    is three separate runs. The cycle-level figure is available from `/spandapowers:config`, which
    predicts it before the cycle starts.

12. **Transition to implementation** — invoke writing-plans skill to create implementation plan. When invoking `writing-plans`, mark the invocation as a **downstream pipeline transition** (suppression signal (a), passed as an invocation parameter) so writing-plans' run-start `promoted-now` launch check is suppressed — per the self-actuating-backlog spec § "When the launch check runs (top-level detection)".

## Process Flow

```dot
digraph brainstorming {
    "Explore project context" [shape=box];
    "Visual questions ahead?" [shape=diamond];
    "Offer Visual Companion\n(own message, no other content)" [shape=box];
    "Ask clarifying questions" [shape=box];
    "Propose 2-3 approaches" [shape=box];
    "Delegate research spike\n(if high-risk unknowns)" [shape=box];
    "Present design sections" [shape=box];
    "User approves design?" [shape=diamond];
    "Write design doc" [shape=box];
    "Spec self-review\n(fix inline)" [shape=box];
    "Burndown review pass" [shape=box];
    "Product advisory pass" [shape=box];
    "User reviews spec?" [shape=diamond];
    "Run-close spend report" [shape=box];
    "Invoke writing-plans skill" [shape=doublecircle];

    "Explore project context" -> "Visual questions ahead?";
    "Visual questions ahead?" -> "Offer Visual Companion\n(own message, no other content)" [label="yes"];
    "Visual questions ahead?" -> "Ask clarifying questions" [label="no"];
    "Offer Visual Companion\n(own message, no other content)" -> "Ask clarifying questions";
    "Ask clarifying questions" -> "Propose 2-3 approaches";
    "Propose 2-3 approaches" -> "Delegate research spike\n(if high-risk unknowns)" [label="high-risk unknowns"];
    "Delegate research spike\n(if high-risk unknowns)" -> "Propose 2-3 approaches" [label="fold findings back"];
    "Propose 2-3 approaches" -> "Present design sections";
    "Present design sections" -> "User approves design?";
    "User approves design?" -> "Present design sections" [label="no, revise"];
    "User approves design?" -> "Write design doc" [label="yes"];
    "Write design doc" -> "Spec self-review\n(fix inline)";
    "Spec self-review\n(fix inline)" -> "Burndown review pass";
    "Burndown review pass" -> "Product advisory pass";
    "Product advisory pass" -> "User reviews spec?";
    "User reviews spec?" -> "Write design doc" [label="changes requested"];
    "User reviews spec?" -> "Run-close spend report" [label="approved"];
    "Run-close spend report" -> "Invoke writing-plans skill";
}
```

The graph intentionally shows the core flow only — the run-start promoted-now launch check (precondition, above) and the promotion close-out / resume offer (step 10) are omitted for readability.

**The terminal state is invoking writing-plans.** Do NOT invoke frontend-design, mcp-builder, or any other implementation skill. The ONLY skill you invoke after brainstorming is writing-plans.

## The Process

**Understanding the idea:**

- Check out the current project state first (files, docs, recent commits)
- Before asking detailed questions, assess scope: if the request describes multiple independent subsystems (e.g., "build a platform with chat, file storage, billing, and analytics"), flag this immediately. Don't spend questions refining details of a project that needs to be decomposed first.
- If the project is too large for a single spec, help the user decompose into sub-projects: what are the independent pieces, how do they relate, what order should they be built? Then brainstorm the first sub-project through the normal design flow. Each sub-project gets its own spec → plan → implementation cycle.
- For appropriately-scoped projects, ask questions one at a time to refine the idea
- Prefer numbered options when possible (pros and cons per option, recommendation with reasoning), but open-ended is fine too
- Only one question per message - if a topic needs more exploration, break it into multiple questions
- Focus on understanding: purpose, constraints, success criteria

**Exploring approaches:**

- Propose 2-3 different approaches with trade-offs
- Present options conversationally with your recommendation and reasoning
- Lead with your recommended option and explain why

**Presenting the design:**

- Once you believe you understand what you're building, present the design
- Scale each section to its complexity: a few sentences if straightforward, up to 200-300 words if nuanced
- Ask after each section whether it looks right so far
- Cover: architecture, components, data flow, error handling, testing
- Be ready to go back and clarify if something doesn't make sense

**Design for isolation and clarity:**

- Break the system into smaller units that each have one clear purpose, communicate through well-defined interfaces, and can be understood and tested independently
- For each unit, you should be able to answer: what does it do, how do you use it, and what does it depend on?
- Can someone understand what a unit does without reading its internals? Can you change the internals without breaking consumers? If not, the boundaries need work.
- Smaller, well-bounded units are also easier for you to work with - you reason better about code you can hold in context at once, and your edits are more reliable when files are focused. When a file grows large, that's often a signal that it's doing too much.

**Working in existing codebases:**

- Explore the current structure before proposing changes. Follow existing patterns.
- Where existing code has problems that affect the work (e.g., a file that's grown too large, unclear boundaries, tangled responsibilities), include targeted improvements as part of the design - the way a good developer improves code they're working in.
- Don't propose unrelated refactoring. Stay focused on what serves the current goal.

## After the Design

**Documentation:**

- Branch names: never write a concrete branch name into this document
  unless its ref already exists. Claim it now (create the ref via the
  environment's branch-naming convention, or `git branch <name>` — never
  `-f`, never a checkout), or refer to "the work branch" without naming
  it.
- Write the validated design (spec) to `docs/superpowers/specs/YYYY-MM-DD-<topic>-design.md`
  - (User preferences for spec location override this default)
- Use elements-of-style:writing-clearly-and-concisely skill if available
- Commit the design document to git

**Spec Self-Review:**
After writing the spec document, look at it with fresh eyes:

1. **Placeholder scan:** Any "TBD", "TODO", incomplete sections, or vague requirements? Fix them.
2. **Internal consistency:** Do any sections contradict each other? Does the architecture match the feature descriptions?
3. **Scope check:** Is this focused enough for a single implementation plan, or does it need decomposition?
4. **Ambiguity check:** Could any requirement be interpreted two different ways? If so, pick one and make it explicit.

Fix any issues inline. No need to re-review — just fix and move on.

**User Review Gate:**
After the spec review loop passes, ask the user to review the written spec before proceeding:

> "Spec written and committed to `<absolute-path>`. Please review it and let me know if you want to make any changes before we start writing out the implementation plan."

If the product advisory pass (step 9) returned an eligibility list, drive the decisions at this same gate rather than adding a second prompt: one conversational decision per eligible (prompt-bucket) item per the self-actuating-backlog spec § "The decision question sets" (option set by `scope-hint`; the walk is uncapped — every eligible item is prompted, oldest-first), with mention-bucket items mentioned, not prompted. Each choice's transition (the decision-outcome set in checklist step 10) and any fold-in edits to the spec are applied **immediately, as the walk reaches that item** — never batched to the end; commit the backlog once, after the walk, if dirty. The walk follows the contract below. (Omit all of this on any of three: a `No suggestions.` run, an intent skip (`advisor_intent == skip`), or a config-gated skip where the invoked skill returned its "skipped by config" notice.)

Report `<absolute-path>` as a real absolute path so the user can open it directly: take the spec's repo-relative path and prefix it with the repository root, evaluating `git rev-parse --show-toplevel` and inserting its resolved output (e.g. `/Users/you/src/project/docs/superpowers/specs/2026-01-01-topic-design.md`). The displayed message must contain the fully-expanded path — never an unexpanded `$(...)`.

Wait for the user's response. If they request changes, make them and re-run the spec review loop. Only proceed once the user approves.

**The conversational decision contract** (verbatim copy; canonical source:
`docs/superpowers/specs/2026-08-03-conversational-decision-prompts-design.md`
§ The contract — keep every copy of this block identical):

Decisions are chat prose, one item per message — never a picker widget. Each
decision message contains, in order:

1. **Explainer** — what the item is, in enough prose to decide from cold (a
   backlog item: its `value` case in brief and its `suggestion`; an
   escalation: the evidence and the relevant positions or constraints). Never
   just the summary line.
2. **What changed since filing** (resurfaced items only) — age, derived from
   the entry's `origin:` date plus any later observation dates it carries,
   and anything in the current artifact that bears on it. No resurface count
   — none is persisted.
3. **Numbered options** — every choice numbered `1.`, `2.`, …; a bare digit
   is a complete answer; numbering restarts at 1 in each message. Each option
   carries its pro AND its con — the trade-off stays visible, not
   pre-resolved.
4. **Deferral as a numbered option** — where deferral is a legitimate
   outcome it is an option in its own right with a stated rationale, never
   the residual. The `fold-in` set is five options: `1.` fold in now, `2.`
   give it its own brainstorm, `3.` keep open, `4.` dismiss, `5.` ask me
   later.
5. **Recommendation with reasoning** — the reasoning is mandatory; a bare
   "I recommend 2" is non-compliant.
6. **Fold-in caution** — whenever a fold-in is on the table, flag that
   fold-in is the only outcome that edits the artifact mid-run, so a hasty
   yes is the expensive mistake.

At a spec/plan gate, mention-bucket items (resurfaced
`kept-open`/`promoted`/`promoted-now`) get one non-decision line — naturally
in the walk opener, or as a standalone message when the prompt bucket is
empty — and never a walk slot. (The standalone sweep's pass-2 revisit is the
deliberate exception: there these same statuses are re-prompted as ordinary
walk items.)

Answer semantics: a bare digit or clear paraphrase selects. On an item walk,
a reply that engages the item but is non-committal or unreadable as a choice
= defer — the item's existing `decision:` value is untouched; say so in one
line, state-neutrally ("ambiguous — leaving PB-NNNN's decision unchanged"),
and move on. On a blocking question (a clarifying question, a spike
escalation), re-ask — never silently defer. At a promoted-now launch offer,
a reply aimed at the offer but unreadable as a pick resolves to the offer's
stated default ("continue with the original request"). "Defer the rest" /
"skip the rest" defers all remaining items and ends the walk (at the
standalone sweep: the current pass only — the pass-2 revisit offer is still
made; escalation batches have no exit ramp). A reply that is not an answer
at all — a new request or a question aimed at the agent — takes precedence
over both defer and any stated default: handle it, then offer to resume;
unreached items keep their existing `decision:` value.

Walk mechanics: walks are uncapped — all eligible items, oldest-first at
gates (origin-date order, `confidence` high → med → low as the same-date
tiebreak), backlog order at the sweep. Open with the count and the exit ramp
("6 items eligible — say 'defer the rest' at any point"), restated roughly
every 3 items. Apply each answer immediately — the status/decision
transition and any fold-in edit land before the next item is presented; the
backlog commit still happens once, after the walk. If a fold-in edit
conflicts or cannot be applied, report it and leave the item `open` with its
existing `decision:` value untouched (writing no `decision:` line onto a
legacy entry that has none) — status must never claim an edit that didn't
land.

**Implementation:**

- Invoke the writing-plans skill to create a detailed implementation plan
- Do NOT invoke any other skill. writing-plans is the next step.

## Key Principles

- **One question at a time** - Don't overwhelm with multiple questions
- **Numbered options preferred** — when choices exist, number them (a bare digit is a complete answer), give each option its pro and its con, state a recommendation with the reasoning, and argue the deferral case whenever "not now" is a legitimate answer. (Walk semantics — defer-on-ambiguity, the exit ramp — apply only to backlog item walks, never to clarifying questions: an ambiguous answer to a clarifying question is re-asked.)
- **YAGNI ruthlessly** - Remove unnecessary features from all designs
- **Explore alternatives** - Always propose 2-3 approaches before settling
- **Incremental validation** - Present design, get approval before moving on
- **Be flexible** - Go back and clarify when something doesn't make sense

## Visual Companion

A browser-based companion for showing mockups, diagrams, and visual options during brainstorming. Available as a tool — not a mode. Accepting the companion means it's available for questions that benefit from visual treatment; it does NOT mean every question goes through the browser.

**Offering the companion:** When you anticipate that upcoming questions will involve visual content (mockups, layouts, diagrams), offer it once for consent:
> "Some of what we're working on might be easier to explain if I can show it to you in a web browser. I can put together mockups, diagrams, comparisons, and other visuals as we go. This feature is still new and can be token-intensive. Want to try it? (Requires opening a local URL)"

**This offer MUST be its own message.** Do not combine it with clarifying questions, context summaries, or any other content. The message should contain ONLY the offer above and nothing else. Wait for the user's response before continuing. If they decline, proceed with text-only brainstorming.

**Per-question decision:** Even after the user accepts, decide FOR EACH QUESTION whether to use the browser or the terminal. The test: **would the user understand this better by seeing it than reading it?**

- **Use the browser** for content that IS visual — mockups, wireframes, layout comparisons, architecture diagrams, side-by-side visual designs
- **Use the terminal** for content that is text — requirements questions, conceptual choices, tradeoff lists, A/B/C/D text options, scope decisions

A question about a UI topic is not automatically a visual question. "What does personality mean in this context?" is a conceptual question — use the terminal. "Which wizard layout works better?" is a visual question — use the browser.

If they agree to the companion, read the detailed guide before proceeding:
`skills/brainstorming/visual-companion.md`
