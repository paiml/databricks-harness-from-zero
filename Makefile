# Drop half-written targets when a recipe fails, and use no built-in rules.
.DELETE_ON_ERROR:
.SUFFIXES:

.PHONY: gate fmt lint test contract gate-coverage lab-check c6-lab1-check c6-lab2-check c6-lab3-check dev-worktree dev-worktree-clean

gate: fmt lint test contract gate-coverage

# No R formatter is installed here, so fmt is a parse check of every R source.
fmt:
	Rscript -e 'for (f in list.files(c("src", "tests"), pattern = "[.]R$$", recursive = TRUE, full.names = TRUE)) invisible(parse(f)); cat("fmt OK\n")'

lint:
	sh scripts/lint.sh

# Each test shows its last line here, the total. The tests of the terminal demos (docs/c6) print a line per check when run alone.
test:
	sh scripts/run_tests.sh tests/run.R tests/sh/test-platform-names.sh tests/sh/test-permissions.sh tests/sh/test-worktree.sh tests/sh/test-harness-hook.sh tests/sh/test-stop-hook.sh tests/sh/test-coverage.sh tests/sh/test-contract.sh tests/sh/test-deploy-dev.sh tests/sh/test-uc-reviewer.sh tests/sh/test-report.sh tests/sh/test-lab.sh tests/sh/test-c6-lab1.sh tests/sh/test-c6-labs.sh tests/sh/test-c6-demos.sh tests/sh/test-check-lines.sh

# L12: HOOK=lab/starter/.claude/hooks/pre_tool_use_guard.sh must exit non-zero; the default must exit 0.
HOOK ?= .claude/hooks/pre_tool_use_guard.sh
lab-check:
	sh scripts/lab_check.sh $(HOOK)

# C6 lab 1: the learner's harness map (default harness-map.md in the repo root). See lab/c6/lab1/README.md.
MAP ?= harness-map.md
c6-lab1-check:
	sh scripts/c6_lab1_check.sh $(MAP)

# C6 labs 2 and 3: the learner's SQL file, run in duckdb against fixtures/match.csv. See lab/c6/lab2 and lab/c6/lab3.
LAB2 ?= heldout.sql
c6-lab2-check:
	sh scripts/c6_sql_check.sh "c6 lab 2" $(LAB2) tests/c6/lab2_expected.csv

LAB3 ?= season_drift.sql
c6-lab3-check:
	sh scripts/c6_sql_check.sh "c6 lab 3" $(LAB3) tests/c6/lab3_expected.csv

contract:
	sh scripts/contract.sh

# The three checks below also run in the CI job `gate`, each as its own step after `make gate`. They are not part of
# `make gate`, which stays at the five checks lesson 1.1.5 shows and does not need pmat.
.PHONY: json-check contract-shapes comply test-ci-checks

json-check:
	sh scripts/json_check.sh

# The vocabulary, the SHACL shapes, and contracts.nt against a fresh extraction. Needs pv and the ref origin/main.
contract-shapes:
	pv lint contracts --gate sigma
	pv lint contracts --gate shapes
	pv extract contracts --check

# Needs pmat and a signed-in gh: CB-2100 reads on GitHub which checks are required.
comply:
	pmat comply check

# Plants a fault for each of the three, and each must fail. Then lesson 1.1.5 as the guide shows it, which runs make gate.
test-ci-checks:
	sh tests/sh/test-ci-checks.sh
	sh tests/sh/test-gate-demo.sh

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
