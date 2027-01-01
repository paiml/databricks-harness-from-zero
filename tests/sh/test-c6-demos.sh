#!/bin/sh
# Tests for the lesson demos: every SQL demo gives the stored output, every terminal demo prints the stored lines,
# the grant demo gives read access only, and the secret demo holds no secret. Run from the repo root.
set -u
fail=0
bad() { fail=$((fail + 1)); echo "FAIL: $1"; }
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "${tmp:?}"' EXIT
guide=docs/c6/RUN-ON-DATABRICKS.md
command -v duckdb >/dev/null 2>&1 || { echo "FAIL: duckdb is not installed"; exit 1; }

# harness_sales.orders, built by RUNNING the setup notebook with its Volume path swapped for the fixture.
sed -e "s|read_files('/Volumes/workspace/harness_sales/raw/orders.csv', format => 'csv', header => true)|read_csv('fixtures/orders.csv', header=true)|" \
    -e '/CREATE VOLUME/d' notebooks/c6_setup_orders.sql > "$tmp/setup.sql"
duckdb "$tmp/orders.duckdb" -bail < "$tmp/setup.sql" >/dev/null 2>"$tmp/err" || bad "setup SQL did not run: $(head -n 1 "$tmp/err")"
got=$(duckdb "$tmp/orders.duckdb" -csv -noheader -c "SELECT count(*), sum(amount) FROM harness_sales.orders;")
[ "$got" = "12,113.00" ] || bad "harness_sales.orders holds [$got], expected 12 rows and 113.00"
for f in src/sql/daily_totals.sql notebooks/c6_stage_units.sql; do
  duckdb "$tmp/orders.duckdb" -bail -csv < "$f" > "$tmp/out.csv" 2>"$tmp/err" || bad "$f raised $(head -n 1 "$tmp/err")"
  diff tests/c6/daily_totals_expected.csv "$tmp/out.csv" >/dev/null || bad "$f differs from tests/c6/daily_totals_expected.csv"
done

# Terminal demos: the command, then the lines it prints.
while IFS='|' read -r lesson want cmd; do
  out=$(sh -c "$cmd" 2>&1); rc=$?
  out=$(printf "%s\n" "$out" | grep -vE "^(make|Preparing worktree)")  # lines make and git add differ by version and run
  [ "$rc" -eq "$want" ] || bad "$lesson: exit $rc, expected $want"
  printf '%s\n' "== $lesson" "\$ $cmd" "$out"
done > "$tmp/terminal.txt" <<'LIST'
1.2.4|0|sh tests/sh/test-permissions.sh
1.3.4|0|Rscript tests/run.R
1.3.5|0|sh tests/sh/test-worktree.sh
2.1.5|0|make -s lab-check
2.1.5|2|make -s lab-check HOOK=lab/starter/.claude/hooks/pre_tool_use_guard.sh
2.2.4|0|sh tests/sh/test-harness-hook.sh
3.1.5|0|make -s gate-coverage
3.2.5|0|sh tests/sh/test-deploy-dev.sh
LIST
grep '^FAIL' "$tmp/terminal.txt" && fail=$((fail + 1))
diff tests/c6/terminal_expected.txt "$tmp/terminal.txt" || bad "terminal demos differ from tests/c6/terminal_expected.txt"

# The demos write to their own schemas only.
sh tests/sh/test-c6-schemas.sh > "$tmp/schemas" || bad "$(cat "$tmp/schemas")"

