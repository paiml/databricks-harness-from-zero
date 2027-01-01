#!/bin/sh
# Tests for the C6 lab 2 and lab 3 checks, the W5 expectation pair, the soccer fixture and the notebook headers.
# The duckdb database is built by RUNNING notebooks/c6_setup_soccer.sql, with its read_files call swapped
# for duckdb read_csv on fixtures/match.csv. Run from the repo root.
set -u
fail=0
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "${tmp:?}"' EXIT
macro="CREATE MACRO assert_true(c, msg) AS CASE WHEN c THEN NULL ELSE error(msg) END;"

command -v duckdb >/dev/null 2>&1 || { echo "FAIL: duckdb is not installed"; exit 1; }

# Fixture: the md5 recorded in fixtures/NOTICE, no negative goals, and the generator source is committed.
want_md5=b16b7dc062689c8e4e0b3f9edced29ef
got_md5=$(md5sum fixtures/match.csv | cut -c1-32)
if [ "$got_md5" != "$want_md5" ]; then
  fail=$((fail + 1)); echo "FAIL: fixtures/match.csv md5 $got_md5, NOTICE says $want_md5"
fi
if grep -q ',-[0-9]' fixtures/match.csv; then
  fail=$((fail + 1)); echo "FAIL: fixtures/match.csv has a negative value; the generator output must not"
fi
if [ ! -f fixtures/emit_csv.rs.txt ] || ! grep -qF 'b2990e8' fixtures/NOTICE || ! grep -qF 'emit_csv.rs.txt' fixtures/NOTICE; then
  fail=$((fail + 1)); echo "FAIL: fixtures/emit_csv.rs.txt is missing or fixtures/NOTICE does not reference it and b2990e8"
fi

# Lab 2: the starter fails, a wrong query fails on its columns, a wrong value fails on rows, the reference passes.
out=$(sh scripts/c6_sql_check.sh "c6 lab 2" lab/c6/lab2/starter/heldout.sql tests/c6/lab2_expected.csv 2>&1); rc=$?
if [ "$rc" -eq 0 ] || ! printf '%s' "$out" | grep -q 'columns are \[\]'; then
  fail=$((fail + 1)); echo "FAIL: lab 2 starter exit $rc, expected non-zero naming empty columns"
fi
printf '%s\n' 'SELECT season_idx FROM harness_soccer.match_clean WHERE season_idx>0 GROUP BY 1 ORDER BY 1;' > "$tmp/wrong2.sql"
out=$(sh scripts/c6_sql_check.sh "c6 lab 2" "$tmp/wrong2.sql" tests/c6/lab2_expected.csv 2>&1); rc=$?
if [ "$rc" -eq 0 ] || ! printf '%s' "$out" | grep -q 'columns are \[season_idx\]'; then
  fail=$((fail + 1)); echo "FAIL: lab 2 wrong query accepted, exit $rc: $out"
fi
sed 's/ROUND(AVG(CASE WHEN predicts_home_win = home_win THEN 1.0 ELSE 0.0 END), 4) AS predictor_accuracy/ROUND(AVG(CASE WHEN predicts_home_win = home_win THEN 1.0 ELSE 0.0 END), 3) AS predictor_accuracy/' notebooks/c6_heldout.sql > "$tmp/heldout_round.sql"
out=$(sh scripts/c6_sql_check.sh "c6 lab 2" "$tmp/heldout_round.sql" tests/c6/lab2_expected.csv 2>&1); rc=$?
if [ "$rc" -eq 0 ] || ! printf '%s' "$out" | grep -q 'rows differ'; then
  fail=$((fail + 1)); echo "FAIL: lab 2 with wrong rounding accepted, exit $rc: $out"
fi
out=$(sh scripts/c6_sql_check.sh "c6 lab 2" notebooks/c6_heldout.sql tests/c6/lab2_expected.csv 2>&1); rc=$?
if [ "$rc" -ne 0 ] || ! printf '%s' "$out" | grep -q 'output matches tests/c6/lab2_expected.csv (3 rows'; then
  fail=$((fail + 1)); echo "FAIL: lab 2 reference exit $rc: $out"
fi

# Lab 3: the starter fails, a season-only query fails on its columns, the held-out query fails, the reference passes.
out=$(sh scripts/c6_sql_check.sh "c6 lab 3" lab/c6/lab3/starter/season_drift.sql tests/c6/lab3_expected.csv 2>&1); rc=$?
if [ "$rc" -eq 0 ] || ! printf '%s' "$out" | grep -q 'columns are \[\]'; then
  fail=$((fail + 1)); echo "FAIL: lab 3 starter exit $rc, expected non-zero naming empty columns"
