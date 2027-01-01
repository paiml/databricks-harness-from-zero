#!/bin/sh
# The courses run on more than one platform, so no tracked file names one. Run from the repo root.
set -u
names='\b(coursera|edx|udemy|udacity|datacamp|pluralsight|linkedin learning)\b'
for bad in 'on Coursera.' 'an edX course'; do
  printf '%s\n' "$bad" | grep -qiE "$names" || { echo "FAIL: the pattern misses: $bad"; exit 1; }
done
printf 'audacity speedxyz\n' | grep -qiE "$names" && { echo "FAIL: the pattern refuses an ordinary word"; exit 1; }
found=$(git grep -lIiE "$names" -- . ':!tests/sh/test-platform-names.sh'); rc=$?
[ "$rc" -le 1 ] || { echo "FAIL: git grep did not run"; exit 1; }
[ -z "$found" ] || { echo "FAIL: a course platform is named in: $found"; exit 1; }
echo "platform names OK"
