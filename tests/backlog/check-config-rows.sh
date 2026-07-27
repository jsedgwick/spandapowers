#!/usr/bin/env bash
# Asserts the two new config rows land in all four required touch points.
# Spec § "Configuration" / "Touch points".
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CFG="$ROOT/config/spandapowers.md"
CMD="$ROOT/commands/config.md"
fail=0
check() { # description, file, pattern
  if grep -qE "$3" "$2"; then echo "  ok: $1"; else echo "  FAIL: $1"; fail=1; fi
}
echo "config/spandapowers.md:"
check "backlog_surfacing in limits table"      "$CFG" '^\| *`?backlog_surfacing`? *\| *`?enabled`? *\|'
check "backlog_registration in limits table"   "$CFG" '^\| *`?backlog_registration`? *\| *`?enabled`? *\|'
check "backlog_surfacing recognized values"    "$CFG" 'backlog_surfacing.*exactly.*enabled.*disabled'
check "backlog_registration recognized values" "$CFG" 'backlog_registration.*exactly.*enabled.*quiet.*disabled'
check "backlog_registration prose explains quiet" "$CFG" 'quiet.*register, never prompt'
echo "commands/config.md:"
# The scaffold list is NOT enumerated here — commands/config.md points at the
# Recognized-values table so there is only ever one list to keep true.
check "scaffold points at the Recognized values table" "$CMD" 'Recognized values'
exit $fail
