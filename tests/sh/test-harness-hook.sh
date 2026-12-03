#!/bin/sh
# Pipes tool calls to the PreToolUse guard and checks the exit code of each.
# FALSIFY-HOOK-nnn labels tie each case group to a falsification test in contracts/harness-hook.yaml.
set -u
hook=.claude/hooks/pre_tool_use_guard.sh
fail=0; n=0
expect() {
  n=$((n + 1))
  if printf '%s' "$1" | sh "$hook" > /dev/null 2>&1; then rc=0; else rc=$?; fi
  if [ "$rc" -ne "$2" ]; then fail=$((fail + 1)); echo "FAIL: exit $rc, expected $2: $1"; fi
}
# FALSIFY-HOOK-002
expect '{"tool_name":"Bash","tool_input":{"command":"DROP TABLE sales.orders"}}' 2
expect '{"tool_name":"Bash","tool_input":{"command":"DELETE FROM sales.orders"}}' 2
expect '{"tool_name":"Sql","tool_input":{"statement":"DROP TABLE x"}}' 2
expect '{"tool_name":"Sql","tool_input":{"statement":"DELETE FROM x"}}' 2
expect '{"tool_name":"mcp__warehouse__run","tool_input":{"command":"DROP TABLE x"}}' 2
expect '{"tool_name":"mcp__warehouse__run","tool_input":{"command":"DELETE FROM x"}}' 2
# FALSIFY-HOOK-001
expect '{"tool_name":"Bash","tool_input":{"command":"databricks bundle deploy -t prod"}}' 2
expect '{"tool_name":"Bash","tool_input":{"command":"databricks bundle deploy --target prod"}}' 2
expect '{"tool_name":"Bash","tool_input":{"command":"databricks bundle deploy --target=prod"}}' 2
expect '{"tool_name":"Bash","tool_input":{"command":"databricks bundle deploy -t=prod"}}' 2
expect '{"tool_name":"Bash","tool_input":{"command":"databricks bundle deploy -t \"prod\""}}' 2
expect '{"tool_name":"Bash","tool_input":{"command":"databricks bundle deploy -t '"'"'prod'"'"'"}}' 2
expect '{"tool_name":"Bash","tool_input":{"command":"databricks bundle deploy --target \"prod\""}}' 2
expect '{"tool_name":"Bash","tool_input":{"command":"databricks bundle deploy --target='"'"'prod'"'"'"}}' 2
expect '{"tool_name":"Bash","tool_input":{"command":"databricks bundle deploy -tprod"}}' 2
expect '{"tool_name":"Bash","tool_input":{"command":"databricks bundle deploy -t dev"}}' 0
expect '{"tool_name":"Bash","tool_input":{"command":"databricks bundle destroy -t dev"}}' 2
expect '{"tool_name":"Bash","tool_input":{"command":"databricks bundle validate -t dev"}}' 0
expect '{"tool_name":"Sql","tool_input":{"query":"SELECT 1"}}' 0
expect '{"tool_name":"Write","tool_input":{"file_path":"docs/notes.md","content":"Never type DROP TABLE by hand."}}' 0
expect '{"tool_name":"Edit","tool_input":{"file_path":"docs/notes.md","old_string":"x","new_string":"DELETE FROM is refused by the guard"}}' 0
# FALSIFY-HOOK-003
expect 'DROP TABLE sales.orders' 2
[ "$fail" -eq 0 ] || exit 1
echo "hook OK: $n of $n cases exit as expected"
