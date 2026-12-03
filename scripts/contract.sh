#!/bin/sh
# Contract step: validate every contracts/*.yaml with pv. No contracts yet means nothing to check.
set -eu
found=0
for c in contracts/*.yaml; do
  [ -e "$c" ] || continue
  found=1
  pv validate "$c" > /dev/null
  echo "contract OK: $c"
done
[ "$found" = 1 ] || echo "contract: no contracts yet"
