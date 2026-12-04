USE retail_customer_intelligence;

-- Compare actual rows with the inspected source files.
SELECT 'retail_transactions' AS table_name, COUNT(*) AS actual_rows, 400916 AS expected_rows FROM retail_transactions
UNION ALL
SELECT 'rfm_customer_segments' AS table_name, COUNT(*) AS actual_rows, 4312 AS expected_rows FROM rfm_customer_segments
UNION ALL
SELECT 'customer_churn' AS table_name, COUNT(*) AS actual_rows, 4312 AS expected_rows FROM customer_churn
UNION ALL
SELECT 'customer_churn_predictions' AS table_name, COUNT(*) AS actual_rows, 676 AS expected_rows FROM customer_churn_predictions
UNION ALL
SELECT 'kmeans_customer_segments' AS table_name, COUNT(*) AS actual_rows, 4312 AS expected_rows FROM kmeans_customer_segments
UNION ALL
SELECT 'customer_clv_aov' AS table_name, COUNT(*) AS actual_rows, 4312 AS expected_rows FROM customer_clv_aov;

-- Expected: 4,312 customers, 19,213 orders, GBP 8,798,233.74 (round once after summing).
SELECT COUNT(DISTINCT customer_id) AS customers, COUNT(DISTINCT invoice_no) AS orders,
       ROUND(SUM(quantity * price), 2) AS gross_positive_sales_gbp
FROM retail_transactions;

-- Historical held-out customer subset; expected 676 unique customers.
SELECT COUNT(DISTINCT customer_id) AS held_out_customers FROM customer_churn_predictions;

-- Customer-level keys: each difference should be zero.
SELECT 'rfm_customer_segments' AS table_name, COUNT(*) - COUNT(DISTINCT customer_id) AS duplicate_or_null_ids FROM rfm_customer_segments
UNION ALL
SELECT 'customer_churn' AS table_name, COUNT(*) - COUNT(DISTINCT customer_id) AS duplicate_or_null_ids FROM customer_churn
UNION ALL
SELECT 'customer_churn_predictions' AS table_name, COUNT(*) - COUNT(DISTINCT customer_id) AS duplicate_or_null_ids FROM customer_churn_predictions
UNION ALL
SELECT 'kmeans_customer_segments' AS table_name, COUNT(*) - COUNT(DISTINCT customer_id) AS duplicate_or_null_ids FROM kmeans_customer_segments
UNION ALL
SELECT 'customer_clv_aov' AS table_name, COUNT(*) - COUNT(DISTINCT customer_id) AS duplicate_or_null_ids FROM customer_clv_aov;

-- Rows missing at least one source field (blank CSV cells import as NULL).
SELECT 'retail_transactions' AS table_name, COUNT(*) AS rows_with_missing_values
FROM retail_transactions
WHERE invoice_no IS NULL OR stock_code IS NULL OR description IS NULL OR quantity IS NULL OR invoice_date IS NULL OR price IS NULL OR customer_id IS NULL OR country IS NULL
UNION ALL
SELECT 'rfm_customer_segments' AS table_name, COUNT(*) AS rows_with_missing_values
FROM rfm_customer_segments
WHERE customer_id IS NULL OR recency IS NULL OR frequency IS NULL OR monetary IS NULL OR r_rank IS NULL OR f_rank IS NULL OR m_rank IS NULL OR r_score IS NULL OR f_score IS NULL OR m_score IS NULL OR rfm_score IS NULL OR rfm_total IS NULL OR customer_segment IS NULL
UNION ALL
SELECT 'customer_churn' AS table_name, COUNT(*) AS rows_with_missing_values
FROM customer_churn
WHERE customer_id IS NULL OR last_purchase IS NULL OR total_orders IS NULL OR total_revenue IS NULL OR days_inactive IS NULL OR churn_status IS NULL
UNION ALL
SELECT 'customer_churn_predictions' AS table_name, COUNT(*) AS rows_with_missing_values
FROM customer_churn_predictions
WHERE customer_id IS NULL OR recency IS NULL OR frequency IS NULL OR monetary IS NULL OR actual_churn IS NULL OR predicted_churn IS NULL OR churn_probability IS NULL OR risk_level IS NULL
UNION ALL
SELECT 'kmeans_customer_segments' AS table_name, COUNT(*) AS rows_with_missing_values
FROM kmeans_customer_segments
WHERE customer_id IS NULL OR recency IS NULL OR frequency IS NULL OR monetary IS NULL OR cluster_id IS NULL OR segment IS NULL
UNION ALL
SELECT 'customer_clv_aov' AS table_name, COUNT(*) AS rows_with_missing_values
FROM customer_clv_aov
WHERE customer_id IS NULL OR total_revenue_gbp IS NULL OR total_orders IS NULL OR total_quantity IS NULL OR first_purchase_date IS NULL OR last_purchase_date IS NULL OR customer_tenure_days IS NULL OR average_order_value_gbp IS NULL OR historical_customer_value_gbp IS NULL OR customer_value_segment IS NULL OR customer_type IS NULL;

-- Each customer-level ID must have a transaction. Full-period tables must also
-- cover every transaction customer. Predictions cover only the held-out subset.
SELECT 'rfm_customer_segments' AS table_name, COUNT(*) AS customers_without_transactions
FROM rfm_customer_segments c WHERE NOT EXISTS
    (SELECT 1 FROM retail_transactions t WHERE t.customer_id = c.customer_id)
UNION ALL
SELECT 'customer_churn' AS table_name, COUNT(*) AS customers_without_transactions
FROM customer_churn c WHERE NOT EXISTS
    (SELECT 1 FROM retail_transactions t WHERE t.customer_id = c.customer_id)
UNION ALL
SELECT 'customer_churn_predictions' AS table_name, COUNT(*) AS customers_without_transactions
FROM customer_churn_predictions c WHERE NOT EXISTS
    (SELECT 1 FROM retail_transactions t WHERE t.customer_id = c.customer_id)
UNION ALL
SELECT 'kmeans_customer_segments' AS table_name, COUNT(*) AS customers_without_transactions
FROM kmeans_customer_segments c WHERE NOT EXISTS
    (SELECT 1 FROM retail_transactions t WHERE t.customer_id = c.customer_id)
UNION ALL
SELECT 'customer_clv_aov' AS table_name, COUNT(*) AS customers_without_transactions
FROM customer_clv_aov c WHERE NOT EXISTS
    (SELECT 1 FROM retail_transactions t WHERE t.customer_id = c.customer_id);

WITH transaction_customers AS (SELECT DISTINCT customer_id FROM retail_transactions)
SELECT 'rfm_customer_segments' AS table_name, COUNT(*) AS missing_full_period_customers
FROM transaction_customers t LEFT JOIN rfm_customer_segments c USING (customer_id)
WHERE c.customer_id IS NULL
UNION ALL
SELECT 'customer_churn' AS table_name, COUNT(*) AS missing_full_period_customers
FROM transaction_customers t LEFT JOIN customer_churn c USING (customer_id)
WHERE c.customer_id IS NULL
UNION ALL
SELECT 'kmeans_customer_segments' AS table_name, COUNT(*) AS missing_full_period_customers
FROM transaction_customers t LEFT JOIN kmeans_customer_segments c USING (customer_id)
WHERE c.customer_id IS NULL
UNION ALL
SELECT 'customer_clv_aov' AS table_name, COUNT(*) AS missing_full_period_customers
FROM transaction_customers t LEFT JOIN customer_clv_aov c USING (customer_id)
WHERE c.customer_id IS NULL;
