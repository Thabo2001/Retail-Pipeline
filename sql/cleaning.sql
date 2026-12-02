USE retail;
-- COPY RAW TABLE TO CLEANING TABLE 
DROP TABLE IF EXISTS clean_retail;
CREATE TABLE clean_retail LIKE raw_retail;
INSERT INTO clean_retail
SELECT * FROM raw_retail;

-- FORMAT TABLE TO CORRECT DATA TYPES 
ALTER TABLE clean_retail
	MODIFY quantity int, 
	MODIFY unit_price DECIMAL(9,2),
    MODIFY discount DECIMAL(3,2);

-- DUPLICATES 
-- 1.1 CHECK FOR ROWS WITH EXACT DUPLICATES ON ALL COLUMNS excl RAW_ID which is a surrogate key that I created 
SELECT order_id, order_date, customer_id, customer_name, customer_country, product_id, product_name, product_category, quantity, 
unit_price, discount, payment_method, order_status, sales_channel, COUNT(*) AS copies
FROM clean_retail
GROUP BY order_id, order_date, customer_id, customer_name, customer_country, product_id, product_name, product_category, quantity, 
unit_price, discount, payment_method, order_status, sales_channel
HAVING COUNT(*)>1;

-- 1.1.1 MOVE EXACT DUPLICATES TO A NEW TABLE, THEN REMOVE THEM FROM THE CLEANING TABLE 
DROP TABLE IF EXISTS dupscopies;
CREATE TABLE dupscopies LIKE clean_retail;

-- 1.1.2 Copy every duplicate (row_num > 1) into it
INSERT INTO dupscopies
SELECT c.*
FROM clean_retail c
JOIN (
    SELECT raw_id, -- it is the distingushing field of "uniqueness"
           ROW_NUMBER() OVER (
               PARTITION BY order_id, order_date, customer_id, customer_name, customer_country,
                            product_id, product_name, product_category, quantity,
                            unit_price, discount, payment_method, order_status, sales_channel
               ORDER BY raw_id
           ) AS row_num
    FROM clean_retail
) numbered ON c.raw_id = numbered.raw_id
WHERE numbered.row_num > 1;

-- 1.1.3 Sanity check before deleting: how many rows were archived?
SELECT COUNT(*) AS archived_rows FROM dupscopies;  
-- it produces 100 copies 

-- 1.1.4 Delete those same rows from clean_retail
DELETE c
FROM clean_retail c
JOIN (
    SELECT raw_id,
           ROW_NUMBER() OVER (
               PARTITION BY order_id, order_date, customer_id, customer_name, customer_country,
                            product_id, product_name, product_category, quantity,
                            unit_price, discount, payment_method, order_status, sales_channel
               ORDER BY raw_id
           ) AS row_num
    FROM clean_retail
) numbered ON c.raw_id = numbered.raw_id
WHERE numbered.row_num > 1;

-- 1.1.5 Verify: this should return 0 rows
SELECT order_id, product_id, COUNT(*) AS cnt
FROM clean_retail
GROUP BY order_id, order_date, customer_id, customer_name, customer_country,
         product_id, product_name, product_category, quantity,
         unit_price, discount, payment_method, order_status, sales_channel
HAVING COUNT(*) > 1;

-- 2 MISSING CUSTOMER INFORMATION 
-- 2.1 Check for empty strings as blank cells were written as empty strings according to my own loading script
SELECT *
FROM clean_retail
WHERE customer_id      IS NULL OR TRIM(customer_id)      = ''
   OR customer_name    IS NULL OR TRIM(customer_name)    = ''
   OR customer_country IS NULL OR TRIM(customer_country) = '';
   
   
-- 2.2 Check if there are similar order_ids where the customer_name or customer_id value have values 
SELECT m.order_id,
       COUNT(*) AS rows_missing,
       MAX(o.customer_id)   AS id_elsewhere,
       MAX(o.customer_name) AS name_elsewhere
