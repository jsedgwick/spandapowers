#!/usr/bin/env bash
# Asserts the two new config rows land in all four required touch points.
# Spec § "Configuration" / "Touch points".
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CFG="$ROOT/config/spandapowers.md"
CMD="$ROOT/commands/config.md"

# The two row checks run against the `## limits` section alone, so a same-named
# row in some other table of the same file cannot satisfy them.
LIMITS="$(mktemp)"
trap 'rm -f "$LIMITS"' EXIT
awk '/^## limits/,/^### /' "$CFG" > "$LIMITS"

fail=0
check() { # description, file, pattern, [name to show on failure]
  if grep -qE "$3" "$2"; then
    echo "  ok: $1"
  else
    echo "  FAIL: $1 — no line matching /$3/ in ${4:-$2}"
    fail=1
  fi
}
echo "config/spandapowers.md:"
check "backlog_surfacing in limits table"      "$LIMITS" '^\|[[:blank:]]*`?backlog_surfacing`?[[:blank:]]*\|[[:blank:]]*`?enabled`?[[:blank:]]*\|' "$CFG § ## limits"
check "backlog_registration in limits table"   "$LIMITS" '^\|[[:blank:]]*`?backlog_registration`?[[:blank:]]*\|[[:blank:]]*`?enabled`?[[:blank:]]*\|' "$CFG § ## limits"
check "backlog_surfacing recognized values"    "$CFG" 'backlog_surfacing.*exactly.*enabled.*disabled'
check "backlog_registration recognized values" "$CFG" 'backlog_registration.*exactly.*enabled.*quiet.*disabled'
check "backlog_registration prose explains quiet" "$CFG" 'quiet.*register, never prompt'
echo "commands/config.md:"
# The scaffold list is NOT enumerated here — commands/config.md points at the
# `## models` / `## limits` tables so there is only ever one list to keep true.
# Pinning the "single source of truth" claim, not the words "Recognized values",
# is what makes a re-introduced enumerated copy fail this check.
check "scaffold names the key tables as the single source of truth" "$CMD" 'single source of truth'
exit $fail
