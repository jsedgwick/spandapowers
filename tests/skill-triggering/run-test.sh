#!/usr/bin/env bash
# Test skill triggering with naive prompts
# Usage: ./run-test.sh <skill-name> <prompt-file>
#
# Tests whether Claude triggers a skill based on a natural prompt
# (without explicitly mentioning the skill)

set -e

# GNU `timeout` does not exist on stock macOS. Fall back to coreutils'
# gtimeout, then to perl (ships with the OS): alarm(2) survives exec, so the
# child is killed by SIGALRM when the budget expires.
run_with_timeout() {
    local secs="$1"; shift
    if command -v timeout >/dev/null 2>&1; then
        timeout "$secs" "$@"
    elif command -v gtimeout >/dev/null 2>&1; then
        gtimeout "$secs" "$@"
    else
        perl -e 'alarm shift @ARGV; exec @ARGV or die "exec failed: $!\n"' "$secs" "$@"
    fi
}

SKILL_NAME="$1"
PROMPT_FILE="$2"
MAX_TURNS="${3:-3}"
EXPECT_PATTERN="${4:-}"    # optional: assistant output MUST match this ERE
FORBID_PATTERN="${5:-}"    # optional: assistant output must NOT match this ERE
WORK_DIR="${6:-}"          # optional: run the session here (default: the output dir)

if [ -z "$SKILL_NAME" ] || [ -z "$PROMPT_FILE" ]; then
    echo "Usage: $0 <skill-name> <prompt-file> [max-turns] [expect-ere] [forbid-ere] [work-dir]"
    echo "Example: $0 backlog ./prompts/query.txt 3 'PB-[0-9]{4}' '' \"\$(git rev-parse --show-toplevel)\""
    exit 1
fi

# Get the directory where this script lives (should be tests/skill-triggering)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Get the superpowers plugin root (two levels up from tests/skill-triggering)
PLUGIN_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"

TIMESTAMP=$(date +%s)
OUTPUT_DIR="/tmp/superpowers-tests/${TIMESTAMP}/skill-triggering/${SKILL_NAME}"
mkdir -p "$OUTPUT_DIR"

# Read prompt from file
PROMPT=$(cat "$PROMPT_FILE")

echo "=== Skill Triggering Test ==="
echo "Skill: $SKILL_NAME"
echo "Prompt file: $PROMPT_FILE"
echo "Max turns: $MAX_TURNS"
echo "Output dir: $OUTPUT_DIR"
echo ""

# Copy prompt for reference
cp "$PROMPT_FILE" "$OUTPUT_DIR/prompt.txt"

# Run Claude
LOG_FILE="$OUTPUT_DIR/claude-output.json"
# Default preserves the historical behaviour exactly. A caller-supplied WORK_DIR
# is what makes content assertions meaningful: the default output dir holds only
# prompt.txt, so a positive assertion like 'PB-[0-9]{4}' can never match and a
# forbid assertion passes vacuously. PROMPT_FILE is already read above, so
# relative prompt paths keep working; LOG_FILE is absolute.
cd "${WORK_DIR:-$OUTPUT_DIR}"

echo "Plugin dir: $PLUGIN_DIR"
echo "Running claude -p with naive prompt..."
run_with_timeout 300 claude -p "$PROMPT" \
    --plugin-dir "$PLUGIN_DIR" \
    --dangerously-skip-permissions \
    --max-turns "$MAX_TURNS" \
    --verbose \
    --output-format stream-json \
    > "$LOG_FILE" 2>&1 || true

# A log with no stream-json at all means the session never ran (missing
# binary, bad flag, broken environment). That is a harness error, not a
# trigger verdict — exit 2 so it can never be read as a real FAIL.
if ! grep -q '"type":' "$LOG_FILE"; then
    echo "HARNESS ERROR: session produced no stream-json — see $LOG_FILE" >&2
    cat "$LOG_FILE" >&2
    exit 2
fi

echo ""
echo "=== Results ==="

# Check if skill was triggered (look for Skill tool invocation)
# In stream-json, tool invocations have "name":"Skill" (not "tool":"Skill")
# Match either "skill":"skillname" or "skill":"namespace:skillname"
SKILL_PATTERN='"skill":"([^"]*:)?'"${SKILL_NAME}"'"'
if grep -q '"name":"Skill"' "$LOG_FILE" && grep -qE "$SKILL_PATTERN" "$LOG_FILE"; then
    echo "✅ PASS: Skill '$SKILL_NAME' was triggered"
    TRIGGERED=true
else
    echo "❌ FAIL: Skill '$SKILL_NAME' was NOT triggered"
    TRIGGERED=false
fi

# Show what skills WERE triggered
echo ""
echo "Skills triggered in this run:"
grep -o '"skill":"[^"]*"' "$LOG_FILE" 2>/dev/null | sort -u || echo "  (none)"

# Show first assistant message
echo ""
echo "First assistant response (truncated):"
grep '"type":"assistant"' "$LOG_FILE" | head -1 | jq -r '.message.content[0].text // .message.content' 2>/dev/null | head -c 500 || echo "  (could not extract)"

echo ""
echo "Full log: $LOG_FILE"
echo "Timestamp: $TIMESTAMP"

# Content assertions over the assistant's actual output, not just the tool-use stream.
CONTENT_OK=true
if [ -n "$EXPECT_PATTERN" ] || [ -n "$FORBID_PATTERN" ]; then
    # `|| true` is load-bearing: the script runs under `set -e`, the log holds
    # stderr interleaved with the stream-json, and one grep-matched non-JSON
    # line makes jq exit non-zero — which would kill the script mid-run with no
    # verdict, indistinguishable from a real assertion failure. The pre-existing
    # extraction above is guarded the same way, with `|| echo`.
    ASSISTANT_TEXT=$(grep '"type":"assistant"' "$LOG_FILE" \
        | jq -r '.message.content[]? | select(.type=="text") | .text' 2>/dev/null || true)
    echo ""
    echo "=== Content assertions ==="
    if [ -n "$EXPECT_PATTERN" ]; then
        if echo "$ASSISTANT_TEXT" | grep -qE "$EXPECT_PATTERN"; then
            echo "✅ output matches expected /$EXPECT_PATTERN/"
        else
            echo "❌ output does NOT match expected /$EXPECT_PATTERN/"
            CONTENT_OK=false
        fi
    fi
    if [ -n "$FORBID_PATTERN" ]; then
        if echo "$ASSISTANT_TEXT" | grep -qE "$FORBID_PATTERN"; then
            echo "❌ output matches forbidden /$FORBID_PATTERN/"
            CONTENT_OK=false
        else
            echo "✅ output correctly omits /$FORBID_PATTERN/"
        fi
    fi
fi

if [ "$TRIGGERED" = "true" ] && [ "$CONTENT_OK" = "true" ]; then
    exit 0
else
    exit 1
fi
