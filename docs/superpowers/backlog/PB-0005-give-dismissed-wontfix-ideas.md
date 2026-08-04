---
id: PB-0005
status: open
decision: kept-open · 2026-08-03
origin: spec · 2026-07-24 · spec "self-actuating-backlog"
summary: "Give dismissed (wontfix) ideas a deliberate rediscovery path in the sweep"
---

# PB-0005 — Give dismissed (wontfix) ideas a deliberate rediscovery path in the sweep

## Value

The standalone sweep's revisit pass is pitched as what keeps "nothing rots forever" true, but it covers only `kept-open` and still-open promoted items — `wontfix` entries are permanently invisible except by hand-reading the markdown, and the advisor actively suppresses re-pitching them. Dismissal is a judgment made in one moment's context; a user whose product direction shifts months later ("actually, multi-user is now the whole point") has no way to rediscover the ideas they dismissed under the old direction, and the system is specifically engineered never to remind them. The guarantee has a carve-out exactly where memory is weakest.

## Suggestion

Add an opt-in third pass to the standalone sweep — offered only on explicit request or as a rarely-shown option ("also review N dismissed ideas?") — that walks `wontfix` entries with a two-option set: reopen (back to `open`/`undecided`) or leave dismissed. Because it lives solely inside the user-triggered sweep, it preserves the no-nagging principle completely; dismissed items still never surface in gates or resurfaces. Fine to ship the self-actuating-backlog spec without it.
