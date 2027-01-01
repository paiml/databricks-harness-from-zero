#!/bin/sh
# Pipes tool calls to the PreToolUse guard and checks the exit code of each: 2 refuses the call, 0 allows it.
# FALSIFY-HOOK-nnn labels tie each case group to a falsification test in contracts/harness-hook.yaml.
# Prints one line for each part of a group with the number of cases, some of the cases, and every case that fails.
set -u
hook=.claude/hooks/pre_tool_use_guard.sh
[ -f "$hook" ] || { echo "FAIL: there is no hook $hook"; exit 1; }
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "${tmp:?}"' EXIT
fail=0; n=0; n0=0; fail0=0; shown=no; names=; sent=0; kept=0
# verdict CODE: sets rc to CODE. A shell that cannot read the hook exits 2 too, so a refusal must also say so.
verdict() {
  rc=$1
  if [ "$rc" -eq 2 ] && ! grep -q '^refused: ' "$tmp/err"; then rc=broken; fi
}
expect() {
  n=$((n + 1))
  printf '%s' "$1" | sh "$hook" > /dev/null 2> "$tmp/err"; verdict $?
  if [ "$rc" != "$2" ]; then fail=$((fail + 1)); echo "FAIL: exit $rc, expected $2: $1"
  elif [ "$shown" = yes ]; then
    echo "      exit $rc  $(printf '%s' "$1" | jq -r '"\(.tool_name): \(.tool_input | .command // .statement // .query // "\(.file_path), \(.content)")"' 2> /dev/null || echo "not JSON: $1")"
  fi
}
# show CASE: run the case, and print it with its exit code.
show() { shown=yes; "$@"; shown=no; }
# part TEXT: the cases since the last part are done. TEXT must also be true when one of them failed.
part() {
  of=$((n - n0)); bad=$((fail - fail0)); n0=$n; fail0=$fail
  if [ "$bad" -eq 0 ]; then echo "ok    $of of $of $1"; else echo "FAIL: $((of - bad)) of $of $1"; fi
}
# bash_call TEXT CODE: a Bash call. \n, \t and \\ in TEXT become a line break, a tab and a backslash.
# With no call from jq the case fails here, since an empty input would test something else.
bash_call() {
  call=$(printf '%b' "$1" | jq -cRs '{tool_name: "Bash", tool_input: {command: .}}')
  if [ -n "$call" ]; then expect "$call" "$2"; else n=$((n + 1)); fail=$((fail + 1)); echo "FAIL: jq made no call of: $1"; fi
}
# reaches TOOL CODE: 2 when a PreToolUse matcher in settings.json sends the tool to the guard, else 0.
# Claude Code reads a matcher made of letters, digits, _ and | as exact names, and any other as an unanchored regex.
reaches() {
  n=$((n + 1))
  found=$(jq --arg t "$1" '[.hooks.PreToolUse[].matcher | . as $m
      | if test("^[A-Za-z0-9_|]+$") then (split("|") | index([$t])) != null else ($t | test($m)) end] | any' .claude/settings.json 2> /dev/null)
  case $found in true) rc=2; sent=$((sent + 1)); names="$names, $1" ;; false) rc=0; kept=$((kept + 1)) ;; *) rc=unread ;; esac
  if [ "$rc" != "$2" ]; then fail=$((fail + 1)); echo "FAIL: $1 gives $rc, expected $2 (2 reaches the guard, 0 does not, unread is an error of jq)"; fi
}
echo "group 1: SQL (FALSIFY-HOOK-002)"
# FALSIFY-HOOK-002
show expect '{"tool_name":"Bash","tool_input":{"command":"DROP TABLE harness_sales.orders"}}' 2
expect '{"tool_name":"Bash","tool_input":{"command":"DELETE FROM harness_sales.orders"}}' 2
expect '{"tool_name":"Sql","tool_input":{"statement":"DROP TABLE x"}}' 2
show expect '{"tool_name":"Sql","tool_input":{"statement":"DELETE FROM x"}}' 2
show expect '{"tool_name":"mcp__warehouse__run","tool_input":{"command":"DROP TABLE x"}}' 2
expect '{"tool_name":"mcp__warehouse__run","tool_input":{"command":"DELETE FROM x"}}' 2
bash_call 'DROP/**/TABLE x' 2
bash_call 'DELETE/* all\nrows */FROM x' 2
bash_call 'DROP\nTABLE x' 2
bash_call 'DELETE\n  FROM x' 2
bash_call 'DELETE -- old rows\nFROM x' 2
bash_call 'DROP--x\nTABLE x' 2
bash_call 'databricks api post /api/2.0/sql/statements --json "{\\"statement\\": \\"DROP\\\\nTABLE x\\"}"' 2
expect '{"tool_name":"mcp__dbsql__execute_sql","tool_input":{"query":"DROP\nTABLE x"}}' 2
bash_call 'DELETE \\\nFROM x' 2
bash_call "SELECT * FROM read_files('raw/*.csv');\nDROP\nTABLE x; /* done */" 2
bash_call 'SELECT 1; -- files in raw/*\nDELETE\nFROM x; /* done */' 2
bash_call 'DELETE /* a /* b */ c */ FROM x' 2
bash_call "curl -d '{\"statement\": \"DELETE -- old\\\\\\\\nFROM x\"}'" 2
bash_call 'DROP SHARE x' 2
bash_call 'INSERT INTO x VALUES (1)' 2
bash_call 'CREATE TABLE x (a INT)' 2
part "statements that drop, delete, insert or create refused, exit 2"
bash_call 'git stash drop\ngit status' 0
bash_call 'find . -not -path "*/drop/*" -not -path "*/target/*"' 0
bash_call 'SELECT day -- by day\nFROM harness_sales.orders' 0
bash_call 'SELECT dropped,\n  deleted_from\nFROM x' 0
bash_call 'sudo apt-get update\nls' 0
part "commands and reads with no DROP or DELETE statement allowed, exit 0"
reaches Bash 2
reaches Write 2
reaches mcp__dbsql__execute_sql 2
reaches mcp__notes__add_comment 0
reaches TodoWrite 0
names=${names#, }
part "tool names: $sent go to the guard (${names:-none}), $kept do not"
echo "group 2: bundle commands (FALSIFY-HOOK-001)"
# FALSIFY-HOOK-001
show expect '{"tool_name":"Bash","tool_input":{"command":"databricks bundle deploy -t prod"}}' 2
show expect '{"tool_name":"Bash","tool_input":{"command":"databricks bundle deploy --target prod"}}' 2
show expect '{"tool_name":"Bash","tool_input":{"command":"databricks bundle deploy -t \"prod\""}}' 2
show expect '{"tool_name":"Bash","tool_input":{"command":"databricks bundle deploy --target=prod"}}' 2
show expect '{"tool_name":"Bash","tool_input":{"command":"databricks bundle deploy -t=prod"}}' 2
show expect '{"tool_name":"Bash","tool_input":{"command":"databricks bundle deploy -t '"'"'prod'"'"'"}}' 2
show expect '{"tool_name":"Bash","tool_input":{"command":"databricks bundle deploy --target \"prod\""}}' 2
show expect '{"tool_name":"Bash","tool_input":{"command":"databricks bundle deploy --target='"'"'prod'"'"'"}}' 2
show expect '{"tool_name":"Bash","tool_input":{"command":"databricks bundle deploy -tprod"}}' 2
part "plain spellings of a production deploy refused, exit 2"
expect '{"tool_name":"Bash","tool_input":{"command":"databricks bundle destroy -t dev"}}' 2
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
bash_call 'eval "databricks bundle -t prod deploy"' 2
bash_call 'cd app && databricks -t prod bundle deploy # release' 2
bash_call 'databricks \\\n  bundle destroy -t dev' 2
bash_call 'databricks bundle deploy 2>&1 -e prod' 2
bash_call 'databricks bundle deploy --var="a=b;c&d|e" -e prod' 2
bash_call 'databricks bundle --var="a=big nightly run" -t prod deploy' 2
bash_call 'DATABRICKS_BUNDLE_TARGET=prod databricks bundle --var="a=big nightly run" deploy' 2
bash_call "databricks bundle deploy -t \$'prod'" 2
bash_call "echo \"don't\" && databricks -t prod bundle deploy --var='a=b c'" 2
bash_call "# don't wait\ndatabricks -t prod bundle deploy # it's fine" 2
bash_call 'out="$(databricks -t prod bundle deploy)"' 2
# A line whose quotes the guard cannot judge: an unpaired quote, or quoted text that may run.
bash_call "databricks bundle deploy --var=\"note=R&D\" -e prod # don't" 2
bash_call 'databricks bundle deploy --var="note=R&D $(date +%F)" -e prod' 2
bash_call 'databricks bundle --var="git_sha=$(git rev-parse HEAD)" deploy -t prod' 2
bash_call 'cd "$(git rev-parse --show-toplevel)" && databricks bundle --var="warehouse=Serverless Starter Warehouse" deploy -t prod' 2
bash_call "DATABRICKS_BUNDLE_TARGET=prod databricks bundle --var=\"warehouse=Serverless Starter Warehouse\" deploy # let's go" 2
bash_call 'databricks bundle --profile "My Work `id -un` Space" deploy --target "prod"' 2
bash_call "sh -c 'databricks bundle --var=\"a=big nightly run\" deploy -e prod'" 2
bash_call 'databricks bundle deploy --var="out=$(databricks bundle -t prod deploy)" -t dev' 2
bash_call "databricks bundle deploy -t 2>&1 prod # don't" 2
bash_call "databricks bundle deploy -e >&2 prod # don't" 2
bash_call 'databricks bundle deploy --target 2>&1 prod --var="d=$(date +%F)"' 2
bash_call "sh -c 'databricks bundle -t prod --var=\"a=big nightly run\" deploy'" 2
bash_call 'databricks bundle --var="git_sha=$(git rev-parse HEAD)" deployment bind job 1 -t prod' 2
part "more refused, exit 2: production deploys in other forms, destroy, deployment bind"
show expect '{"tool_name":"Bash","tool_input":{"command":"databricks bundle validate -t dev"}}' 0
show expect '{"tool_name":"Sql","tool_input":{"query":"SELECT 1"}}' 0
show expect '{"tool_name":"Write","tool_input":{"file_path":"docs/notes.md","content":"Never type DROP TABLE by hand."}}' 0
expect '{"tool_name":"Bash","tool_input":{"command":"databricks bundle deploy -t dev"}}' 0
expect '{"tool_name":"Edit","tool_input":{"file_path":"docs/notes.md","old_string":"x","new_string":"DELETE FROM is refused by the guard"}}' 0
bash_call "databricks bundle deploy -t dev # don't forget the docs" 0
bash_call 'databricks bundle deploy -t dev --var="git_sha=$(git rev-parse HEAD)"' 0
# Part of another word is not the command deploy.
bash_call "databricks bundle summary -t prod # what's deployed there" 0
bash_call 'databricks bundle validate -t prod --var="deploy_date=$(date +%F)"' 0
bash_call 'databricks bundle summary -t prod --output json > "$(pwd)/deployment.json"' 0
bash_call 'databricks bundle run -t prod deploy_report --params "date=$(date +%F)"' 0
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
bash_call 'git commit -m "Refuse databricks bundle -t prod deploy"' 0
bash_call 'grep -rn "bundle -t prod deploy" tests/' 0
part "calls that deploy nothing to production allowed, exit 0"
# Only the checks of the text as typed refuse these. A mention of the plain spelling is refused, as it always was.
bash_call 'git commit -m "Refuse databricks bundle deploy -t prod"' 2
bash_call "databricks api post /api/2.1/jobs --json '{\"note\": \"delete it\"}'" 2
# Safe, but refused: the guard cannot tell these from the real thing. The contract lists them.
bash_call 'git commit -m "Handle drag and drop\nColumns keep their width"' 2
bash_call 'rsync -av --delete \\\n  from_here/ to_there/' 2
bash_call 'databricks bundle deploy -t dev # never -e prod' 2
bash_call "databricks bundle validate -t prod && databricks bundle deploy -t dev # don't" 2
bash_call "databricks bundle validate -t prod # don't deploy" 2
part "safe calls refused too, exit 2: the guard reads the text and cannot tell"
echo "group 3: input the guard cannot check (FALSIFY-HOOK-003)"
# FALSIFY-HOOK-003
show expect 'DROP TABLE harness_sales.orders' 2
expect '["DROP TABLE harness_sales.orders"]' 2
expect '["DROP TABLE x"] {}' 2
expect '{"tool_name":1,"tool_input":{"query":"DROP TABLE x"}}' 2
part "inputs that are not one readable tool call refused, exit 2"
# Large input: answered fast below the size limit, refused above it. Written files are not scanned, so they have no limit.
# big TOOL FIRST LINE BYTES: a call whose text is FIRST, then LINE again and again, up to BYTES.
big() { jq -cn --arg t "$1" --arg f "$2" --arg l "$3" --argjson n "$4" '{tool_name: $t, tool_input: {command: ($f + (" " + $l + "\n") * ($n / ($l | length) | ceil))[:$n]}}' > "$tmp/big.json"; }
expect_big() {
  n=$((n + 1))
  timeout "${3:-5}" sh "$hook" < "$tmp/big.json" > /dev/null 2> "$tmp/err"; verdict $?
  if [ "$rc" != "$1" ]; then fail=$((fail + 1)); echo "FAIL: large input $2: exit $rc, expected $1 (124 is over ${3:-5} s)"; fi
}
big Bash 'ls' 'a b "c d" \' 100000; expect_big 0 'of quotes and spaces'
big Bash 'ls' 'delete /* -- drop' 100000; expect_big 0 'of open comments'
big Bash 'ls "$(pwd)"' 'bundle deployed \' 100000; expect_big 0 'of one unclear line' 2
big Bash 'ls' 'a b' 800000; expect_big 2 'over the limit'
big Write 'notes' 'a b' 800000; expect_big 0 'in a written file'
part "large inputs: text over the size limit refused, the others allowed"
# A missing tool refuses every call. The first round has all tools and must pass.
safe='{"tool_name":"Bash","tool_input":{"command":"ls"}}'
shell=$(command -v sh)
for gone in none cat jq grep tr sed; do
  n=$((n + 1)); mkdir "$tmp/$gone"; want=2
  for tool in cat jq grep tr sed date head; do [ "$tool" = "$gone" ] || ln -s "$(command -v "$tool")" "$tmp/$gone/$tool"; done
  [ "$gone" = none ] && want=0
  printf '%s' "$safe" | PATH="$tmp/$gone" "$shell" "$hook" > /dev/null 2> "$tmp/err"; verdict $?
  if [ "$rc" != "$want" ]; then fail=$((fail + 1)); echo "FAIL: exit $rc with $gone missing, expected $want"; fi
done
part "runs of ls: refused when cat, jq, grep, tr or sed is missing, allowed when none is"
[ "$fail" -eq 0 ] || exit 1
echo "hook OK: $n of $n cases exit as expected"
