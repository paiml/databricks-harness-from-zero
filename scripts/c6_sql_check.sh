#!/bin/sh
# Run a learner's SQL file in duckdb against fixtures/match.csv (loaded as soccer_lab.match_clean),
# then check the row count and the first season_idx or test_season in the output.
# Usage: sh scripts/c6_sql_check.sh LABEL SQLFILE EXPECTED_ROWS EXPECTED_FIRST_SEASON
set -u
label=$1; sql=$2; want=$3; first_want=$4
command -v duckdb >/dev/null 2>&1 || { echo "$label FAIL: duckdb is not installed"; exit 1; }
[ -f "$sql" ] || { echo "$label FAIL: $sql is missing"; exit 1; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

duckdb "$tmp/lab.duckdb" -bail -c "CREATE SCHEMA soccer_lab; CREATE TABLE soccer_lab.match_clean AS SELECT * FROM read_csv('fixtures/match.csv', header=true);" >/dev/null 2>"$tmp/err" \
  || { echo "$label FAIL: could not load fixtures/match.csv"; exit 1; }

out=$(duckdb "$tmp/lab.duckdb" -bail -csv -noheader < "$sql" 2>"$tmp/err"); rc=$?
if [ "$rc" -ne 0 ]; then
  echo "$label FAIL: the SQL raised an error: $(head -n 1 "$tmp/err")"
  exit 1
fi

rows=$(printf '%s\n' "$out" | grep -c .)
first=$(printf '%s\n' "$out" | head -n 1 | cut -d, -f1)
if [ "$rows" -ne "$want" ]; then
  echo "$label FAIL: $rows rows, expected $want"
  exit 1
fi
if [ "$first" != "$first_want" ]; then
  echo "$label FAIL: first season is $first, expected $first_want"
  exit 1
fi
echo "$label OK: $rows rows, first season $first (fixtures/match.csv via duckdb)"
