USE retail_customer_intelligence;

-- MySQL 8. Gross sales are positive transaction lines before returns, in GBP.
-- Run USE once (or select this schema in Workbench), then run any question on its own.

-- Q01. What is the total gross revenue?
-- Concepts: SELECT, SUM, ROUND.
-- Multiply units by unit price and round only the final sales total.
SELECT ROUND(SUM(quantity * price), 2) AS gross_revenue_gbp
FROM retail_transactions;

-- Q02. How many unique customers are there?
-- Concepts: COUNT DISTINCT.
-- Count each customer once across all retained transaction lines.
SELECT COUNT(DISTINCT customer_id) AS unique_customers
FROM retail_transactions;

-- Q03. How many distinct orders were placed?
-- Concepts: COUNT DISTINCT.
-- An invoice may contain several lines. Count its number once.
SELECT COUNT(DISTINCT invoice_no) AS distinct_orders
FROM retail_transactions;

-- Q04. What is the overall average order value?
-- Concepts: SUM, COUNT DISTINCT, division.
-- Divide total sales by total invoices so each order has equal weight.
SELECT ROUND(SUM(quantity * price) / NULLIF(COUNT(DISTINCT invoice_no), 0), 2) AS aov_gbp
FROM retail_transactions;

-- Q05. What is the monthly revenue trend?
-- Concepts: DATE_FORMAT, GROUP BY, SUM, ORDER BY.
-- Use year and month together. December 2010 includes only December 1 through 9.
SELECT DATE_FORMAT(invoice_date, '%Y-%m') AS sales_month,
       ROUND(SUM(quantity * price), 2) AS gross_revenue_gbp
FROM retail_transactions
GROUP BY sales_month
ORDER BY sales_month;

-- Q06. What is the monthly order trend?
-- Concepts: GROUP BY, COUNT DISTINCT, ORDER BY.
-- Count separate invoices in each calendar month. December 2010 is partial.
SELECT DATE_FORMAT(invoice_date, '%Y-%m') AS sales_month,
       COUNT(DISTINCT invoice_no) AS distinct_orders
FROM retail_transactions
GROUP BY sales_month
ORDER BY sales_month;

-- Q07. Which are the top 10 merchandise products by revenue?
-- Concepts: WHERE, NOT IN, GROUP BY, correlated subquery, ORDER BY, LIMIT.
-- Rank stock codes using the EDA merchandise exclusions. Fetch one recent description
-- per winning code so changes in product names cannot split or multiply sales.
WITH top_products AS (
    SELECT stock_code, SUM(quantity * price) AS sales_gbp
    FROM retail_transactions
    WHERE stock_code NOT IN ('POST', 'C2', 'M', 'BANK CHARGES', 'TEST001',
                             'TEST002', 'ADJUST', 'ADJUST2', 'D')
    GROUP BY stock_code
    ORDER BY sales_gbp DESC, stock_code
    LIMIT 10
)
SELECT p.stock_code,
       (SELECT t.description FROM retail_transactions AS t
        WHERE t.stock_code = p.stock_code
        ORDER BY t.invoice_date DESC, t.transaction_id DESC LIMIT 1) AS product_name,
       ROUND(p.sales_gbp, 2) AS gross_revenue_gbp
FROM top_products AS p
ORDER BY p.sales_gbp DESC, p.stock_code;

-- Q08. Which are the top 10 countries by revenue?
-- Concepts: GROUP BY, SUM, ORDER BY, LIMIT.
-- Sum gross sales within each customer market and take the ten largest.
SELECT country, ROUND(SUM(quantity * price), 2) AS gross_revenue_gbp
FROM retail_transactions
GROUP BY country
ORDER BY SUM(quantity * price) DESC, country
LIMIT 10;

-- Q09. Who are the top 10 customers by revenue?
-- Concepts: SELECT, ORDER BY, LIMIT.
-- The CLV table already contains one full-period gross sales total per customer.
SELECT customer_id, ROUND(total_revenue_gbp, 2) AS gross_revenue_gbp
FROM customer_clv_aov
ORDER BY total_revenue_gbp DESC, customer_id
LIMIT 10;

