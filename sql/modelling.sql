-- 1. Create tables that  abide by the STAR model Fact-Sales, Dimensions: customer, sales channel, product, payment_method, order_status, date 
USE retail;

-- change the default coallition of the database so that it matches clean_retail
ALTER DATABASE retail CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;

CREATE TABLE dim_customer (
    customer_key     INT AUTO_INCREMENT PRIMARY KEY,
    customer_id      VARCHAR(50) NOT NULL UNIQUE,
    customer_name    VARCHAR(100) NOT NULL,
    customer_country VARCHAR(100) NOT NULL,
    is_unknown       TINYINT NOT NULL DEFAULT 0
);

CREATE TABLE dim_category (
    category_key  INT AUTO_INCREMENT PRIMARY KEY,
    category_name VARCHAR(100) NOT NULL UNIQUE
);

CREATE TABLE dim_product (
    product_key  INT AUTO_INCREMENT PRIMARY KEY,
    product_id   VARCHAR(50) NOT NULL UNIQUE,
    product_name VARCHAR(150) NOT NULL,
    category_key INT NOT NULL,
    FOREIGN KEY (category_key) REFERENCES dim_category (category_key)
);

CREATE TABLE dim_sales_channel (
    channel_key  INT AUTO_INCREMENT PRIMARY KEY,
    channel_name VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE dim_payment_method (
    payment_method_key INT AUTO_INCREMENT PRIMARY KEY,
    payment_method     VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE dim_order_status (
    order_status_key INT AUTO_INCREMENT PRIMARY KEY,
    order_status     VARCHAR(50) NOT NULL UNIQUE
);

-- create date table
CREATE TABLE dim_date (
    date_key         INT PRIMARY KEY,           -- YYYYMMDD
    full_date        DATE NOT NULL UNIQUE,
    calendar_year    SMALLINT NOT NULL,
    calendar_quarter TINYINT NOT NULL,
    month_num        TINYINT NOT NULL,
    month_name       VARCHAR(10) NOT NULL,
    day_of_month     TINYINT NOT NULL,
    day_name         VARCHAR(10) NOT NULL,
    is_weekend       TINYINT NOT NULL
);


CREATE TABLE fact_sales (
    sales_key          INT AUTO_INCREMENT PRIMARY KEY,
    source_raw_id      INT NULL,                 -- traces back to clean_retail
    order_id           VARCHAR(50) NOT NULL,    
    date_key           INT NOT NULL,
    customer_key       INT NOT NULL,
    product_key        INT NOT NULL,
    channel_key        INT NOT NULL,
    payment_method_key INT NOT NULL,
    order_status_key   INT NOT NULL,
    quantity           INT NOT NULL,
    unit_price         DECIMAL(10,2) NOT NULL,
    discount           DECIMAL(5,4) NOT NULL,
    gross_amount       DECIMAL(12,2) NOT NULL,
    discount_amount    DECIMAL(12,2) NOT NULL,
    net_amount         DECIMAL(12,2) NOT NULL,
    FOREIGN KEY (date_key)           REFERENCES dim_date (date_key),
    FOREIGN KEY (customer_key)       REFERENCES dim_customer (customer_key),
    FOREIGN KEY (product_key)        REFERENCES dim_product (product_key),
    FOREIGN KEY (channel_key)        REFERENCES dim_sales_channel (channel_key),
    FOREIGN KEY (payment_method_key) REFERENCES dim_payment_method (payment_method_key),
    FOREIGN KEY (order_status_key)   REFERENCES dim_order_status (order_status_key),
    INDEX idx_order (order_id),
    INDEX idx_date (date_key),
    INDEX idx_customer (customer_key),
    INDEX idx_product (product_key)
);

-- 2. Load the tables with data 
INSERT INTO dim_category (category_name)
SELECT DISTINCT TRIM(product_category) FROM clean_retail;

INSERT INTO dim_sales_channel (channel_name)
SELECT DISTINCT TRIM(sales_channel) FROM clean_retail;

INSERT INTO dim_payment_method (payment_method)
SELECT DISTINCT TRIM(payment_method) FROM clean_retail;

INSERT INTO dim_order_status (order_status)
SELECT DISTINCT TRIM(order_status) FROM clean_retail;

INSERT INTO dim_product (product_id, product_name, category_key)
SELECT c.product_id, MAX(TRIM(c.product_name)), MAX(dc.category_key)
FROM clean_retail c
JOIN dim_category dc ON dc.category_name = TRIM(c.product_category)
GROUP BY c.product_id;

INSERT INTO dim_customer (customer_id, customer_name, customer_country, is_unknown)
SELECT customer_id, MAX(TRIM(customer_name)), MAX(TRIM(customer_country)), 0
FROM clean_retail
WHERE customer_id <> 'unknown'
GROUP BY customer_id;

INSERT INTO dim_customer (customer_id, customer_name, customer_country, is_unknown)
VALUES ('unknown', 'unknown', 'unknown', 1);

-- Populate the date table
SET SESSION cte_max_recursion_depth = 10000;

INSERT INTO dim_date (date_key, full_date, calendar_year, calendar_quarter,
                      month_num, month_name, day_of_month, day_name, is_weekend)
WITH RECURSIVE d AS (
    SELECT MIN(order_date) AS dt FROM clean_retail
    UNION ALL
    SELECT dt + INTERVAL 1 DAY FROM d
    WHERE dt < (SELECT MAX(order_date) FROM clean_retail)
)
SELECT DATE_FORMAT(dt, '%Y%m%d') + 0, dt, YEAR(dt), QUARTER(dt),
       MONTH(dt), MONTHNAME(dt), DAY(dt), DAYNAME(dt),
       IF(WEEKDAY(dt) >= 5, 1, 0)
FROM d;
-- fact population
INSERT INTO fact_sales (source_raw_id, order_id, date_key, customer_key, product_key,
                        channel_key, payment_method_key, order_status_key,
                        quantity, unit_price, discount,
                        gross_amount, discount_amount, net_amount)
SELECT c.raw_id, c.order_id,
       DATE_FORMAT(c.order_date, '%Y%m%d') + 0,
       cu.customer_key, p.product_key, ch.channel_key, pm.payment_method_key, os.order_status_key,
       c.quantity, c.unit_price, c.discount,
       ROUND(c.quantity * c.unit_price, 2),
       ROUND(c.quantity * c.unit_price * c.discount, 2),
       ROUND(c.quantity * c.unit_price * (1 - c.discount), 2)
FROM clean_retail c
JOIN dim_customer       cu ON cu.customer_id    = c.customer_id
JOIN dim_product        p  ON p.product_id      = c.product_id
JOIN dim_sales_channel  ch ON ch.channel_name   = TRIM(c.sales_channel)
JOIN dim_payment_method pm ON pm.payment_method = TRIM(c.payment_method)
JOIN dim_order_status   os ON os.order_status   = TRIM(c.order_status);


