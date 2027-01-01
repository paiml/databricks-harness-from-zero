#!/bin/sh
# L09 deploy-to-dev: validate, then deploy to the dev target only. Stops on the first failed check.
# --dry-run prints the commands and a receipt, and runs nothing. Prod is never a target here.
# VERIFY: bundle validate and deploy with -t dev (docs.databricks.com/en/dev-tools/bundles).
set -u
target=dev
dry=0
[ "${1:-}" = "--dry-run" ] && dry=1
cli=${DATABRICKS_BIN:-databricks}
# The receipt prints how long the run took. The clock fills no file, so DET002 (reproducible builds) does not apply.
start=$(date +%s)  # bashrs disable-line=DET002
receipt() { echo "receipt: target=$target exit=$1 seconds=$(( $(date +%s) - start ))"; }  # bashrs disable-line=DET002
if [ "$dry" = 1 ]; then
  echo "validate: $cli bundle validate -t $target"
  echo "deploy: $cli bundle deploy -t $target"
  receipt 0
  exit 0
fi
if "$cli" bundle validate -t "$target"; then :; else rc=$?; receipt "$rc"; exit "$rc"; fi
if "$cli" bundle deploy -t "$target"; then rc=0; else rc=$?; fi
receipt "$rc"
exit "$rc"
