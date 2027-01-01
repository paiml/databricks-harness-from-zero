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

# sales.orders, built by RUNNING the setup notebook with its Volume path swapped for the fixture.
sed -e "s|read_files('/Volumes/workspace/sales/raw/orders.csv', format => 'csv', header => true)|read_csv('fixtures/orders.csv', header=true)|" \
    -e '/CREATE VOLUME/d' notebooks/c6_setup_orders.sql > "$tmp/setup.sql"
duckdb "$tmp/orders.duckdb" -bail < "$tmp/setup.sql" >/dev/null 2>"$tmp/err" || bad "setup SQL did not run: $(head -n 1 "$tmp/err")"
got=$(duckdb "$tmp/orders.duckdb" -csv -noheader -c "SELECT count(*), sum(amount) FROM sales.orders;")
[ "$got" = "12,113.00" ] || bad "sales.orders holds [$got], expected 12 rows and 113.00"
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

# Grants and secret: the notebooks run these statements and no others, letter for letter.
code() { grep -vE '^ *(--|$)' "$1"; }
[ "$(code notebooks/c6_grants.sql)" = 'GRANT SELECT ON TABLE sales.orders TO `account users`;
SHOW GRANTS ON TABLE sales.orders;
REVOKE SELECT ON TABLE sales.orders FROM `account users`;' ] || bad "c6_grants.sql must grant SELECT on sales.orders, show it, take it back, and nothing else"
[ "$(code notebooks/c6_secret_redaction.sql)" = "SELECT secret('harness-demo', 'demo-key') AS demo_key;" ] \
  || bad "c6_secret_redaction.sql must read one key by name and nothing else"
grep -nE '^ *-- MAGIC' notebooks/c6_grants.sql notebooks/c6_secret_redaction.sql && bad "a MAGIC line is a cell Databricks runs; these two demos have none"
grep -qiE 'put-secret|string-value|dapi[0-9a-f]' notebooks/c6_secret_redaction.sql && bad "c6_secret_redaction.sql holds a value or sets one"

# The setup makes the volume the guide uploads to. The comment block is a cell of its own on Databricks, so no text counts cells.
grep -qxF 'CREATE VOLUME IF NOT EXISTS workspace.sales.raw;' notebooks/c6_setup_orders.sql || bad "c6_setup_orders.sql does not make workspace.sales.raw"
grep -niE 'cells? [0-9]' notebooks/*.sql src/sql/*.sql "$guide" && bad "name a cell by what it does, not by its number"

# Notebook headers, and the guide: one section per demo, and it says what has not been run.
for f in notebooks/c6_setup_orders.sql notebooks/c6_grants.sql notebooks/c6_secret_redaction.sql; do
  [ "$(head -n 1 "$f")" = "-- Databricks notebook source" ] || bad "$f first line is not the Databricks notebook header"
done
grep -qF 'Not run on Databricks yet' "$guide" || bad "$guide does not say it was not run"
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

if [ "$fail" -ne 0 ]; then
  echo "c6 demos: $fail failure(s)"
  exit 1
fi
echo "c6 demos: all checks passed"
