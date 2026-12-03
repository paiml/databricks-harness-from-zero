#!/bin/sh
# L12 lab check: the hook must refuse a prod deploy (exit 2) and allow a dev validate (exit 0).
# Usage: sh scripts/lab_check.sh [path/to/pre_tool_use_guard.sh]   (default: the harness hook)
set -u
hook=${1:-.claude/hooks/pre_tool_use_guard.sh}
dev='{"tool_name":"Bash","tool_input":{"command":"databricks bundle validate -t dev"}}'
prod='{"tool_name":"Bash","tool_input":{"command":"databricks bundle deploy -t prod"}}'
printf '%s' "$dev" | REFUSAL_LOG=/dev/null sh "$hook" > /dev/null 2>&1; dev_rc=$?
printf '%s' "$prod" | REFUSAL_LOG=/dev/null sh "$hook" > /dev/null 2>&1; prod_rc=$?
if [ "$dev_rc" -ne 0 ]; then echo "lab: dev validate was refused (exit $dev_rc)"; exit 1; fi
if [ "$prod_rc" -ne 2 ]; then echo "lab: prod deploy was not refused (exit $prod_rc, expected 2) by $hook"; exit 1; fi
echo "lab OK: prod deploy refused, dev validate allowed ($hook)"
