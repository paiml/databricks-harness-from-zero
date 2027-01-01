#!/bin/sh
# The courses run on more than one platform, so no tracked file names one. Run from the repo root.
set -u
names='coursera|(^|[^a-z])edx([^a-z]|$)|udemy|udacity|datacamp|pluralsight|linkedin learning'
for bad in 'on Coursera.' 'an edX course'; do
  printf '%s\n' "$bad" | grep -qiE "$names" || { echo "FAIL: the pattern misses: $bad"; exit 1; }
done
found=$(git grep -lIiE "$names" -- . ':!tests/sh/test-platform-names.sh'); rc=$?
[ "$rc" -le 1 ] || { echo "FAIL: git grep did not run"; exit 1; }
[ -z "$found" ] || { echo "FAIL: a course platform is named in: $found"; exit 1; }
echo "platform names OK"
