source("src/orders.R")

orders <- read_orders("fixtures/orders.csv")
expect_equal(count_orders(orders), 12L, "count_orders counts the 12 fixture rows")
expect_equal(total_amount(orders), 113, "total_amount sums the fixture to 113.00")

daily <- daily_totals(orders)
expect_equal(c(nrow(daily), length(unique(daily$order_date))), c(4L, 4L), "daily_totals has 4 rows, one per day")
expect_equal(daily$order_date, c("2026-01-05", "2026-01-06", "2026-01-07", "2026-01-08"), "daily_totals is sorted by date")
expect_equal(daily$amount, c(34.75, 22.75, 41.75, 13.75), "daily_totals sums each day: 34.75, 22.75, 41.75 and 13.75")
