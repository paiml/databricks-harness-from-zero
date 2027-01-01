# Lab: add the missing gate

`lab/starter/.claude/hooks/pre_tool_use_guard.sh` is the harness hook with the prod-deploy rule removed.
Run `sh scripts/lab_check.sh lab/starter/.claude/hooks/pre_tool_use_guard.sh`: it fails, because a
prod deploy is not refused. Add the `RULE-PROD-DEPLOY` line back, then run it again; it passes.

The harness hook has more `RULE-PROD-DEPLOY` lines, for other ways to name the target. The lab needs only the first one,
which reads `$cmd`; the later ones use variables the starter does not set.
