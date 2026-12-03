-- Same summary as daily_totals() in src/orders.R, for a Databricks SQL warehouse.
SELECT order_date, SUM(amount) AS total_amount
FROM sales.orders
GROUP BY order_date
ORDER BY order_date;
