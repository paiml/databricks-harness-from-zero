# Orders summary over the CC0 fixture. Pure functions: no Databricks connection needed.

read_orders <- function(path) {
  utils::read.csv(path, stringsAsFactors = FALSE)
}

count_orders <- function(orders) {
  nrow(orders)
}

total_amount <- function(orders) {
  round(sum(orders$amount), 2)
}

daily_totals <- function(orders) {
  agg <- stats::aggregate(amount ~ order_date, data = orders, FUN = sum)
  agg <- agg[order(agg$order_date), , drop = FALSE]
  rownames(agg) <- NULL
  agg
}
