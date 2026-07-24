---
description: "Run the product advisor: an on-demand deep pass over the whole docs/ tree and codebase that surfaces product/functional ideas (never implementation tweaks) and logs them to the product backlog."
---

Invoke the `spandapowers:product-advisor` skill with `stage=standalone`, `artifact_path=<repo root>`, `backlog_path=docs/superpowers/product-backlog.md`, and `origin_ref=manual`.

This is a user-triggered **standalone** run. The skill handles everything — this command just invokes it. For reference, the standalone run: does a **deep pass** over the whole `docs/` tree and codebase (not a diff); surfaces product/functional ideas as a **print-only digest** (printed, not written to a file); logs every idea to `docs/superpowers/product-backlog.md` as `status: open` (created if absent); **then runs the two-pass triage backlog sweep** (the run does not end at the digest — see the skill's § "Standalone sweep (self-driven)"); and — since no parent owns this run — **the skill commits its own backlog append** (only if the file changed). Do not add separate commit logic here.

The skill never emits implementation tweaks (those belong to the burndown reviewers); if nothing product-worthy surfaces, it says so plainly.

**`triage` argument.** `/product-advisor triage` (or a plain request like "triage the backlog") invokes the skill with `stage=standalone`, `triage_only=true` — it skips the expensive deep pass entirely and goes straight to the two-pass triage sweep over the backlog (then the skill self-commits, only if the file changed). No digest, no codebase deep-read. With no argument, the full deep-pass run above remains the default.
