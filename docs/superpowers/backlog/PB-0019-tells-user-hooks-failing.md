---
id: PB-0019
status: open
decision: kept-open · 2026-07-27
origin: spec · 2026-07-27 · spec "backlog-browsing-and-doc-index"
summary: "Nothing tells a user their hooks are failing, so a silently useless index looks identical to a working one"
---

# PB-0019 — Nothing tells a user their hooks are failing, so a silently useless index looks identical to a working one

## Value

Every claim this feature makes about document matching rests on the hook and keyword line being *distilled* rather than thin — § "Ranking" says so explicitly, and § "Write paths" 2 goes further, arguing the real cost of backfill is 35 acts of judgement and that tired hooks "defeat the feature more thoroughly than not backfilling at all". Document *contents* are never read for matching, so a document with a vague hook is invisible forever regardless of how valuable it is. The spec's answer is that re-indexing a path is how a bad hook gets fixed — but nothing anywhere tells a user *which* hooks are bad. Surfacing prints nothing on no match by design, and a document that never surfaces produces exactly the same user experience as a document that has nothing to say: silence. The failure mode is therefore invisible and self-reinforcing — the user concludes the index does not help, stops browsing, and the one worked example that justified the whole design (an idea doc that opens with "Research is already done — do not redo it") stays unfired because its keyword line said "audio" and the session said "grounding". This is the risk most likely to make a correctly-implemented feature feel worthless in practice.

## Suggestion

Consider giving the index the one signal it currently lacks: whether a row has ever earned its keep. The cheapest form is a `surfaced` marker alongside the existing `checked` field — stamped when a row is printed by `surface` or matched by a query — and a single line in the bare view along the lines of "12 indexed docs have never matched anything — review their hooks?", declinable and collapsible exactly like the orphan and declined-path lines already are. That reuses the suppression-not-demotion pattern § "Write paths" 3 already establishes, adds no dispatch, and turns hook quality from an invisible property into something a user can act on with the `index <path>` form that already exists for exactly this repair. A lighter alternative, if persisting another field is unwelcome, is to make the re-index prompt smarter at the point of pain: when a query returns zero matches, offer the user the chance to attach the query's terms as keywords to a document they name — turning every failed search into a small, in-context improvement to the index rather than a dead end.
