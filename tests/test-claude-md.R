# CLAUDE.md is read every session, so it must stay small and hold no secrets.
claude <- readLines("CLAUDE.md", warn = FALSE)
bytes <- sum(nchar(claude, type = "bytes") + 1L)
expect_equal(bytes < 1024L, TRUE, "CLAUDE.md is under 1024 bytes")
leak <- grepl("https?://|dapi[0-9a-f]{8,}|token[ =:]|password|secret", claude, ignore.case = TRUE)
expect_equal(any(leak), FALSE, "CLAUDE.md holds no host, token or secret pattern")
expect_equal(any(grepl("bundle deploy -t prod", claude)), TRUE, "CLAUDE.md names the command bundle deploy -t prod")

# The sandbox table CLAUDE.md names must be the table daily_totals.sql reads.
sql <- readLines("src/sql/daily_totals.sql", warn = FALSE)
table <- sub(".*FROM ([A-Za-z_.]+).*", "\\1", grep("FROM ", sql, value = TRUE)[1])
expect_equal(any(grepl(table, claude, fixed = TRUE)), TRUE, "CLAUDE.md names the table daily_totals.sql reads")

# Every Databricks product-behaviour bullet must carry a VERIFY mark.
product <- grepl("^[[:space:]]*[-*+] ", claude) & grepl("databricks|catalog|warehouse|unity", claude, ignore.case = TRUE)
expect_equal(all(grepl("VERIFY", claude[product], fixed = TRUE)), TRUE, "CLAUDE.md marks every bullet on Databricks with VERIFY")
