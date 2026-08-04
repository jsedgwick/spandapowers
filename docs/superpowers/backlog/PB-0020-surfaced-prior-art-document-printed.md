---
id: PB-0020
status: done
origin: plan · 2026-07-27 · plan "backlog-browsing-and-doc-index"
summary: "A surfaced prior-art document is only ever printed as a path, so the run is told the answer exists but never reads it"
resolution: "folded into plan docs/superpowers/plans/2026-07-27-backlog-browsing-and-doc-index.md (2026-07-27) — surface mode gains a document-read offer: one document, strongest direct-band match only, default no, host Read on yes."
---

# PB-0020 — A surfaced prior-art document is only ever printed as a path, so the run is told the answer exists but never reads it

## Value

The spec's entire motivating example is a session that spent $3.85 of rented GPU and asked the same blocking question three times while `docs/ideas/listener-audio-grounding.md` — opening with *"Research is already done — do not redo it"* — sat unread in the repo. The plan ships the detection half of that fix: `surface` mode prints up to three matching documents at brainstorm run-start. But look at what the run actually receives. The item side gets an action — an item-link question that sets `PB-NNNN` in run state and closes the entry later. The document side gets a path, a `keywords` cell and a ≤80-character `hook`, and nothing else. There is no "read it?" offer, no content pulled into context, no follow-up. The plan is explicit that document *contents* are never read for matching, and reconcile head-reads only — the whole design is built to never open a document. So the run proceeds with a filename and a one-line hook, and whether the prior art actually informs the design depends entirely on the human noticing the line and typing "read that". A one-line hook is exactly the wrong granularity to prevent re-derivation: enough to tell you a document is *about* your topic, nowhere near enough to tell you it already *answered* your topic. The failure being prevented is not "the user didn't know the document existed" — in the worked example the user had written it themselves — it is "the session did not have its contents." Printed paths do not fix that.

## Suggestion

Consider giving the document half of `surface` the same shape the item half already has: one offer, about the single strongest document match only, default no — "`docs/ideas/listener-audio-grounding.md` looks directly on topic; read it before we start?" — and on yes, read that one document into the run before the brainstorm dialogue begins. That keeps every property the design protects: still zero dispatch (a host `Read`), still at most one interruption per run, still silent on no match, and it degrades in a non-interactive run exactly as the supersession prompt does. The cost model is honest and bounded — one document, only on a `direct` band match, only when the user says yes — rather than the unbounded "read everything" the design rightly rejected. A cheaper variant if the interruption is unwelcome: offer only for `direct`-band documents and let `related` ones stay bare paths, since `related` is where a spurious read would cost most. This is also where the `hook` field's job gets clearer — right now it does double duty as both match target and the entire user-facing payload, and it can only do the first well. Distinct from PB-0016, which asks *when* to consult the index; this asks what happens *after* a match is found.