# Grants and secret: the notebooks run these statements and no others, letter for letter.
code() { grep -vE '^ *(--|$)' "$1"; }
[ "$(code notebooks/c6_grants.sql)" = 'GRANT SELECT ON TABLE harness_sales.orders TO `account users`;
SHOW GRANTS ON TABLE harness_sales.orders;
REVOKE SELECT ON TABLE harness_sales.orders FROM `account users`;' ] || bad "c6_grants.sql must grant SELECT on harness_sales.orders, show it, take it back, and nothing else"
[ "$(code notebooks/c6_secret_redaction.sql)" = "SELECT secret('harness-demo', 'demo-key') AS demo_key;" ] \
  || bad "c6_secret_redaction.sql must read one key by name and nothing else"
grep -nE '^ *-- MAGIC' notebooks/c6_grants.sql notebooks/c6_secret_redaction.sql && bad "a MAGIC line is a cell Databricks runs; these two demos have none"
grep -qiE 'put-secret|string-value|dapi[0-9a-f]' notebooks/c6_secret_redaction.sql && bad "c6_secret_redaction.sql holds a value or sets one"

# The setup makes the volume the guide uploads to. The comment block is a cell of its own on Databricks, so no text counts cells.
grep -qxF 'CREATE VOLUME IF NOT EXISTS workspace.harness_sales.raw;' notebooks/c6_setup_orders.sql || bad "c6_setup_orders.sql does not make workspace.harness_sales.raw"
grep -niE 'cells? [0-9]' notebooks/*.sql src/sql/*.sql "$guide" && bad "name a cell by what it does, not by its number"

# Notebook headers, and the guide: one section per demo, and tests/sh/test-demo-contract.sh checks what it says about runs.
for f in notebooks/c6_setup_orders.sql notebooks/c6_grants.sql notebooks/c6_secret_redaction.sql; do
  [ "$(head -n 1 "$f")" = "-- Databricks notebook source" ] || bad "$f first line is not the Databricks notebook header"
done
for l in 1.1.3 1.1.5 1.2.3 1.2.4 1.2.5 1.3.3 1.3.4 1.3.5 2.1.3 2.1.5 2.2.3 2.2.4 3.1.4 3.1.5 3.2.3 3.2.5; do
  grep -q "^### $l " "$guide" || bad "$guide has no section for $l"
done

# 1.1.5 shows five checks here and four at tag L01. tests/sh/test-gate-demo.sh runs both, outside make gate. Here: the
# commands of the guide are the stored ones, and the stored gate output holds the total each terminal demo prints.
n=$(sed -n "s/^gate: *//p" Makefile | wc -w)
[ "$n" -eq 5 ] || bad "make gate has $n checks, the guide says five"
gate=tests/c6/gate_expected.txt
sed -n '/^### 1\.1\.5 /,/^### 1\.2/p' "$guide" | sed -n '/^```/,/^```/{/^```/!p}' > "$tmp/guide-commands"
sed -n 's/^\$ //p' "$gate" | cmp -s "$tmp/guide-commands" - || bad "the commands of 1.1.5 in $guide differ from $gate"
awk '/^== / { if (on) print last; on = ($2 != "2.1.5") } { last = $0 } END { if (on) print last }' "$tmp/terminal.txt" > "$tmp/totals"
while read -r total; do grep -qxF "$total" "$gate" || bad "$gate lacks the line: $total"; done < "$tmp/totals"
# 1.1.3 shows the dev target.
sed -n "/^  dev:/,/^  prod:/p" databricks.yml | grep -Eq "^ *default: true *( #.*)?$" || bad "databricks.yml does not make dev the default target"

# 1.1.3 on camera: every databricks command in the code blocks of the guide, run with a stand-in that prints a user name
# where the real command does. The stand-in writes down a command it does not know, because a pipe hides its exit code.
mkdir "$tmp/bin"
cat > "$tmp/bin/databricks" <<'STUB'
#!/bin/sh
root=/Workspace/Users/someone@example.com/.bundle/databricks_harness_from_zero/dev
deployed() { printf '%s\n' 'Files: 0 uploaded, 0 deleted' 'Resources: 0 created, 0 changed, 0 deleted, 0 unchanged' >&2; }
case "$*" in
  'bundle validate -t dev')
    printf '%s\n' 'Name: databricks_harness_from_zero' 'Target: dev' 'Workspace:' '  User: someone@example.com' "  Path: $root" ''
    case ${FINDING:-} in
      '') echo 'Validation OK!' ;;
      Warning) printf '%s\n' 'Warning: unknown field: colour' '  in databricks.yml:3:3' >&2; echo 'Found 1 warning' ;;
      Error) echo "Error: unable to create directory at $root" >&2  # as version 1.34.0 prints it, with the path
        echo 'Error: Get "https://example.com/api/2.0/workspace/get-status?path=%2FWorkspace%2FUsers%2Fsomeone%40example.com%2F.bundle": timeout' >&2 ;;
    esac ;;
  'bundle deploy -t dev') echo "Bundle \"databricks_harness_from_zero\" path: $root" >&2; deployed ;;
  'bundle deploy -t dev -o json') deployed ;;
  'bundle summary -t dev -o json') printf '    "%s": "%s",\n' file_path "$root/files" root_path "$root" state_path "$root/state" ;;
  'bundle destroy -t dev') ;;
  *) echo "$*" >> "$UNKNOWN" ;;
