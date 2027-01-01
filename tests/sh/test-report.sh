#!/bin/sh
# L11: each refusal is logged (time, rule, first 80 bytes); report.sh counts them, prints no command text
# and no line over 120 bytes.
set -u
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "${tmp:?}"' EXIT
log="$tmp/refusals.log"
fail=0
for input in '{"tool_name":"Bash","tool_input":{"command":"DROP TABLE harness_sales.orders"}}' \
  '{"tool_name":"Bash","tool_input":{"command":"databricks bundle deploy -t prod"}}' \
  'DELETE FROM harness_sales.orders'; do
  printf '%s' "$input" | REFUSAL_LOG="$log" sh .claude/hooks/pre_tool_use_guard.sh > /dev/null 2>&1
  [ $? -eq 2 ] || { fail=$((fail + 1)); echo "FAIL: refusal case did not exit 2: $input"; }
done
if [ ! -f "$log" ] || [ "$(wc -l < "$log")" -ne 3 ]; then
  fail=$((fail + 1)); echo "FAIL: refusal log does not hold 3 lines"
fi
out=$(REFUSAL_LOG="$log" sh scripts/report.sh 2>&1); rc=$?
if [ "$rc" -ne 0 ] || ! printf '%s\n' "$out" | grep -q '^refusals: 3$'; then
  fail=$((fail + 1)); echo "FAIL: report exit $rc, expected 0 and 'refusals: 3'"
fi
printf '%s\n' "$out" | grep -q '^reverts: ' || { fail=$((fail + 1)); echo "FAIL: report has no reverts line"; }
if printf '%s\n' "$out" | grep -q 'harness_sales.orders'; then
  fail=$((fail + 1)); echo "FAIL: report printed command text"
fi
if printf '%s\n' "$out" | awk 'length($0) > 120 { bad = 1 } END { exit bad }'; then :; else
  fail=$((fail + 1)); echo "FAIL: report has a line over 120 bytes"
fi
[ "$fail" -eq 0 ] || exit 1
echo "report OK: 3 refusals logged and counted, no command text, lines within 120 bytes"