-- Q10. What is the average order value by country?
-- Concepts: GROUP BY, SUM, COUNT DISTINCT.
-- Divide each country's gross revenue by the number of distinct invoices in that country.
SELECT country, COUNT(DISTINCT invoice_no) AS distinct_orders,
       ROUND(SUM(quantity * price) / NULLIF(COUNT(DISTINCT invoice_no), 0), 2) AS aov_gbp
FROM retail_transactions
GROUP BY country
ORDER BY aov_gbp DESC, country;

-- Q11. How many customers are repeat versus one-time buyers?
-- Concepts: CASE WHEN, GROUP BY, COUNT.
-- Use the distinct order count in each customer's full-period record.
SELECT CASE WHEN total_orders > 1 THEN 'Repeat' ELSE 'One-time' END AS buyer_type,
       COUNT(*) AS customers
FROM customer_clv_aov
GROUP BY buyer_type
ORDER BY customers DESC;

-- Q12. What is the repeat customer rate?
-- Concepts: CTE, HAVING, COUNT DISTINCT, scalar subquery.
-- Identify buyers with multiple invoices and divide their count by all buyers.
WITH repeat_buyers AS (
    SELECT customer_id
    FROM retail_transactions
    GROUP BY customer_id
    HAVING COUNT(DISTINCT invoice_no) > 1
)
SELECT COUNT(*) AS repeat_customers,
       ROUND(100.0 * COUNT(*) /
             NULLIF((SELECT COUNT(DISTINCT customer_id) FROM retail_transactions), 0), 2)
           AS repeat_customer_pct
FROM repeat_buyers;

-- Q13. What percentage of revenue does each country contribute?
-- Concepts: CTE, GROUP BY, SUM OVER.
-- Compare each market with gross sales across all markets.
WITH country_sales AS (
    SELECT country, SUM(quantity * price) AS sales_gbp
    FROM retail_transactions
    GROUP BY country
)
SELECT country, ROUND(sales_gbp, 2) AS gross_revenue_gbp,
       ROUND(100 * sales_gbp / NULLIF(SUM(sales_gbp) OVER (), 0), 2) AS revenue_pct
FROM country_sales
ORDER BY sales_gbp DESC, country;

-- Q14. How are customers distributed across RFM segments?
-- Concepts: GROUP BY, COUNT, scalar subquery.
-- Each RFM row represents one customer. Report each segment's count and share.
SELECT customer_segment, COUNT(*) AS customers,
       ROUND(100.0 * COUNT(*) / NULLIF((SELECT COUNT(*) FROM rfm_customer_segments), 0), 2)
           AS customer_pct
FROM rfm_customer_segments
GROUP BY customer_segment
ORDER BY customers DESC, customer_segment;

-- Q15. What is the revenue contribution by RFM segment?
-- Concepts: CTE, LEFT JOIN, GROUP BY, SUM OVER.
-- Join sales totals at customer grain using the RFM primary key. Keeping all buyers
-- makes missing RFM assignments visible and preserves the full sales denominator.
WITH segment_sales AS (
    SELECT COALESCE(r.customer_segment, 'Unassigned') AS segment,
           SUM(c.total_revenue_gbp) AS sales_gbp
    FROM customer_clv_aov AS c
    LEFT JOIN rfm_customer_segments AS r ON r.customer_id = c.customer_id
    GROUP BY COALESCE(r.customer_segment, 'Unassigned')
)
SELECT segment, ROUND(sales_gbp, 2) AS gross_revenue_gbp,
       ROUND(100 * sales_gbp / NULLIF(SUM(sales_gbp) OVER (), 0), 2) AS revenue_pct
FROM segment_sales
ORDER BY sales_gbp DESC, segment;