FROM clean_retail m
LEFT JOIN clean_retail o
       ON o.order_id = m.order_id
      AND o.customer_id IS NOT NULL AND TRIM(o.customer_id) <> ''
WHERE m.customer_id IS NULL OR TRIM(m.customer_id) = ''
GROUP BY m.order_id
ORDER BY id_elsewhere IS NULL, order_id ;

-- 2.3 No values to find customer_name, then now flag it then assign it to 'unknown'
-- 2.3.1. Add the flag column (0 = customer known, 1 = customer missing)
ALTER TABLE clean_retail
ADD COLUMN missing_customer_flag TINYINT NOT NULL DEFAULT 0;

-- 2.3.2. Flag the rows BEFORE overwriting anything
UPDATE clean_retail
SET missing_customer_flag = 1
WHERE customer_id   IS NULL OR TRIM(customer_id)   = ''
   OR customer_name IS NULL OR TRIM(customer_name) = '';

-- 2.3.3. Now fill the blanks
UPDATE clean_retail
SET customer_id = 'unknown'
WHERE customer_id IS NULL OR TRIM(customer_id) = '';

UPDATE clean_retail
SET customer_name = 'unknown'
WHERE customer_name IS NULL OR TRIM(customer_name) = '';

-- 3.3.4. Check if the flagging worked and that it makes sense 
SELECT missing_customer_flag, COUNT(*) AS row_count
FROM clean_retail
GROUP BY missing_customer_flag;

-- Runs well, missing customers are identified as 120

-- 4.1 INVALID QUANTITIES(Zero value/Negative value or Null Value)
SELECT *
FROM clean_retail
WHERE quantity<=0
OR quantity =''
ORDER BY quantity ASC;

-- 4.1.1 What order status are they? How do we handle such order statuses?

SELECT order_status,
       SUM(quantity < 0)  AS negative_qty,
       SUM(quantity = 0)  AS zero_qty,
       SUM(quantity IS NULL) AS null_qty,
       COUNT(*) AS total
FROM clean_retail
WHERE quantity IS NULL OR quantity <= 0
GROUP BY order_status;
      
-- Returned and Cancelled as negatives make sense, but returned and zero? 21 completed values with neg or zero don't make sense
-- 4.1.1.2 21 Completed order status with negative or zero value 
SELECT raw_id, order_id, product_id, quantity, unit_price, discount, order_date
FROM clean_retail
WHERE order_status = 'Completed' AND quantity <= 0
ORDER BY quantity, order_id;

-- 4.1.1.3 Check if these records have partnering order_id rows to show that a "sale" took place and it was returned 
SELECT s.raw_id, s.order_id, s.product_id, s.quantity AS suspect_qty,
       o.raw_id AS other_raw_id, o.quantity AS other_qty, o.order_status AS other_status
FROM clean_retail s
LEFT JOIN clean_retail o
       ON o.order_id = s.order_id
      AND o.product_id = s.product_id
      AND o.raw_id <> s.raw_id
WHERE s.order_status = 'Completed' AND s.quantity <= 0
ORDER BY s.order_id;
-- NO PARTNER VALUES 

-- 4.1.1.4 Add those completed negative or zero values into a table of it's kind then delete them from clean 
DROP TABLE IF EXISTS invalid_quantity;
CREATE TABLE invalid_quantity LIKE clean_retail;

INSERT INTO invalid_quantity
SELECT * FROM clean_retail
WHERE quantity IS NULL
   OR (quantity <= 0 AND order_status = 'Completed')
   OR (quantity = 0  AND order_status = 'Returned');

-- Delete from clean_retail 
DELETE FROM clean_retail
WHERE quantity IS NULL
   OR (quantity <= 0 AND order_status = 'Completed')
   OR (quantity = 0  AND order_status = 'Returned');
   
   
   
-- 4.2 NEGATIVE VALUES ON UNIT PRICE COLUMN, OR BLANKS 
SELECT * FROM clean_retail 
WHERE unit_price<=0
	OR unit_price = '';
    
