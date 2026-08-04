---
id: PB-0032
status: done
origin: standalone · 2026-08-03 · manual
summary: "Always number the options in decision prompts so the user can answer with a digit"
resolution: "folded into spec docs/superpowers/specs/2026-08-03-conversational-decision-prompts-design.md (2026-08-04) — numbered options are element 3 of the conversational decision contract"
---

# PB-0032 — Always number the options in decision prompts so the user can answer with a digit

## Value

With decision prompts moving from AskUserQuestion widgets to chat prose (2026-08-03 conversational-decision-prompts brainstorm), the user answers by typing rather than clicking. Unnumbered options force them to retype or paraphrase an option label, which is slower and ambiguity-prone — a paraphrase the agent misreads becomes a wrong backlog transition or, worst case, an unwanted fold-in edit. James asked for this directly mid-brainstorm ("always number options") after answering "option 1" to an unnumbered-by-label list.

## Suggestion

Everywhere a spandapowers skill presents a set of choices in chat — advisory gate decisions, sweep triage, launch offers, escalation questions, approach proposals — number the options (1, 2, 3 …) and accept a bare digit as a complete answer. Fold this into the conversational-decision-prompts contract as a formatting rule rather than a separate feature, so every converted site inherits it.
