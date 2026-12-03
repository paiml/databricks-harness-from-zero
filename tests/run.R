# Test runner: sources every tests/test-*.R and exits 1 on any failed expectation.
source("tests/helper.R")
files <- sort(list.files("tests", pattern = "^test-.*[.]R$", full.names = TRUE))
for (f in files) source(f, local = new.env())
cat(sprintf("%d expectation(s) passed, %d failed\n", .harness$passed, .harness$failed))
if (.harness$failed > 0L) quit(status = 1)
