# L07 coverage gate: covr line coverage over each src/<name>.R, driven by tests/test-<name>.R.
# Prints the pair, each expectation and the lines covered for every source file. Exits 1 on a missing test file, an error or a failed
# expectation or less than 100 percent, and prints each uncovered line as file:line. Run from the repo root.
# VERIFY: covr file_coverage, percent_coverage and zero_coverage behaviour is assumed from the covr API, not checked against the installed covr version.
.libPaths(c(file.path(Sys.getenv("HOME"), "R", "library"), .libPaths()))
suppressPackageStartupMessages(library(covr))
root <- getwd()
short <- function(f) sub(paste0(root, "/"), "", as.character(f), fixed = TRUE)
src <- sort(list.files("src", pattern = "[.]R$", full.names = TRUE))
tests <- file.path("tests", paste0("test-", basename(src)))
paired <- file.exists(tests)
cat(sprintf("%s %s has the test file %s\n", ifelse(paired, "ok   ", "FAIL:"), src, tests), sep = "")
if (!length(src) || !all(paired)) quit(status = 1)
printed <- capture.output(cov <- tryCatch(
  file_coverage(source_files = src, test_files = c("tests/helper.R", tests)),
  error = function(e) e
))
writeLines(printed)
if (inherits(cov, "error")) {
  cat("FAIL: a test file stopped with an error: ", conditionMessage(cov), "\n", sep = "")
  quit(status = 1)
}
if (any(startsWith(printed, "FAIL"))) quit(status = 1)
lines <- tally_coverage(cov, by = "line")
for (f in src) {
  hit <- lines$value[short(lines$filename) == f] > 0
  cat(sprintf("%s %s: the tests ran %d of the %d lines covr counts\n", if (all(hit)) "ok   " else "FAIL:", f, sum(hit), length(hit)))
}
pct <- percent_coverage(cov)
cat(sprintf("coverage %.2f%%\n", pct))
if (pct < 100) {
  z <- zero_coverage(cov)
  cat(sprintf("uncovered: %s:%d\n", short(z$filename), as.integer(z$line)), sep = "")
  quit(status = 1)
}
