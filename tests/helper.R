# Base-R assertion helper. testthat is not installed in the build environment, so the
# suite runs with no packages beyond base R (see Q49-REPO.md).
.harness <- new.env()
.harness$passed <- 0L
.harness$failed <- 0L

expect_equal <- function(actual, expected, name = "") {
  if (isTRUE(all.equal(actual, expected))) {
    .harness$passed <- .harness$passed + 1L
  } else {
    .harness$failed <- .harness$failed + 1L
    cat("FAIL:", name, "\n")
  }
  invisible(NULL)
}
