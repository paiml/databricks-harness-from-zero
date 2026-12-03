# CLAUDE.md is read every session, so it must stay small and hold no secrets.
claude <- readLines("CLAUDE.md", warn = FALSE)
bytes <- sum(nchar(claude, type = "bytes") + 1L)
expect_equal(bytes < 1024L, TRUE, "CLAUDE.md is under 1024 bytes")
leak <- grepl("https?://|dapi[0-9a-f]{8,}|token[ =:]|password|secret", claude, ignore.case = TRUE)
expect_equal(any(leak), FALSE, "CLAUDE.md holds no host, token or secret pattern")
expect_equal(any(grepl("bundle deploy -t prod", claude)), TRUE, "CLAUDE.md names the prod deploy rule")
