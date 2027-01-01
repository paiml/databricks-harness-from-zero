-- Databricks notebook source
-- Setup for schema harness_sales: the orders table that daily_totals.sql, c6_stage_units.sql and c6_grants.sql read (CC0 fixture).
-- Run the schema cell and the volume cell, then upload fixtures/orders.csv to /Volumes/workspace/harness_sales/raw/orders.csv in Catalog Explorer, then run the table cell.
-- Whether this was run on Databricks: see docs/c6/RUN-ON-DATABRICKS.md.

-- COMMAND ----------

CREATE SCHEMA IF NOT EXISTS harness_sales;

-- COMMAND ----------

CREATE VOLUME IF NOT EXISTS workspace.harness_sales.raw;

-- COMMAND ----------

CREATE OR REPLACE TABLE harness_sales.orders AS
SELECT
  CAST(order_id AS INT) AS order_id,
  CAST(order_date AS DATE) AS order_date,
  CAST(customer AS STRING) AS customer,
  CAST(amount AS DECIMAL(10, 2)) AS amount
FROM read_files('/Volumes/workspace/harness_sales/raw/orders.csv', format => 'csv', header => true);
