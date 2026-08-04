---
description: "Browse the product backlog and the document index together — items and documents ranked in one place. Read-only by default, conversational after the print. Costs zero subagent dispatches."
---

Invoke the `spandapowers:backlog` skill in `browse` mode, passing whatever argument was typed.

**Do not dispatch any subagent for this — no Task tool call, no model invoked.** This command is
pure read plus print plus conversation, and that is what makes it usable as a habit rather than a
considered action. Do not "improve" it by dispatching an agent to explain the output. This is the
same contract `/spandapowers:config` carries, for the same reason.

The skill handles everything; this command just invokes it. For reference, `browse`:

- with **no argument**, prints the bare view — open items under their decision buckets, then
  unreferenced documents under their own heading;
- with **free text**, runs query mode — items and documents in one list, banded by relevance;
- with a bare **`PB-NNNN`**, prints that one entry in full, including its history lines;
- with **`index <path>`**, invokes the skill in `register` mode for one hand-written document
  (idea docs, handoffs, spikes — the classes nothing self-registers);
- with **`--all`** — **listings only** — expands every collapsed line and includes closed entries
  and non-live documents. It has no effect on the `PB-NNNN` or `index` forms.

Every invocation also runs `reconcile` — a cheap filesystem-vs-index diff that offers to index new
documents, remove dead rows, and fix dangling `superseded-by` targets. Its offers are never
auto-applied and a decline is remembered.

**Read-only by default.** Browsing never mutates. If a discussion concludes in a real decision, the
skill can apply it — but that is an explicit action, never a side effect of looking.

Invoke as `/spandapowers:backlog`. On harnesses that ship no `commands/` directory — the downstream
**Codex** plugin excludes it, though `.cursor-plugin/plugin.json` does ship it — the portable route
is plain language: "show me the backlog", "what have we said about clustering". Both reach the same
skill, which is where all the work lives.
