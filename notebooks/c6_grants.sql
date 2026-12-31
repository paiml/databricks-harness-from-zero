-- Databricks notebook source
-- Grants beside the written tool list: the written rule is read only, so the catalog must say SELECT and nothing more.
-- Run c6_setup_orders.sql first. SHOW GRANTS also lists privileges inherited from the schema and the catalog.
-- VERIFY: the group `account users` exists in every account. If yours differs, use a group you own.
-- Not executed on Databricks by this repo.

-- COMMAND ----------

GRANT SELECT ON TABLE sales.orders TO `account users`;

-- COMMAND ----------

-- Look for MODIFY or ALL PRIVILEGES in the actionType column. There should be none for the group.
SHOW GRANTS ON TABLE sales.orders;

-- COMMAND ----------

-- Reset: take the grant back.
REVOKE SELECT ON TABLE sales.orders FROM `account users`;
