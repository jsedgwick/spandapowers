---
id: PB-0022
status: open
decision: promoted · 2026-07-27
origin: plan · 2026-07-27 · plan "backlog-browsing-and-doc-index"
summary: "Research spike reports, the most expensive documents the system produces, are left to manual indexing"
---

# PB-0022 — Research spike reports, the most expensive documents the system produces, are left to manual indexing

## Value

`skills/delegating-research-spikes/SKILL.md` writes a spike spec at its host lifecycle step 2 — directly, not through `brainstorming`, so the step-6 `register` call does not cover it — and at step 7 receives a committed distilled report from the delegate. Those two documents are, per unit, the most expensive artifacts this system produces: a spike is invoked precisely when the unknowns are consequential and the investigation does not fit in the host context, and it burns a dedicated worktree, a delegate model and an escalation loop to produce one durable answer. They are also, by construction, the documents whose contents are most likely to answer a future session's blocking question — the exact failure § "Problem" builds its case on, and the worked example there is a research-answer document by nature. The plan's touched-skills list has three entries and `delegating-research-spikes` is not among them, so both artifacts fall into the "nothing self-registers this class" bucket alongside idea docs and handoffs, reachable only by the user remembering to type `/backlog index <path>` after a spike concludes — at the end of a long, expensive, cognitively loaded run, the least likely moment for anyone to do bookkeeping. The result is a system that reliably indexes the cheap documents (specs and plans, already easy to find because they follow a dated naming convention in two known directories) and leaves the expensive ones unindexed.

## Suggestion

Consider adding `delegating-research-spikes` as a fourth touched skill with the same one-line `register` call `writing-plans` gets — at step 7, when the host folds the findings back and already holds the report's path, its topic and everything needed for a hook, passing the spike spec as `predecessor path` so the spike-spec → report chain does not trip the supersession prompt. Registering the spike spec itself at step 2 is the same edit at a second site and is worth doing together, since the spike spec states the unknowns and is often the better match target. This materially changes what the index is *for*: an index that knows where every expensive answer lives is a different product from one that lists your specs. The general form of the question is "which skills write durable documents, and do they all call `register`?" — and right now the answer is two of at least four.
