-- Databricks notebook source
-- Stage unit for the W4 capture: one stage, one query, the same aggregate as src/sql/daily_totals.sql.
-- Save this notebook twice with a change in the comment above, so Revision History holds two revisions.

-- COMMAND ----------

SELECT order_date, SUM(amount) AS total_amount
FROM harness_sales.orders
GROUP BY order_date
ORDER BY order_date;
