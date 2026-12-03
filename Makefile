.PHONY: gate fmt lint test contract dev-worktree dev-worktree-clean

gate: fmt lint test contract

# No R formatter is installed here, so fmt is a parse check of every R source.
fmt:
	Rscript -e 'for (f in list.files(c("src", "tests"), pattern = "[.]R$$", recursive = TRUE, full.names = TRUE)) invisible(parse(f)); cat("fmt OK\n")'

lint:
	sh scripts/lint.sh

test:
	Rscript tests/run.R && sh tests/sh/test-permissions.sh && sh tests/sh/test-worktree.sh && sh tests/sh/test-harness-hook.sh && sh tests/sh/test-stop-hook.sh

contract:
	sh scripts/contract.sh

# Run Claude Code in a throwaway git worktree. Bundle work goes to the dev target only.
#   make dev-worktree NAME=try-it
CLAUDE_BIN ?= claude
NAME ?= scratch
WT ?= ../databricks-claude-$(NAME)

dev-worktree:
	git worktree add -b claude/$(NAME) $(WT)
	cd $(WT) && $(CLAUDE_BIN)

dev-worktree-clean:
	git worktree remove --force $(WT)
	git branch -D claude/$(NAME)
