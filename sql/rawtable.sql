
USE  retail;

CREATE TABLE IF NOT EXISTS raw_retail (
    raw_id            INT NOT NULL AUTO_INCREMENT,  
    order_id          VARCHAR(100),
    order_date        VARCHAR(100),
    customer_id       VARCHAR(100),
    customer_name     VARCHAR(255),
    customer_country  VARCHAR(100),
    product_id        VARCHAR(100),
    product_name      VARCHAR(255),
    product_category  VARCHAR(100),
    quantity          VARCHAR(50),
    unit_price        VARCHAR(50),
    discount          VARCHAR(50),
    payment_method    VARCHAR(100),
    order_status      VARCHAR(100),
    sales_channel     VARCHAR(100),
    PRIMARY KEY (raw_id)
) ENGINE = InnoDB
  DEFAULT CHARSET = utf8mb4;