esac
STUB
chmod +x "$tmp/bin/databricks"
export UNKNOWN="$tmp/unknown"
# on_camera GUIDE: what the code blocks of 1.1.3 show. Then each command named in a sentence is run too, to see that it is known.
on_camera() {
  sed -n '/^### 1.1.3 /,/^### 1.2.3 /p' "$1" > "$tmp/section"; : > "$UNKNOWN"
  awk '/^```/ { on = !on; next } on && /databricks /' "$tmp/section" > "$tmp/shown"
  PATH="$tmp/bin:$PATH" sh "$tmp/shown" 2>&1
  grep -o '`databricks [^`]*`' "$tmp/section" | tr -d '`' > "$tmp/named"
  PATH="$tmp/bin:$PATH" sh "$tmp/named" > /dev/null 2>&1
  sed 's/^/unknown command: databricks /' "$UNKNOWN"
}
want='Name: databricks_harness_from_zero
Target: dev
Workspace:
  User: <you>
  Path: /Workspace/Users/<you>/.bundle/databricks_harness_from_zero/dev

Validation OK!
Files: 0 uploaded, 0 deleted
Resources: 0 created, 0 changed, 0 deleted, 0 unchanged
.bundle/databricks_harness_from_zero/dev"'
got=$(on_camera "$guide")
[ "$got" = "$want" ] || bad "1.1.3 would show [$got]"
# A warning or an error of validate is shown, and still no user name.
while IFS='|' read -r finding line; do
  got=$(FINDING=$finding on_camera "$guide")
  printf '%s\n' "$got" | grep -qxF "$line" || bad "1.1.3 hides a line of validate: $line"
  case $got in *@*|*%40*|*someone*) bad "1.1.3 shows a user name beside the $finding of validate" ;; esac
done <<'LIST'
Warning|Warning: unknown field: colour
Warning|  in databricks.yml:3:3
Warning|Found 1 warning
Error|Error: unable to create directory at /Workspace/Users/<you>/.bundle/databricks_harness_from_zero/dev
Error|Error: Get "https://example.com/api/2.0/workspace/get-status?path=<you>%2F.bundle": timeout
LIST
# refuse_guide WHAT SED-SCRIPT: the changed guide must show WHAT.
refuse_guide() {
  sed "$2" "$guide" > "$tmp/guide"; cmp -s "$guide" "$tmp/guide" && bad "planting [$1] in the guide changed nothing"
  on_camera "$tmp/guide" | grep -qF "$1" || bad "planted fault in 1.1.3 not noticed: $1"
}
refuse_guide 'unknown command: databricks bundle bogus' '/^databricks bundle summary/a databricks bundle bogus'
refuse_guide 'unknown command: databricks bundle bogus' '/^databricks bundle summary/a databricks bundle bogus | grep x'
refuse_guide 'unknown command: databricks bundle summary -t prod' '/^databricks bundle summary/s/-t dev/-t prod/'
refuse_guide 'unknown command: databricks bundle bogus' 's/`databricks bundle destroy -t dev`/`databricks bundle bogus`/'
refuse_guide 'path: /Workspace/Users/someone@example.com' '/^databricks bundle deploy/s/ -o json//'
refuse_guide '  User: someone@example.com' '/^databricks bundle validate/s/ |.*//'

if [ "$fail" -ne 0 ]; then
  echo "c6 demos: $fail failure(s)"
  exit 1
fi
echo "c6 demos: all checks passed"
