#!/bin/sh
# Contract step (L08): validate every contracts/*.yaml with pv, then check that every FALSIFY id
# named in the contract has a label line "# FALSIFY-..." under tests/. A missing id fails validation.
# VERIFY: pv validate exit status on an invalid contract is assumed; the gate exercises only a valid contract.
set -eu
found=0
for c in contracts/*.yaml; do
  [ -e "$c" ] || continue
  found=1
  pv validate "$c" > /dev/null
  for id in $(sed -n 's/^ *- id: \(FALSIFY-[A-Z0-9-]*\)$/\1/p' "$c"); do
    grep -rqx "# $id" tests || { echo "contract: $id in $c has no test under tests/" >&2; exit 1; }
  done
  echo "contract OK: $c"
done
[ "$found" = 1 ] || echo "contract: no contracts yet"
