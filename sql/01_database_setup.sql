-- MySQL 8. Existing objects and data are preserved.
CREATE DATABASE IF NOT EXISTS retail_customer_intelligence CHARACTER SET utf8mb4;
USE retail_customer_intelligence;

-- Source: cleaned_retail_data.csv
CREATE TABLE IF NOT EXISTS retail_transactions (
    transaction_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    invoice_no VARCHAR(32) NOT NULL,
    stock_code VARCHAR(32),
    description VARCHAR(255),
    quantity INT,
    invoice_date DATETIME,
    price DECIMAL(16,4),
    customer_id INT NOT NULL,
    country VARCHAR(100),
    PRIMARY KEY (transaction_id),
    INDEX idx_transactions_customer (customer_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Retail Customer Intelligence CSV import v1';

-- Source: rfm_customer_segments.csv
CREATE TABLE IF NOT EXISTS rfm_customer_segments (
    customer_id INT NOT NULL,
    recency INT,
    frequency INT,
    monetary DECIMAL(18,4),
    r_rank INT,
    f_rank INT,
    m_rank INT,
    r_score TINYINT,
    f_score TINYINT,
    m_score TINYINT,
    rfm_score CHAR(3),
    rfm_total TINYINT,
    customer_segment VARCHAR(64),
    PRIMARY KEY (customer_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Retail Customer Intelligence CSV import v1';

-- Source: customer_churn_data.csv
CREATE TABLE IF NOT EXISTS customer_churn (
    customer_id INT NOT NULL,
    last_purchase DATETIME,
    total_orders INT,
    total_revenue DECIMAL(18,4),
    days_inactive INT,
    churn_status VARCHAR(32),
    PRIMARY KEY (customer_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Retail Customer Intelligence CSV import v1';

-- Source: customer_churn_predictions.csv
CREATE TABLE IF NOT EXISTS customer_churn_predictions (
    customer_id INT NOT NULL,
    recency INT,
    frequency INT,
    monetary DECIMAL(18,4),
    actual_churn TINYINT,
    predicted_churn TINYINT,
    churn_probability DOUBLE,
    risk_level VARCHAR(32),
    PRIMARY KEY (customer_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Retail Customer Intelligence CSV import v1';

-- Source: kmeans_customer_segments.csv
CREATE TABLE IF NOT EXISTS kmeans_customer_segments (
    customer_id INT NOT NULL,
    recency INT,
    frequency INT,
    monetary DECIMAL(18,4),
    cluster_id INT,
    segment VARCHAR(64),
    PRIMARY KEY (customer_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Retail Customer Intelligence CSV import v1';

-- Source: customer_clv_aov.csv
CREATE TABLE IF NOT EXISTS customer_clv_aov (
    customer_id INT NOT NULL,
    total_revenue_gbp DECIMAL(18,4),
    total_orders INT,
    total_quantity INT,
    first_purchase_date DATE,
    last_purchase_date DATE,
    customer_tenure_days INT,
    average_order_value_gbp DOUBLE,
    historical_customer_value_gbp DECIMAL(18,4),
    customer_value_segment VARCHAR(32),
    customer_type VARCHAR(32),
    PRIMARY KEY (customer_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='Retail Customer Intelligence CSV import v1';
