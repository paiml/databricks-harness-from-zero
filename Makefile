.PHONY: gate fmt lint test contract gate-coverage lab-check c6-lab1-check dev-worktree dev-worktree-clean

gate: fmt lint test contract gate-coverage

# No R formatter is installed here, so fmt is a parse check of every R source.
fmt:
	Rscript -e 'for (f in list.files(c("src", "tests"), pattern = "[.]R$$", recursive = TRUE, full.names = TRUE)) invisible(parse(f)); cat("fmt OK\n")'

lint:
	sh scripts/lint.sh

test:
	Rscript tests/run.R && sh tests/sh/test-permissions.sh && sh tests/sh/test-worktree.sh && sh tests/sh/test-harness-hook.sh && sh tests/sh/test-stop-hook.sh && sh tests/sh/test-coverage.sh && sh tests/sh/test-contract.sh && sh tests/sh/test-deploy-dev.sh && sh tests/sh/test-uc-reviewer.sh && sh tests/sh/test-report.sh && sh tests/sh/test-lab.sh && sh tests/sh/test-c6-lab1.sh

# L12: HOOK=lab/starter/.claude/hooks/pre_tool_use_guard.sh must exit non-zero; the default must exit 0.
HOOK ?= .claude/hooks/pre_tool_use_guard.sh
lab-check:
	sh scripts/lab_check.sh $(HOOK)

# C6 lab 1: the learner's harness map (default harness-map.md in the repo root). See lab/c6/lab1/README.md.
MAP ?= harness-map.md
c6-lab1-check:
	sh scripts/c6_lab1_check.sh $(MAP)

contract:
	sh scripts/contract.sh

# L07: covr line coverage over src/ must be 100 percent. covr lives in the user library. VERIFY: covr behaviour assumed, not checked against the installed version.
gate-coverage:
	Rscript scripts/coverage.R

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
