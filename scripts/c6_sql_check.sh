#!/bin/sh
# Run a learner's SQL file in duckdb against fixtures/match.csv (loaded as harness_soccer.match_clean),
# then compare its CSV output, header included, with a stored expected CSV.
# The header must match exactly (column names and order); the rows must match the expected file exactly.
# Usage: sh scripts/c6_sql_check.sh LABEL SQLFILE EXPECTED_CSV
set -u
label=$1; sql=$2; expected=$3
command -v duckdb >/dev/null 2>&1 || { echo "$label FAIL: duckdb is not installed"; exit 1; }
[ -f "$sql" ] || { echo "$label FAIL: $sql is missing"; exit 1; }
[ -f "$expected" ] || { echo "$label FAIL: expected output $expected is missing"; exit 1; }
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "${tmp:?}"' EXIT

duckdb "$tmp/lab.duckdb" -bail -c "CREATE SCHEMA harness_soccer; CREATE TABLE harness_soccer.match_clean AS SELECT * FROM read_csv('fixtures/match.csv', header=true);" >/dev/null 2>"$tmp/err" \
  || { echo "$label FAIL: could not load fixtures/match.csv"; exit 1; }

duckdb "$tmp/lab.duckdb" -bail -csv < "$sql" > "$tmp/out.csv" 2>"$tmp/err"; rc=$?
if [ "$rc" -ne 0 ]; then
  echo "$label FAIL: the SQL raised an error: $(head -n 1 "$tmp/err")"
  exit 1
fi

want_header=$(head -n 1 "$expected")
got_header=$(head -n 1 "$tmp/out.csv")
if [ "$got_header" != "$want_header" ]; then
  echo "$label FAIL: columns are [$got_header], expected [$want_header]"
  exit 1
fi
if ! diff "$expected" "$tmp/out.csv" > "$tmp/diff" 2>&1; then
  echo "$label FAIL: rows differ from $expected: $(head -n 6 "$tmp/diff" | tr '\n' ' ')"
  exit 1
fi
rows=$(($(wc -l < "$expected") - 1))
echo "$label OK: output matches $expected ($rows rows, fixtures/match.csv via duckdb)"
