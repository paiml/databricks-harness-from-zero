#!/bin/sh
# Stop hook: Claude may not finish while the suite is red. Exit 2 keeps it working.
# TEST_CMD overrides the suite command (default: make test). Loop guard: if stop_hook_active is
# true, this is already a continuation after a refusal, so exit 0 and let the session end.
input=$(cat)
if printf '%s' "$input" | jq -e '.stop_hook_active == true' > /dev/null 2>&1; then exit 0; fi
cmd=${TEST_CMD:-make test}
if out=$(sh -c "$cmd" 2>&1); then exit 0; fi
first=$(printf '%s\n' "$out" | grep -m1 -E 'FAIL|Error|failed' || echo "test command failed: $cmd")
echo "stop refused: suite is red. first failure: $first" >&2
exit 2
