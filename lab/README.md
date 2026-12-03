# Lab: add the missing gate

`lab/starter/.claude/hooks/pre_tool_use_guard.sh` is the harness hook with the prod-deploy rule removed.
Run `sh scripts/lab_check.sh lab/starter/.claude/hooks/pre_tool_use_guard.sh`: it fails, because a
prod deploy is not refused. Add the `RULE-PROD-DEPLOY` line back, then run it again; it passes.
