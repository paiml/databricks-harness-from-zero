#!/bin/sh
# JSON check: every tracked *.json file holds exactly one JSON document. An empty file, two documents in one file,
# a comma too many or a NaN fails. jq is lenient on one point: it reads a number with a leading zero (01) as 1.
set -eu
list=$(mktemp)
trap 'rm -f "$list"' EXIT
git ls-files -z -- ':(icase)*.json' > "$list"
[ -s "$list" ] || { echo "json: no tracked JSON file found, so nothing was checked" >&2; exit 1; }
xargs -0 -n 1 sh -c '
  jq -s -e "length == 1 and all(..; type != \"number\" or (isnan | not))" "$1" > /dev/null || { echo "json: $1 is not one JSON document" >&2; exit 1; }
  echo "json OK: $1"' sh < "$list"
