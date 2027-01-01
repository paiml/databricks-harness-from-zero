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
# bash_call TEXT CODE: a Bash call. \n, \t and \\ in TEXT become a line break, a tab and a backslash.
bash_call() { expect "$(printf '%b' "$1" | jq -cRs '{tool_name: "Bash", tool_input: {command: .}}')" "$2"; }
# reaches TOOL CODE: 2 when a PreToolUse matcher in settings.json sends the tool to the guard, else 0.
# Claude Code reads a matcher made of letters, digits, _ and | as exact names, and any other as an unanchored regex.
reaches() {
  n=$((n + 1))
  if jq -e --arg t "$1" '[.hooks.PreToolUse[].matcher | . as $m
      | if test("^[A-Za-z0-9_|]+$") then (split("|") | index([$t])) != null else ($t | test($m)) end] | any' .claude/settings.json > /dev/null
  then rc=2; else rc=0; fi
  if [ "$rc" -ne "$2" ]; then fail=$((fail + 1)); echo "FAIL: $1 gives $rc, expected $2 (2 reaches the guard, 0 does not)"; fi
}
# FALSIFY-HOOK-002
expect '{"tool_name":"Bash","tool_input":{"command":"DROP TABLE sales.orders"}}' 2
expect '{"tool_name":"Bash","tool_input":{"command":"DELETE FROM sales.orders"}}' 2
expect '{"tool_name":"Sql","tool_input":{"statement":"DROP TABLE x"}}' 2
expect '{"tool_name":"Sql","tool_input":{"statement":"DELETE FROM x"}}' 2
expect '{"tool_name":"mcp__warehouse__run","tool_input":{"command":"DROP TABLE x"}}' 2
expect '{"tool_name":"mcp__warehouse__run","tool_input":{"command":"DELETE FROM x"}}' 2
bash_call 'DROP/**/TABLE x' 2
bash_call 'DELETE/* all\nrows */FROM x' 2
bash_call 'DROP\nTABLE x' 2
bash_call 'DELETE\n  FROM x' 2
bash_call 'DELETE -- old rows\nFROM x' 2
bash_call 'DROP--x\nTABLE x' 2
bash_call 'databricks api post /api/2.0/sql/statements --json "{\\"statement\\": \\"DROP\\\\nTABLE x\\"}"' 2
expect '{"tool_name":"mcp__dbsql__execute_sql","tool_input":{"query":"DROP\nTABLE x"}}' 2
bash_call 'SELECT day -- by day\nFROM sales.orders' 0
bash_call 'SELECT dropped,\n  deleted_from\nFROM x' 0
bash_call 'sudo apt-get update\nls' 0
reaches Bash 2
reaches Write 2
reaches mcp__dbsql__execute_sql 2
reaches mcp__notes__add_comment 0
reaches TodoWrite 0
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
bash_call 'databricks bundle -t prod deploy' 2
bash_call 'databricks -t prod bundle deploy' 2
bash_call 'databricks --target=prod bundle --debug deploy' 2
bash_call 'databricks bundle deploy -t "pr"od' 2
bash_call 'databricks bundle deploy -t pr\\od' 2
bash_call 'databricks bundle deploy "-t" prod' 2
bash_call 'databricks bundle deploy \\\n  -t prod' 2
bash_call 'databricks bundle deploy\n-t prod' 2
bash_call 'databricks \\\n  bundle \\\n  deploy --target \\\n  prod' 2
bash_call 'databricks\tbundle\t-t\tprod\tdeploy' 2
bash_call 'databricks bundle deploy -e prod' 2
bash_call 'databricks bundle deploy --environment=prod' 2
bash_call 'DATABRICKS_BUNDLE_ENV=prod databricks bundle deploy' 2
bash_call 'env DATABRICKS_BUNDLE_TARGET="prod" databricks bundle deploy' 2
bash_call 'export DATABRICKS_BUNDLE_TARGET=prod\ndatabricks bundle deploy' 2
bash_call '/usr/local/bin/databricks bundle -t prod deploy' 2
bash_call "sh -c 'databricks bundle -t prod deploy'" 2
bash_call 'cd app && databricks -t prod bundle deploy # release' 2
bash_call 'databricks \\\n  bundle destroy -t dev' 2
# Safe commands still pass.
bash_call 'databricks bundle deploy' 0
bash_call 'databricks bundle -t dev deploy \\\n  --auto-approve' 0
bash_call 'DATABRICKS_BUNDLE_TARGET=dev databricks bundle deploy' 0
bash_call 'databricks bundle validate -t prod' 0
bash_call 'databricks bundle validate -t prod && databricks bundle deploy -t dev' 0
bash_call 'databricks bundle validate -t prod\ndatabricks bundle deploy -t dev' 0
bash_call 'DATABRICKS_BUNDLE_TARGET=prod databricks bundle validate' 0
bash_call 'databricks bundle deploy -t dev | grep -e prod' 0
bash_call 'databricks bundle deploy -t dev > prod' 0
bash_call 'git commit -m "Say when we deploy to production"' 0
bash_call 'git add prod && cat prod' 0
# FALSIFY-HOOK-003
expect 'DROP TABLE sales.orders' 2
expect '["DROP TABLE sales.orders"]' 2
[ "$fail" -eq 0 ] || exit 1
echo "hook OK: $n of $n cases exit as expected"
