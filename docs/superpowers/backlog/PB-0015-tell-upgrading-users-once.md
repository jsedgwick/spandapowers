---
id: PB-0015
status: open
decision: promoted · 2026-07-27
origin: impl · 2026-07-27 · plan "configurable-models-and-limits"
summary: "Tell upgrading users, once, that their default models and per-run spend just changed"
---

# PB-0015 — Tell upgrading users, once, that their default models and per-run spend just changed

## Value

This release moves shipped defaults off Fable to `opus` for six of seven roles, and the only notice is a README paragraph. A user with no config files — the overwhelming majority, since the project file is never created for them and the user file must be authored deliberately — will have their next run cost materially more than their last, with nothing in the session saying so. **That is the exact surprise-spend experience this feature was built to eliminate, arriving as a side effect of shipping it.** It is also the worst moment for silence: the user has just upgraded, has not yet learned the config surface exists, and will attribute the higher spend to the plugin being expensive rather than to a default they could change in one line. The product already has the right destination (`/spandapowers-config`, plus `scaffold`) and the right moment (the run-close spend report), but the two are not connected for the person who most needs it.

## Suggestion

A one-time, once-ever notice on the first run after a version bump that changed shipped defaults — naming what changed, showing what it resolved to for them, and pointing at `/spandapowers-config scaffold` as the one-command way to pin the old behavior. Keep it strictly once (a marker in or beside the user layer), and silent for anyone whose config already covers the changed rows, since they made a deliberate choice. The general shape is worth more than this release: any future change to shipped defaults has the same problem, and a "your defaults moved" channel is what makes shipped-layer changes safe to make at all — without it, every future default change is a silent spend change, which quietly freezes the shipped defaults in place.