-- Q16. What is the historical customer churn rate?
-- Concepts: CASE WHEN, COUNT, SUM, AVG.
-- Notebook 05 labels observed inactivity of at least 90 days as Churned.
-- Averaging a 1/0 flag gives the fraction of all snapshot customers labeled Churned.
SELECT COUNT(*) AS customers,
       SUM(CASE WHEN churn_status = 'Churned' THEN 1 ELSE 0 END) AS churned_customers,
       ROUND(100 * AVG(CASE WHEN churn_status = 'Churned' THEN 1 ELSE 0 END), 2)
           AS historical_churn_pct
FROM customer_churn;

-- Q17. What is the historical churn rate by RFM segment?
-- Concepts: INNER JOIN, GROUP BY, AVG, CASE WHEN.
-- Match the two customer-level primary keys once, then average the inactivity flag
-- within each segment. Both recency and this churn label reflect past purchasing.
SELECT r.customer_segment, COUNT(*) AS customers,
       SUM(CASE WHEN c.churn_status = 'Churned' THEN 1 ELSE 0 END) AS churned_customers,
       ROUND(100 * AVG(CASE WHEN c.churn_status = 'Churned' THEN 1 ELSE 0 END), 2)
           AS historical_churn_pct
FROM rfm_customer_segments AS r
INNER JOIN customer_churn AS c ON c.customer_id = r.customer_id
GROUP BY r.customer_segment
ORDER BY historical_churn_pct DESC, r.customer_segment;

-- Q18. What is the predicted churn risk distribution among held-out customers?
-- Concepts: GROUP BY, COUNT, scalar subquery, ORDER BY.
-- The model estimates no purchase in the next 90 days. Use only the 676 historical
-- test customers. The saved probability bands start at 0, 0.30 and 0.70.
SELECT risk_level, COUNT(*) AS held_out_customers,
       ROUND(100.0 * COUNT(*) / NULLIF((SELECT COUNT(*) FROM customer_churn_predictions), 0), 2)
           AS held_out_pct
FROM customer_churn_predictions
GROUP BY risk_level
ORDER BY FIELD(risk_level, 'Low Risk', 'Medium Risk', 'High Risk');

-- Q19. What is the revenue contribution by customer value segment?
-- Concepts: CTE, GROUP BY, SUM OVER.
-- Use the assigned historical value bands and their observed gross revenue.
WITH value_sales AS (
    SELECT customer_value_segment, SUM(total_revenue_gbp) AS sales_gbp
    FROM customer_clv_aov
    GROUP BY customer_value_segment
)
SELECT customer_value_segment, ROUND(sales_gbp, 2) AS gross_revenue_gbp,
       ROUND(100 * sales_gbp / NULLIF(SUM(sales_gbp) OVER (), 0), 2) AS revenue_pct
FROM value_sales
ORDER BY sales_gbp DESC, customer_value_segment;

-- Q20. What is the month-over-month revenue growth rate?
-- Concepts: CTEs, GROUP BY, LAG, CASE WHEN.
-- Compare consecutive complete calendar months using unrounded totals. The first
-- month has no baseline. The first worksheet ends on 9 Dec 2010, so its final
-- month is shown with its actual sales and a NULL growth rate.
WITH monthly_sales AS (
    SELECT DATE_FORMAT(invoice_date, '%Y-%m') AS sales_month,
           SUM(quantity * price) AS sales_gbp
    FROM retail_transactions
    GROUP BY sales_month
),
month_pairs AS (
    SELECT sales_month, sales_gbp,
           LAG(sales_gbp) OVER (ORDER BY sales_month) AS previous_sales_gbp
    FROM monthly_sales
)
SELECT sales_month, ROUND(sales_gbp, 2) AS gross_revenue_gbp,
       CASE WHEN sales_month = '2010-12' THEN 'Partial through Dec 9'
            ELSE 'Complete' END AS month_coverage,
       CASE WHEN sales_month <> '2010-12' THEN
            ROUND(100 * (sales_gbp - previous_sales_gbp) / NULLIF(previous_sales_gbp, 0), 2)
       END AS month_over_month_growth_pct
FROM month_pairs
ORDER BY sales_month;
