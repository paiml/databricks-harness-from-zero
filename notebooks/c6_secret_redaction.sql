-- Databricks notebook source
-- A secret read from a scope by name. The output must read [REDACTED], not the value.
-- The scope holds a dummy value, set up from the terminal: see docs/c6/RUN-ON-DATABRICKS.md, lesson 2.2.3.
-- Redaction covers the literal value only, so treat it as a backstop. Never print a real credential to prove it exists.
-- Whether this was run on Databricks: see docs/c6/RUN-ON-DATABRICKS.md.

-- COMMAND ----------

SELECT secret('harness-demo', 'demo-key') AS demo_key;
