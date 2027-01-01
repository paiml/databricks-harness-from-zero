#!/bin/sh
# C6 lab 1 check: the harness map has four rows of real content (at least 12 characters each),
# names the stage it maps, and has a line naming harness_sales.orders.
# Usage: sh scripts/c6_lab1_check.sh [path/to/harness-map.md]   (default: harness-map.md)
set -u
map=${1:-harness-map.md}
stage='src/sql/daily_totals.sql'
min_chars=12
[ -f "$map" ] || { echo "c6 lab 1 FAIL: $map is missing"; exit 1; }
filled=0
empty=''
for label in 'Tools it may use' 'Context it reads' 'Checks it lacks' 'Record it writes'; do
  line=$(grep -F "| $label |" "$map" | head -n 1)
  value=$(printf '%s' "$line" | cut -d'|' -f3 | sed 's/^ *//; s/ *$//')
  if [ "${#value}" -ge "$min_chars" ]; then
    filled=$((filled + 1))
  else
    empty="${empty}${empty:+, }$label"
  fi
done
if [ "$filled" -ne 4 ]; then
  echo "c6 lab 1 FAIL: $filled of 4 rows filled with at least $min_chars characters in $map (short or empty: $empty)"
  exit 1
fi
if ! grep -qF "$stage" "$map"; then
  echo "c6 lab 1 FAIL: $map does not name the stage $stage"
  exit 1
fi
if ! grep -qF 'harness_sales.orders' "$map"; then
  echo "c6 lab 1 FAIL: $map has no line naming harness_sales.orders"
  exit 1
fi
echo "c6 lab 1 OK: 4 of 4 rows filled, stage named ($map)"
