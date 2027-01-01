#!/bin/sh
# Test for the C6 lab 1 check and for notebooks/c6_stage_units.sql. Run from the repo root.
set -u
fail=0
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "${tmp:?}"' EXIT

out=$(sh scripts/c6_lab1_check.sh lab/c6/lab1/starter/harness-map.md 2>&1); rc=$?
if [ "$rc" -eq 0 ] || ! printf '%s' "$out" | grep -q '0 of 4 rows filled'; then
  fail=$((fail + 1)); echo "FAIL: starter map exit $rc, expected non-zero naming 0 of 4"
fi

out=$(sh scripts/c6_lab1_check.sh "$tmp/absent.md" 2>&1); rc=$?
if [ "$rc" -eq 0 ] || ! printf '%s' "$out" | grep -q 'is missing'; then
  fail=$((fail + 1)); echo "FAIL: absent map exit $rc, expected non-zero naming missing"
fi

full="$tmp/full.md"
{
  echo '# Harness map: one stage'
  echo 'Stage: `src/sql/daily_totals.sql`'
  echo '| Row | Value |'
  echo '|---|---|'
  echo '| Tools it may use | SQL warehouse; read on harness_sales.orders only |'
  echo '| Context it reads | fixtures/orders.csv schema and src/sql/daily_totals.sql |'
  echo '| Checks it lacks | no check that amount is non-negative |'
  echo '| Record it writes | one row per order_date, printed to the notebook |'
} > "$full"
out=$(sh scripts/c6_lab1_check.sh "$full" 2>&1); rc=$?
if [ "$rc" -ne 0 ] || ! printf '%s' "$out" | grep -q '4 of 4 rows filled'; then
  fail=$((fail + 1)); echo "FAIL: filled map exit $rc, expected 0 naming 4 of 4"
fi

short="$tmp/short.md"
grep -v 'Checks it lacks' "$full" > "$short"
out=$(sh scripts/c6_lab1_check.sh "$short" 2>&1); rc=$?
if [ "$rc" -eq 0 ] || ! printf '%s' "$out" | grep -q '3 of 4 rows filled'; then
  fail=$((fail + 1)); echo "FAIL: map missing one row exit $rc, expected non-zero naming 3 of 4"
fi

filler="$tmp/filler.md"
{
  echo '# Harness map: one stage'
  echo 'Stage: `src/sql/daily_totals.sql`'
  echo '| Row | Value |'
  echo '|---|---|'
  echo '| Tools it may use | x |'
  echo '| Context it reads | x |'
  echo '| Checks it lacks | x |'
  echo '| Record it writes | x |'
} > "$filler"
out=$(sh scripts/c6_lab1_check.sh "$filler" 2>&1); rc=$?
if [ "$rc" -eq 0 ] || ! printf '%s' "$out" | grep -q '0 of 4 rows filled'; then
  fail=$((fail + 1)); echo "FAIL: one-character filler exit $rc, expected non-zero naming 0 of 4"
fi

unnamed="$tmp/unnamed.md"
{
  echo '# Harness map: one stage'
  echo 'Stage: `src/sql/daily_totals.sql`'
  echo '| Row | Value |'
  echo '|---|---|'
  echo '| Tools it may use | a SQL warehouse with read access to the table |'
  echo '| Context it reads | the fixture schema and the stage file itself |'
  echo '| Checks it lacks | no check that the amount is non-negative |'
  echo '| Record it writes | one row per order date, printed to the notebook |'
} > "$unnamed"
out=$(sh scripts/c6_lab1_check.sh "$unnamed" 2>&1); rc=$?
if [ "$rc" -eq 0 ] || ! printf '%s' "$out" | grep -q 'naming harness_sales.orders'; then
  fail=$((fail + 1)); echo "FAIL: long rows without harness_sales.orders exit $rc, expected non-zero naming harness_sales.orders"
fi

nb=notebooks/c6_stage_units.sql
if [ "$(head -n 1 "$nb")" != '-- Databricks notebook source' ]; then
  fail=$((fail + 1)); echo "FAIL: $nb first line is not the Databricks notebook header"
fi
if ! grep -qxF -- '-- COMMAND ----------' "$nb"; then
  fail=$((fail + 1)); echo "FAIL: $nb has no COMMAND separator"
fi
while IFS= read -r line; do
  case "$line" in ''|--*) continue ;; esac
  if ! grep -qxF -- "$line" "$nb"; then
    fail=$((fail + 1)); echo "FAIL: $nb lacks the daily_totals line: $line"
  fi
done < src/sql/daily_totals.sql

[ "$fail" -eq 0 ] || exit 1
echo "c6 lab 1 OK: starter fails, filled map passes, missing row fails, notebook matches daily_totals.sql"
