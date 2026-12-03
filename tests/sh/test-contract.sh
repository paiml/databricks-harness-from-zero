#!/bin/sh
# L08: the contract validates with pv and every FALSIFY id has a labelled test. A missing id fails.
set -u
repo=$(pwd)
fail=0
out=$(sh scripts/contract.sh 2>&1); rc=$?
if [ "$rc" -ne 0 ] || ! printf '%s' "$out" | grep -q 'contract OK: contracts/harness-hook.yaml'; then
  fail=$((fail + 1)); echo "FAIL: contract.sh exit $rc, expected 0 with contract OK for harness-hook.yaml"
fi
tmp=$(mktemp -d)
cp -r contracts tests "$tmp"/
sed -i 's/FALSIFY-HOOK-002//' "$tmp/tests/sh/test-harness-hook.sh"
out=$(cd "$tmp" && sh "$repo/scripts/contract.sh" 2>&1); rc=$?
if [ "$rc" -eq 0 ] || ! printf '%s' "$out" | grep -q 'FALSIFY-HOOK-002'; then
  fail=$((fail + 1)); echo "FAIL: missing FALSIFY-HOOK-002 gave exit $rc, expected non-zero naming the id"
fi
rm -rf "${tmp:?}"
[ "$fail" -eq 0 ] || exit 1
echo "contract OK: pv validates, and a missing FALSIFY id fails"
