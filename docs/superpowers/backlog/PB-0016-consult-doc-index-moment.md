---
id: PB-0016
status: open
decision: promoted · 2026-07-27
origin: spec · 2026-07-27 · spec "backlog-browsing-and-doc-index"
summary: "Consult the doc index at the moment a question blocks a session, not only at brainstorm run-start"
---

# PB-0016 — Consult the doc index at the moment a question blocks a session, not only at brainstorm run-start

## Value

The worked example this whole spec is built on is a mid-session failure, not a run-start one. The audio-DSP session did not open by asking "where would the audio come from?" — it *arrived* at that question three times as work progressed, and spent $3.85 of rented GPU before concluding something an already-written idea doc had answered. Run-start surfacing matches the topic as it was stated at kickoff; it cannot match a topic the run discovers an hour in. The suppression table makes this sharper by design: downstream pipeline transitions (spec → plan → impl) skip document surfacing entirely on the reasoning that "the topic is already fixed and was surfaced against at its start" — but a plan run interrogates implementation specifics (a licence posture, a throughput number, a vendor's coverage) that the spec-stage topic string never named, and an impl run more so. So the user this feature exists to protect — someone about to redo research that is already written down — is protected at exactly one instant of the pipeline and nowhere else. The fallback is that the user remembers to type `/backlog <topic>` themselves, which is precisely the pull-based access the § "Problem" section argues has already failed ("nothing fires them").

## Suggestion

Consider a second, cheaper firing point keyed to *questions* rather than to run-start. The natural shape reuses everything already specified: `surface` mode, the same matched-fields list, the same relevance floor, the same ≤3-and-≤3 quiet block, zero dispatch. What changes is the trigger — when a run formulates a blocking question or an explicit research need (the `delegating-research-spikes` decision point is the most concrete existing hook, since that skill fires exactly when a design "hinges on consequential unknowns"), match the *question text* against the index before the spike is dispatched. That single placement would have caught the worked example, and it converts the feature from "surfaced once against the opening topic" to "surfaced whenever we are about to go find something out". It sequences naturally after this spec ships: the `surface` mode, the index, and the config row all exist by then, so this is a new call site rather than new machinery. A weaker but cheaper variant is to let `backlog_surfacing` cover plan and impl run-start too, rather than skipping downstream transitions wholesale — the stated justification for skipping ("was surfaced against at its start") assumes topic stability across stages, which the pipeline does not actually guarantee.
