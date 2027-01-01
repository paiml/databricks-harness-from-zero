-- Databricks notebook source
-- Grants beside the written tool list: the written rule is read only, so the catalog must say SELECT and nothing more.
-- Run c6_setup_orders.sql first. SHOW GRANTS also lists privileges inherited from the schema and the catalog.
-- The group `account users` is built in: it holds every user of the account.
-- Whether this was run on Databricks: see docs/c6/RUN-ON-DATABRICKS.md.

-- COMMAND ----------

GRANT SELECT ON TABLE harness_sales.orders TO `account users`;

-- COMMAND ----------

-- Look for MODIFY or ALL PRIVILEGES in the actionType column. There should be none for the group.
SHOW GRANTS ON TABLE harness_sales.orders;

-- COMMAND ----------

-- Reset: take the grant back.
REVOKE SELECT ON TABLE harness_sales.orders FROM `account users`;
