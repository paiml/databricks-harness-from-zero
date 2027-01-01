#!/bin/sh
# L12: the lab check passes on the full hook and fails on the starter, which is missing the prod-deploy rule.
# The rollout checklist names every gate the team must see green.
set -u
fail=0
sh scripts/lab_check.sh .claude/hooks/pre_tool_use_guard.sh > /dev/null 2>&1 || { fail=$((fail + 1)); echo "FAIL: lab check fails on the full hook"; }
out=$(sh scripts/lab_check.sh lab/starter/.claude/hooks/pre_tool_use_guard.sh 2>&1); rc=$?
if [ "$rc" -eq 0 ] || ! printf '%s' "$out" | grep -q 'prod'; then
  fail=$((fail + 1)); echo "FAIL: lab check exit $rc on the starter, expected non-zero naming prod"
fi
[ -f docs/ROLLOUT.md ] || { fail=$((fail + 1)); echo "FAIL: docs/ROLLOUT.md missing"; }
for item in 'CLAUDE.md' 'permissions' 'hook' 'coverage' 'contract' 'deploy-dev' 'refusal log'; do
  grep -qi "$item" docs/ROLLOUT.md 2>/dev/null || { fail=$((fail + 1)); echo "FAIL: ROLLOUT.md lacks '$item'"; }
done
# AGENTS.md is for agents that do not read CLAUDE.md: the same rules, and both put the contract first.
cmp -s CLAUDE.md AGENTS.md || { fail=$((fail + 1)); echo "FAIL: AGENTS.md is missing or differs from CLAUDE.md"; }
grep -qi "contract-first" CLAUDE.md || { fail=$((fail + 1)); echo "FAIL: CLAUDE.md has no contract-first rule"; }
[ "$fail" -eq 0 ] || exit 1
echo "lab OK: lab check passes on the harness, fails on the starter, rollout checklist complete"
