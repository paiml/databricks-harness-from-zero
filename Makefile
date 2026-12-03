.PHONY: gate fmt lint test contract

gate: fmt lint test contract

# No R formatter is installed here, so fmt is a parse check of every R source.
fmt:
	Rscript -e 'for (f in list.files(c("src", "tests"), pattern = "[.]R$$", recursive = TRUE, full.names = TRUE)) invisible(parse(f)); cat("fmt OK\n")'

lint:
	sh scripts/lint.sh

test:
	Rscript tests/run.R && sh tests/sh/test-permissions.sh

contract:
	sh scripts/contract.sh
