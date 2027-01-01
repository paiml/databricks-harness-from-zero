-- Sample schema diff for the UC reviewer (L10). Synthetic, written for this repo, CC0.
--- a/harness_sales.orders
+++ b/harness_sales.orders
@@ -1,4 +1,4 @@
 order_id BIGINT
-order_date DATE
+order_date TIMESTAMP
 amount DECIMAL(10,2)
-channel STRING
+ALTER TABLE harness_sales.orders DROP COLUMN channel;
