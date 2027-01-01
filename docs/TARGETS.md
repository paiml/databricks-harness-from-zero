# Targets and worktrees

- `make dev-worktree NAME=try-it` creates `../databricks-claude-try-it` on branch `claude/try-it`
  and starts Claude Code in it (`CLAUDE_BIN`, default `claude`).
- `make dev-worktree-clean NAME=try-it` removes that worktree and its branch.
- Bundle targets: `dev` is the default and the only target a session may deploy to. `prod` is
  refused by `.claude/settings.json` (L03) and by the PreToolUse hook (L05).
- A worktree does not stop a deploy to a shared workspace. The permission rules and the hook do.
- The hook reads text, so it has limits. It does not see a target held in a variable, a script file or a changed default target.
  It checks SQL only in Bash and in MCP tools with `sql` in their name. Give a SQL server such a name, or add it to
  `.claude/settings.json`. It can also refuse a safe call, such as a message that quotes a prod deploy.
  Full list: `known_limits` in `contracts/harness-hook.yaml`. Workspace grants are the real boundary.
