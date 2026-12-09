#!/bin/sh
# Tests for the C6 lab 2 and lab 3 checks, the W5 expectation pair, the soccer fixture and the notebook headers.
# Runs duckdb against fixtures/match.csv. Run from the repo root.
set -u
fail=0
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
macro="CREATE MACRO assert_true(c, msg) AS CASE WHEN c THEN true ELSE error(msg) END;"

command -v duckdb >/dev/null 2>&1 || { echo "FAIL: duckdb is not installed"; exit 1; }

# Fixture: the md5 recorded in fixtures/NOTICE, no negative goals, 4 seasons of 90 rows.
want_md5=b16b7dc062689c8e4e0b3f9edced29ef
got_md5=$(md5sum fixtures/match.csv | cut -c1-32)
if [ "$got_md5" != "$want_md5" ]; then
  fail=$((fail + 1)); echo "FAIL: fixtures/match.csv md5 $got_md5, NOTICE says $want_md5"
fi
if grep -q ',-[0-9]' fixtures/match.csv; then
  fail=$((fail + 1)); echo "FAIL: fixtures/match.csv has a negative value; the generator output must not"
fi

# Lab 2: starter fails, reference passes.
out=$(sh scripts/c6_sql_check.sh "c6 lab 2" lab/c6/lab2/starter/heldout.sql 3 1 2>&1); rc=$?
if [ "$rc" -eq 0 ] || ! printf '%s' "$out" | grep -q '0 rows, expected 3'; then
  fail=$((fail + 1)); echo "FAIL: lab 2 starter exit $rc, expected non-zero naming 0 rows"
fi
out=$(sh scripts/c6_sql_check.sh "c6 lab 2" notebooks/c6_heldout.sql 3 1 2>&1); rc=$?
if [ "$rc" -ne 0 ] || ! printf '%s' "$out" | grep -q '3 rows, first season 1'; then
  fail=$((fail + 1)); echo "FAIL: lab 2 reference exit $rc, expected 3 rows from season 1: $out"
fi

# Lab 3: starter fails, reference passes, and the held-out query is rejected on shape.
out=$(sh scripts/c6_sql_check.sh "c6 lab 3" lab/c6/lab3/starter/season_drift.sql 4 0 2>&1); rc=$?
if [ "$rc" -eq 0 ] || ! printf '%s' "$out" | grep -q '0 rows, expected 4'; then
  fail=$((fail + 1)); echo "FAIL: lab 3 starter exit $rc, expected non-zero naming 0 rows"
fi
out=$(sh scripts/c6_sql_check.sh "c6 lab 3" notebooks/c6_season_drift.sql 4 0 2>&1); rc=$?
if [ "$rc" -ne 0 ] || ! printf '%s' "$out" | grep -q '4 rows, first season 0'; then
  fail=$((fail + 1)); echo "FAIL: lab 3 reference exit $rc, expected 4 rows from season 0: $out"
fi
out=$(sh scripts/c6_sql_check.sh "c6 lab 3" notebooks/c6_heldout.sql 4 0 2>&1); rc=$?
if [ "$rc" -eq 0 ] || ! printf '%s' "$out" | grep -q '3 rows, expected 4'; then
  fail=$((fail + 1)); echo "FAIL: lab 3 check accepted the held-out query, exit $rc"
fi

# W5: the same two-cell file passes on the clean table and fails on the planted table.
clean="$tmp/clean.duckdb"
planted="$tmp/planted.duckdb"
duckdb "$clean" -bail -c "CREATE SCHEMA soccer_lab; CREATE TABLE soccer_lab.match_clean AS SELECT * FROM read_csv('fixtures/match.csv', header=true); CREATE TABLE soccer_lab.match_planted AS SELECT * FROM soccer_lab.match_clean;" >/dev/null 2>&1 \
  || { fail=$((fail + 1)); echo "FAIL: could not build the clean W5 database"; }
duckdb "$planted" -bail -c "CREATE SCHEMA soccer_lab; CREATE TABLE soccer_lab.match_clean AS SELECT * FROM read_csv('fixtures/match.csv', header=true); CREATE TABLE soccer_lab.match_planted AS SELECT * FROM soccer_lab.match_clean UNION ALL SELECT 100000, 11, 11, 0, 1, 0, 600000, 11001, 11002, -1, 0;" >/dev/null 2>&1 \
  || { fail=$((fail + 1)); echo "FAIL: could not build the planted W5 database"; }
{ printf '%s\n' "$macro"; cat src/sql/gate_expectations.sql; } > "$tmp/w5.sql"
out=$(duckdb "$clean" -bail -csv -noheader < "$tmp/w5.sql" 2>&1); rc=$?
if [ "$rc" -ne 0 ]; then
  fail=$((fail + 1)); echo "FAIL: W5 pair on clean data exit $rc: $out"
fi
out=$(duckdb "$planted" -bail -csv -noheader < "$tmp/w5.sql" 2>&1); rc=$?
if [ "$rc" -eq 0 ] || ! printf '%s' "$out" | grep -q 'negative goals'; then
  fail=$((fail + 1)); echo "FAIL: W5 pair on planted data exit $rc, expected 'negative goals'"
fi

# Notebook headers: each file starts with the Databricks source line.
for f in notebooks/c6_setup_soccer_lab.sql notebooks/c6_heldout.sql notebooks/c6_season_drift.sql src/sql/gate_expectations.sql; do
  if [ "$(head -n 1 "$f")" != "-- Databricks notebook source" ]; then
    fail=$((fail + 1)); echo "FAIL: $f first line is not the Databricks notebook header"
  fi
done

# Setup SQL: the planted row is in match_planted, and only there.
if ! grep -q '100000, 11, 11, 0, 1, 0, 600000, 11001, 11002, -1, 0' notebooks/c6_setup_soccer_lab.sql; then
  fail=$((fail + 1)); echo "FAIL: setup SQL does not contain the planted negative-goal row"
fi

if [ "$fail" -ne 0 ]; then
  echo "c6 labs: $fail failure(s)"
  exit 1
fi
echo "c6 labs: all checks passed"
