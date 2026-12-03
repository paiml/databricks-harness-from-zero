#!/bin/sh
# Exit codes of the Stop hook: red blocks the stop (2), green allows it (0), loop guard allows (0).
set -u
hook=.claude/hooks/stop_suite.sh
fail=0; n=0
expect() {
  n=$((n + 1))
  if printf '%s' "$1" | TEST_CMD="$2" sh "$hook" > /dev/null 2>&1; then rc=0; else rc=$?; fi
  if [ "$rc" -ne "$3" ]; then fail=$((fail + 1)); echo "FAIL: exit $rc, expected $3 ($2)"; fi
}
expect '{}' 'echo "FAIL: seeded"; exit 1' 2
expect '{}' 'true' 0
expect '{"stop_hook_active":true}' 'echo "FAIL: seeded"; exit 1' 0
[ "$fail" -eq 0 ] || exit 1
echo "stop hook OK: $n of $n cases exit as expected"
