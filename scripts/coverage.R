# L07 coverage gate: covr line coverage over each src/<name>.R, driven by tests/test-<name>.R.
# Exits 1 below 100 percent and prints each uncovered line as file:line. Run from the repo root.
# VERIFY: covr file_coverage, percent_coverage and zero_coverage behaviour is assumed from the covr API, not checked against the installed covr version.
.libPaths(c(file.path(Sys.getenv("HOME"), "R", "library"), .libPaths()))
suppressPackageStartupMessages(library(covr))
root <- getwd()
src <- sort(list.files("src", pattern = "[.]R$", full.names = TRUE))
tests <- file.path("tests", paste0("test-", basename(src)))
stopifnot(all(file.exists(tests)))
cov <- file_coverage(source_files = src, test_files = c("tests/helper.R", tests))
pct <- percent_coverage(cov)
cat(sprintf("coverage %.2f%%\n", pct))
if (pct < 100) {
  z <- zero_coverage(cov)
  file <- sub(paste0("^", root, "/"), "", as.character(z$filename))
  cat(sprintf("uncovered: %s:%d\n", file, as.integer(z$line)), sep = "")
  quit(status = 1)
}
