#!/bin/sh
# L09: the deploy-to-dev skill's script validates then deploys to dev only, and stops on a failed check.
set -u
script=scripts/deploy_dev.sh
skill=.claude/skills/deploy-dev/SKILL.md
fail=0
out=$(sh "$script" --dry-run 2>&1); rc=$?
lines=$(printf '%s\n' "$out" | grep -c .)
if [ "$rc" -ne 0 ] || [ "$lines" -ne 3 ]; then
  fail=$((fail + 1)); echo "FAIL: dry-run exit $rc with $lines lines, expected 0 and 3"
fi
if printf '%s' "$out" | grep -q -- '-t prod'; then
  fail=$((fail + 1)); echo "FAIL: dry-run printed a prod target"
fi
printf '%s' "$out" | grep -q 'bundle validate -t dev' || { fail=$((fail + 1)); echo "FAIL: dry-run lacks validate -t dev"; }
printf '%s' "$out" | grep -q 'bundle deploy -t dev' || { fail=$((fail + 1)); echo "FAIL: dry-run lacks deploy -t dev"; }
printf '%s' "$out" | grep -q '^receipt: target=dev exit=' || { fail=$((fail + 1)); echo "FAIL: dry-run lacks the receipt line"; }
[ -f "$skill" ] && grep -q 'scripts/deploy_dev.sh' "$skill" || { fail=$((fail + 1)); echo "FAIL: $skill missing or does not call the script"; }
if [ -f "$skill" ] && grep -q -- '-t prod' "$skill"; then
  fail=$((fail + 1)); echo "FAIL: $skill names a prod target"
fi
grep -qE '^effort: (low|medium|high|xhigh)$' "$skill" || { fail=$((fail + 1)); echo "FAIL: $skill pins no effort"; }
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "${tmp:?}"' EXIT
cat > "$tmp/fake-fail" <<'STUB'
#!/bin/sh
echo "$*" >> "$LOG"
case "$*" in *${FAIL_ON:-never-matches}*) exit 1 ;; esac
exit 0
STUB
chmod +x "$tmp/fake-fail"
LOG="$tmp/log-fail" FAIL_ON=validate DATABRICKS_BIN="$tmp/fake-fail" sh "$script" > "$tmp/out-fail" 2>&1; rc=$?
if [ "$rc" -eq 0 ] || grep -q deploy "$tmp/log-fail" 2>/dev/null || ! grep -q 'receipt: target=dev exit=1' "$tmp/out-fail"; then
  fail=$((fail + 1)); echo "FAIL: failed validate gave exit $rc, expected non-zero, no deploy, receipt exit=1"
fi
LOG="$tmp/log-ok" DATABRICKS_BIN="$tmp/fake-fail" sh "$script" > "$tmp/out-ok" 2>&1; rc=$?
if [ "$rc" -ne 0 ] || ! grep -q 'bundle deploy -t dev' "$tmp/log-ok"; then
  fail=$((fail + 1)); echo "FAIL: green path gave exit $rc or no deploy to dev"
fi
[ "$fail" -eq 0 ] || exit 1
echo "deploy-dev OK: dry-run prints validate, deploy dev and receipt; a failed check stops before deploy"