-- 4.2.1 Check if each product_id has a value, then assign the default "price" attached with that id to the unit_price column 
ALTER TABLE clean_retail ADD COLUMN price_imputed TINYINT NOT NULL DEFAULT 0;

UPDATE clean_retail
SET price_imputed = 1
WHERE unit_price IS NULL OR unit_price <= 0;

UPDATE clean_retail c
JOIN (
    SELECT product_id, MAX(unit_price) AS unit_price
    FROM clean_retail
    WHERE unit_price IS NOT NULL AND unit_price > 0
    GROUP BY product_id
    HAVING COUNT(DISTINCT unit_price) = 1
) d ON c.product_id = d.product_id
SET c.unit_price = d.unit_price
WHERE c.price_imputed = 1;

-- 5. MISSING PRODUCT CATEGORIES, PRODUCT ID, PRODUCT NAME
-- 5.1 check if there is a formatting issue   
SELECT COUNT(DISTINCT product_name)                 AS raw_variants,
       COUNT(DISTINCT LOWER(TRIM(product_name)))    AS after_cleanup,
       COUNT(DISTINCT product_category)                 AS raw_variants1,
       COUNT(DISTINCT LOWER(TRIM(product_category)))    AS after_cleanup1
FROM clean_retail;
-- no formating issue 


-- 5.2 check for blanks in prod id, prod name and prod category
SELECT *
FROM clean_retail
WHERE product_id       IS NULL OR TRIM(product_id)       = ''
   OR product_name     IS NULL OR TRIM(product_name)     = ''
   OR product_category IS NULL OR TRIM(product_category) = '';
   
   
-- 5.2.1 Create a temporary table not CTE with link of product_id, product name and product category, and then join to reset them 
CREATE TEMPORARY TABLE product_lookup AS
SELECT product_id,
       MAX(TRIM(product_name))     AS product_name,
       MAX(TRIM(product_category)) AS product_category
FROM clean_retail
WHERE product_id IS NOT NULL AND TRIM(product_id) <> ''
  AND product_category IS NOT NULL AND TRIM(product_category) <> ''
GROUP BY product_id
HAVING COUNT(DISTINCT TRIM(product_category)) = 1;

SELECT * FROM product_lookup ORDER BY product_id;

UPDATE clean_retail c
JOIN product_lookup p ON c.product_id = p.product_id
SET c.product_category = p.product_category
WHERE c.product_category IS NULL OR TRIM(c.product_category) = '';

DROP TEMPORARY TABLE product_lookup;

-- CHECK IF CUSTOMER NAMES FOLLOW THE CUSTOMER_ID FORMAT CONSISTENTLY
-- assuming records follow the formula of Customer + 4 digits from the right 
-- 6.1 CHECK VALUES WHERE THE CUSTOMER NAME DOES NOT FOLLOW FORMULA 
SELECT customer_id, customer_name,
       CONCAT('Customer ', RIGHT(customer_id, 4)) AS expected_name
FROM clean_retail
WHERE customer_id <> 'unknown'
  AND NOT (BINARY customer_name <=> BINARY CONCAT('Customer ', RIGHT(customer_id, 4)));
  
-- 6.2 FORMAT CUSTOMER_NAME 
UPDATE clean_retail
SET customer_name = CONCAT('Customer ', RIGHT(customer_id, 4))
WHERE customer_id <> 'unknown'
  AND NOT (BINARY customer_name <=> BINARY CONCAT('Customer ', RIGHT(customer_id, 4)));

-- 7.1 CUSTOMER COUNTRIES 
SELECT customer_country, COUNT(*) AS n
FROM clean_retail
GROUP BY customer_country
ORDER BY n DESC;

-- Change 1 record of 'The Netherlands' to Netherlands 
UPDATE clean_retail
SET customer_country = 'Netherlands'
WHERE TRIM(customer_country) = 'The Netherlands';

-- Change UK to United Kingdom  
UPDATE clean_retail
SET customer_country = 'United Kingdom'
WHERE TRIM(customer_country) = 'UK';