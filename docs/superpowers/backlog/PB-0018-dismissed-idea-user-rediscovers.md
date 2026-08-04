---
id: PB-0018
status: open
decision: kept-open · 2026-08-03
origin: spec · 2026-07-27 · spec "backlog-browsing-and-doc-index"
summary: "A dismissed idea that the user rediscovers while browsing has no way back to open"
---

# PB-0018 — A dismissed idea that the user rediscovers while browsing has no way back to open

## Value

This spec makes `wontfix` entries visible outside a decision sweep for the first time — `/backlog PB-0009` looks up a closed entry without `--all` and prints its `resolution:`, and `/backlog --all` includes `wontfix` in listings. That is a genuine new capability and it creates an obvious next moment: a user reads a dismissal from three months ago, sees that the reason no longer holds (the dependency landed, the constraint lifted, the market moved), and wants the idea back in play. They cannot do it here. § "Write paths" 4 states plainly that `/backlog` "applies existing transitions; it defines none", and the transition table it delegates to in `2026-07-24-self-actuating-backlog-design.md` § "The decision question sets" has no `wontfix → open` row — every transition in it moves an entry *toward* closure. So the user's only route is to hand-edit `product-backlog.md`, which is the raw-markdown grepping this command was built to make unnecessary. PB-0005 covers rediscovery of dismissed ideas in the sweep; this is the adjacent half — once rediscovered, revival — and it becomes live precisely because this spec ships the rediscovery surface first.

## Suggestion

Consider adding a revive transition to the shared decision table — `wontfix → open` with `decision: undecided`, appending rather than overwriting the prior `resolution:` so the record shows the idea was dismissed for a stated reason and later brought back, and capturing a one-line reason for the revival the same way dismissal captures one. Keeping it in the shared table rather than in `/backlog` preserves this spec's boundary that the browse command defines no transitions, and it means the sweep and any future gate get revival for free. It also sharpens PB-0005: if a dismissed idea can be both found and revived, "rediscovery path for dismissed ideas" is largely discharged by the `--all` listing plus this one transition, and PB-0005 may collapse to a much smaller question about whether the sweep should proactively resurface old dismissals rather than waiting to be asked. Sequencing suggests doing this after `/backlog` ships and someone has actually browsed `--all` a few times, so the revival flow is designed against real rediscoveries rather than an imagined one.
