#!/bin/sh
# Runs each test file it is given, in order, and stops at the first that fails. A test that passes shows its last line,
# where each test prints its total. If that line is empty it fails. A test that fails shows everything it printed.
set -u
[ "$#" -gt 0 ] || { echo "run_tests: no test files given" >&2; exit 1; }
out=$(mktemp) || exit 1
trap 'rm -f "${out:?}"' EXIT
trap 'exit 1' INT TERM
for t in "$@"; do
  case $t in *.R) run=Rscript ;; *) run=sh ;; esac
  if "$run" "$t" > "$out" 2>&1; then
    if ! tail -n 1 "$out" | grep '[^[:space:]]'; then
      cat "$out"
      echo "FAIL: $t passed but its last line is empty"
      exit 1
    fi
  else
    cat "$out"
    echo "FAIL: $t"
    exit 1
  fi
done
