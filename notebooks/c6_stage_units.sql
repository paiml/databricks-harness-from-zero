-- Databricks notebook source
-- Stage unit for the W4 capture: one stage, one query, the same aggregate as src/sql/daily_totals.sql.
-- Save a version, add a filter to the query, save again: the version history holds both versions and compares them.

-- COMMAND ----------

SELECT order_date, SUM(amount) AS total_amount
FROM harness_sales.orders
GROUP BY order_date
ORDER BY order_date;
