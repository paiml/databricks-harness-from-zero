# Lab: add the missing gate

`lab/starter/.claude/hooks/pre_tool_use_guard.sh` is a shorter, earlier copy of the harness hook. It has no prod-deploy rule, which is
the gate you add. It also lacks the harness checks for split or quoted text, large input and missing tools; the lab does not need them.
Run `sh scripts/lab_check.sh lab/starter/.claude/hooks/pre_tool_use_guard.sh`: it fails, because a
prod deploy is not refused. Add the `RULE-PROD-DEPLOY` line back, then run it again; it passes.

The harness hook has more `RULE-PROD-DEPLOY` lines, for other ways to name the target. The lab needs only the first one,
which reads `$cmd`; the later ones use variables the starter does not set.