fi
printf '%s\n' 'SELECT season_idx FROM harness_soccer.match_clean GROUP BY 1 ORDER BY 1;' > "$tmp/wrong3.sql"
out=$(sh scripts/c6_sql_check.sh "c6 lab 3" "$tmp/wrong3.sql" tests/c6/lab3_expected.csv 2>&1); rc=$?
if [ "$rc" -eq 0 ] || ! printf '%s' "$out" | grep -q 'columns are \[season_idx\]'; then
  fail=$((fail + 1)); echo "FAIL: lab 3 wrong query accepted, exit $rc: $out"
fi
out=$(sh scripts/c6_sql_check.sh "c6 lab 3" notebooks/c6_heldout.sql tests/c6/lab3_expected.csv 2>&1); rc=$?
if [ "$rc" -eq 0 ]; then
  fail=$((fail + 1)); echo "FAIL: lab 3 check accepted the held-out query: $out"
fi
sed 's/ROUND(p.draw_share, 4) AS draw_share/ROUND(p.draw_share, 3) AS draw_share/' notebooks/c6_season_drift.sql > "$tmp/drift_round.sql"
out=$(sh scripts/c6_sql_check.sh "c6 lab 3" "$tmp/drift_round.sql" tests/c6/lab3_expected.csv 2>&1); rc=$?
if [ "$rc" -eq 0 ] || ! printf '%s' "$out" | grep -q 'rows differ'; then
  fail=$((fail + 1)); echo "FAIL: lab 3 with wrong rounding accepted, exit $rc: $out"
fi
out=$(sh scripts/c6_sql_check.sh "c6 lab 3" notebooks/c6_season_drift.sql tests/c6/lab3_expected.csv 2>&1); rc=$?
if [ "$rc" -ne 0 ] || ! printf '%s' "$out" | grep -q 'output matches tests/c6/lab3_expected.csv (4 rows'; then
  fail=$((fail + 1)); echo "FAIL: lab 3 reference exit $rc: $out"
fi

# Setup SQL, run for real in duckdb: read_files on the Volume path becomes read_csv on the fixture, the Volume DDL is dropped.
setup_db() { # $1 = database file
  sed -e "s|read_files('/Volumes/workspace/harness_soccer/raw/match.csv', format => 'csv', header => true)|read_csv('fixtures/match.csv', header=true)|" \
      -e '/CREATE VOLUME/d' notebooks/c6_setup_soccer.sql > "$tmp/setup.sql"
  duckdb "$1" -bail < "$tmp/setup.sql" >/dev/null 2>"$tmp/setup.err"
}
setup_db "$tmp/planted.duckdb"; rc=$?
if [ "$rc" -ne 0 ]; then
  fail=$((fail + 1)); echo "FAIL: setup SQL did not run in duckdb: $(head -n 1 "$tmp/setup.err")"
fi
setup_db "$tmp/clean.duckdb"
duckdb "$tmp/clean.duckdb" -bail -c "CREATE OR REPLACE TABLE harness_soccer.match_planted AS SELECT * FROM harness_soccer.match_clean;" >/dev/null 2>&1

# W5: the two-cell file exits 0 on the clean table (planted table replaced by a copy of the clean one) and fails on the planted row.
{ printf '%s\n' "$macro"; cat src/sql/gate_expectations.sql; } > "$tmp/w5.sql"
duckdb "$tmp/clean.duckdb" -bail -csv -noheader < "$tmp/w5.sql" >/dev/null 2>"$tmp/w5clean.err"; rc=$?
if [ "$rc" -ne 0 ]; then
  fail=$((fail + 1)); echo "FAIL: W5 pair on clean data exit $rc: $(head -n 1 "$tmp/w5clean.err")"
fi
duckdb "$tmp/planted.duckdb" -bail -csv -noheader < "$tmp/w5.sql" >/dev/null 2>"$tmp/w5planted.err"; rc=$?
if [ "$rc" -eq 0 ] || ! grep -qF 'Invalid Input Error: negative goals' "$tmp/w5planted.err"; then
  fail=$((fail + 1)); echo "FAIL: W5 pair on planted data exit $rc, expected 'Invalid Input Error: negative goals': $(head -n 1 "$tmp/w5planted.err")"
fi

# Notebook headers: each file starts with the Databricks source line.
for f in notebooks/c6_setup_soccer.sql notebooks/c6_heldout.sql notebooks/c6_season_drift.sql src/sql/gate_expectations.sql; do
  if [ "$(head -n 1 "$f")" != "-- Databricks notebook source" ]; then
    fail=$((fail + 1)); echo "FAIL: $f first line is not the Databricks notebook header"
  fi
done

if [ "$fail" -ne 0 ]; then
  echo "c6 labs: $fail failure(s)"
  exit 1
fi
echo "c6 labs: all checks passed"
