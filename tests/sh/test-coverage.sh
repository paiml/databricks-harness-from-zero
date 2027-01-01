#!/bin/sh
# L07: the coverage gate passes at 100% and names the uncovered line when one exists.
set -u
repo=$(pwd)
fail=0
out=$(make gate-coverage 2>&1); rc=$?
if [ "$rc" -ne 0 ] || ! printf '%s' "$out" | grep -q '100.00'; then
  fail=$((fail + 1)); echo "FAIL: gate-coverage exit $rc, expected 0 with 100.00 printed"
fi
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "${tmp:?}"' EXIT
cp -r src tests fixtures "$tmp"/
printf '\nunused_fn <- function(x) {\n  x + 1\n}\n' >> "$tmp/src/orders.R"
out=$(cd "$tmp" && Rscript "$repo/scripts/coverage.R" 2>&1); rc=$?
if [ "$rc" -eq 0 ] || ! printf '%s' "$out" | grep -q 'src/orders.R:'; then
  fail=$((fail + 1)); echo "FAIL: uncovered function gave exit $rc, expected non-zero with file:line printed"
fi
[ "$fail" -eq 0 ] || exit 1
echo "coverage OK: gate passes at 100% and fails with file:line on an uncovered line"
