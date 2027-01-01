#!/bin/sh
# L08: the contract validates with pv and every FALSIFY id has a labelled test. A missing id fails.
set -u
repo=$(pwd)
fail=0
out=$(sh scripts/contract.sh 2>&1); rc=$?
if [ "$rc" -ne 0 ] || ! printf '%s' "$out" | grep -q 'contract OK: contracts/harness-hook.yaml'; then
  fail=$((fail + 1)); echo "FAIL: contract.sh exit $rc, expected 0 with contract OK for harness-hook.yaml"
fi
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "${tmp:?}"' EXIT
cp -r contracts tests "$tmp"/
# Take the label of one id away, run, put it back: every id must be missed by name, or contract.sh does not read it.
ids=$(grep -ohE 'id: FALSIFY-[A-Z0-9-]+' contracts/*.yaml | sed 's/^id: //')
[ "$(printf '%s\n' "$ids" | grep -c 'FALSIFY-HOOK-')" -eq 3 ] || { fail=$((fail + 1)); echo "FAIL: harness-hook.yaml does not hold its three FALSIFY ids"; }
for id in $ids; do
  label=$(grep -rlx "# $id" tests)
  sed -i "s/^# $id\$/#/" "$tmp/$label"
  out=$(cd "$tmp" && sh "$repo/scripts/contract.sh" 2>&1); rc=$?
  if [ "$rc" -eq 0 ] || ! printf '%s' "$out" | grep -q "$id"; then
    fail=$((fail + 1)); echo "FAIL: missing $id gave exit $rc, expected non-zero naming the id"
  fi
  cp "$label" "$tmp/$label"
done
# The lesson demos: each once, with evidence that its test gives.
sh tests/sh/test-demo-contract.sh || fail=$((fail + 1))
[ "$fail" -eq 0 ] || exit 1
echo "contract OK: pv validates, and a missing FALSIFY id fails"
