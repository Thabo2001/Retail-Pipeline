-- QUESTION 4 ANSWERING BUSINESS QUESTIONS
use retail;
-- A. Monthly sales performance 
SELECT d.calendar_year,
       d.month_num,
       d.month_name                    AS month,
       COUNT(DISTINCT f.order_id)      AS number_of_orders,
       SUM(f.quantity)                 AS total_quantity,
       SUM(f.net_amount)               AS total_revenue
FROM fact_sales f
JOIN dim_date d          ON d.date_key = f.date_key
JOIN dim_order_status os ON os.order_status_key = f.order_status_key
WHERE os.order_status <> 'Cancelled'
GROUP BY d.calendar_year, d.month_num, d.month_name
ORDER BY d.calendar_year, d.month_num;

-- B. Top Five Products per revenue 
SELECT p.product_name          AS product,
       cat.category_name       AS product_category,
       SUM(f.quantity)         AS quantity_sold,
       SUM(f.net_amount)       AS revenue
FROM fact_sales f
JOIN dim_product p       ON p.product_key = f.product_key
JOIN dim_category cat    ON cat.category_key = p.category_key
JOIN dim_order_status os ON os.order_status_key = f.order_status_key
WHERE os.order_status <> 'Cancelled'
GROUP BY p.product_key, p.product_name, cat.category_name
ORDER BY revenue DESC
LIMIT 5;

-- C. Highest Value Customers
SELECT cu.customer_name                AS customer,
       cu.customer_country             AS country,
       COUNT(DISTINCT f.order_id)      AS number_of_orders,
       SUM(f.net_amount)               AS total_revenue
FROM fact_sales f
JOIN dim_customer cu     ON cu.customer_key = f.customer_key
JOIN dim_order_status os ON os.order_status_key = f.order_status_key
WHERE os.order_status <> 'Cancelled'
  AND cu.is_unknown = 0
GROUP BY cu.customer_key, cu.customer_name, cu.customer_country
ORDER BY total_revenue DESC
LIMIT 10;


-- D. Sales Channel performance 
SELECT ch.channel_name                                         AS sales_channel,
       COUNT(DISTINCT f.order_id)                              AS number_of_orders,
       COUNT(DISTINCT CASE WHEN cu.is_unknown = 0
                           THEN cu.customer_key END)           AS number_of_customers,
       SUM(f.net_amount)                                       AS total_revenue,
       ROUND(SUM(f.net_amount) / COUNT(DISTINCT f.order_id), 2) AS average_order_value
FROM fact_sales f
JOIN dim_sales_channel ch ON ch.channel_key = f.channel_key
JOIN dim_customer cu      ON cu.customer_key = f.customer_key
JOIN dim_order_status os  ON os.order_status_key = f.order_status_key
WHERE os.order_status <> 'Cancelled'
GROUP BY ch.channel_key, ch.channel_name
ORDER BY total_revenue DESC;

-- E. Product category performance 
SELECT cat.category_name                                              AS product_category,
       SUM(f.net_amount)                                              AS total_revenue,
       ROUND(100 * SUM(f.net_amount) / SUM(SUM(f.net_amount)) OVER (), 2) AS pct_of_overall_revenue
FROM fact_sales f
JOIN dim_product p       ON p.product_key = f.product_key
JOIN dim_category cat    ON cat.category_key = p.category_key
JOIN dim_order_status os ON os.order_status_key = f.order_status_key
WHERE os.order_status <> 'Cancelled'
GROUP BY cat.category_key, cat.category_name
ORDER BY total_revenue DESC;