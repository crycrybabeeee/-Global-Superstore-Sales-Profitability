/* =====================================================================
   GLOBAL SUPERSTORE | RELATIONAL SQL ANALYSIS
   Database: global_superstore
   Transaction table: superstore_sales
   Dimension table: customers

   Source transaction CSV: Global_Superstore_Clean_UTF8.csv (27 columns)
   Customer dimension CSV: Customers_Dimension.csv (4,873 unique customers)
   Transaction volume: 51,290 lines, 2011-2014.

   IMPORTANT:
   - The superstore_sales column names and order below match the exact
     header/order in Global_Superstore_Clean_UTF8.csv. Columns that contain
     spaces or hyphens are quoted with backticks.
   - The customer CSV uses Customer_ID and Customer_Name.
   - Check the validation counts before importing. Do not import again into
     an already populated table, or the rows may be duplicated.
   ===================================================================== */

CREATE DATABASE IF NOT EXISTS global_superstore;
USE global_superstore;

/* ---------------------------------------------------------------------
   A. CREATE TRANSACTION-LINE TABLE
   Column order follows the CSV exactly so the Workbench Import Wizard
   can map source columns to table columns in order.
   --------------------------------------------------------------------- */
CREATE TABLE IF NOT EXISTS superstore_sales (
    Category VARCHAR(60),
    City VARCHAR(120),
    Country VARCHAR(120),
    `Customer ID` VARCHAR(30) NOT NULL,
    `Customer Name` VARCHAR(255),
    Discount DECIMAL(8,4),
    Market VARCHAR(40),
    Record_Count INT,
    `Order Date` DATE,
    `Order ID` VARCHAR(40),
    `Order Priority` VARCHAR(40),
    `Product ID` VARCHAR(40),
    `Product Name` VARCHAR(255),
    Profit DECIMAL(18,6),
    Quantity INT,
    Region VARCHAR(60),
    `Row ID` INT NOT NULL,
    Sales DECIMAL(18,6),
    Segment VARCHAR(60),
    `Ship Date` DATE,
    `Ship Mode` VARCHAR(60),
    `Shipping Cost` DECIMAL(18,6),
    State VARCHAR(120),
    `Sub-Category` VARCHAR(100),
    `Year` SMALLINT,
    Market2 VARCHAR(80),
    weeknum SMALLINT,
    PRIMARY KEY (`Row ID`),
    INDEX idx_sales_customer (`Customer ID`),
    INDEX idx_sales_order_date (`Order Date`),
    INDEX idx_sales_category (Category),
    INDEX idx_sales_market (Market)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

/* ---------------------------------------------------------------------
   B. CREATE CUSTOMER DIMENSION TABLE
   Its names/order match Customers_Dimension.csv.
   --------------------------------------------------------------------- */
CREATE TABLE IF NOT EXISTS customers (
    Customer_ID VARCHAR(30) NOT NULL,
    Customer_Name VARCHAR(255) NOT NULL,
    PRIMARY KEY (Customer_ID)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

/* ---------------------------------------------------------------------
   C. CSV IMPORT OPTIONS

   Preferred beginner workflow:
   MySQL Workbench > Schemas > global_superstore > Tables > right-click
   > Table Data Import Wizard. Import:
     Global_Superstore_Clean_UTF8.csv -> superstore_sales
     Customers_Dimension.csv          -> customers
   The superstore_sales table above is deliberately ordered to match the
   27 source CSV fields. The customer CSV has Customer_ID, Customer_Name.

   Optional SQL import templates (uncomment and replace file paths only
   if LOCAL INFILE is enabled on your MySQL installation):

   LOAD DATA LOCAL INFILE '/FULL/PATH/Global_Superstore_Clean_UTF8.csv'
   INTO TABLE superstore_sales
   CHARACTER SET utf8mb4
   FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
   LINES TERMINATED BY '\n'
   IGNORE 1 LINES
   (Category, City, Country, `Customer ID`, `Customer Name`, Discount,
    Market, Record_Count, `Order Date`, `Order ID`, `Order Priority`,
    `Product ID`, `Product Name`, Profit, Quantity, Region, `Row ID`,
    Sales, Segment, `Ship Date`, `Ship Mode`, `Shipping Cost`, State,
    `Sub-Category`, `Year`, Market2, weeknum);

   LOAD DATA LOCAL INFILE '/FULL/PATH/Customers_Dimension.csv'
   INTO TABLE customers
   CHARACTER SET utf8mb4
   FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
   LINES TERMINATED BY '\n'
   IGNORE 1 LINES
   (Customer_ID, Customer_Name);
   --------------------------------------------------------------------- */

/* Validate row counts after both CSV imports. Expected: 51,290 / 4,873. */
SELECT COUNT(*) AS sales_rows FROM superstore_sales;
SELECT COUNT(*) AS customer_rows FROM customers;

/* Add the foreign key only if it does not already exist. */
SET @fk_sql = IF(
    (SELECT COUNT(*)
       FROM information_schema.REFERENTIAL_CONSTRAINTS
      WHERE CONSTRAINT_SCHEMA = DATABASE()
        AND CONSTRAINT_NAME = 'fk_sales_customers') = 0,
    'ALTER TABLE superstore_sales ADD CONSTRAINT fk_sales_customers FOREIGN KEY (`Customer ID`) REFERENCES customers (Customer_ID)',
    'SELECT ''fk_sales_customers already exists'' AS relationship_status'
);
PREPARE fk_stmt FROM @fk_sql;
EXECUTE fk_stmt;
DEALLOCATE PREPARE fk_stmt;

/* ---------------------------------------------------------------------
   D. FIVE ANALYTICAL QUERIES
   Collectively demonstrate SELECT, WHERE, ORDER BY, COUNT, SUM, AVG,
   GROUP BY and HAVING.
   --------------------------------------------------------------------- */

/* Query 1: Category performance. */
SELECT
    Category,
    COUNT(*) AS transaction_lines,
    ROUND(SUM(Sales), 2) AS total_sales,
    ROUND(SUM(Profit), 2) AS total_profit,
    ROUND(AVG(Discount) * 100, 2) AS average_discount_pct,
    ROUND(SUM(Profit) / NULLIF(SUM(Sales), 0) * 100, 2) AS profit_margin_pct
FROM superstore_sales
GROUP BY Category
ORDER BY total_sales DESC;

/* Query 2: Sub-categories with a net loss. */
SELECT
    `Sub-Category`,
    COUNT(*) AS transaction_lines,
    ROUND(SUM(Sales), 2) AS total_sales,
    ROUND(SUM(Profit), 2) AS total_profit,
    ROUND(AVG(Discount) * 100, 2) AS average_discount_pct
FROM superstore_sales
GROUP BY `Sub-Category`
HAVING SUM(Profit) < 0
ORDER BY total_profit ASC;

/* Query 3: Regional performance within the dataset's 2011-2014 period.
   WHERE demonstrates date filtering. */
SELECT
    Region,
    COUNT(*) AS transaction_lines,
    ROUND(SUM(Sales), 2) AS total_sales,
    ROUND(SUM(Profit), 2) AS total_profit,
    ROUND(AVG(Profit), 2) AS average_profit_per_line
FROM superstore_sales
WHERE `Order Date` >= '2011-01-01'
  AND `Order Date` < '2015-01-01'
GROUP BY Region
ORDER BY total_profit DESC;

/* Query 4: Annual sales, profit and margin trend. */
SELECT
    `Year`,
    COUNT(*) AS transaction_lines,
    ROUND(SUM(Sales), 2) AS total_sales,
    ROUND(SUM(Profit), 2) AS total_profit,
    ROUND(SUM(Profit) / NULLIF(SUM(Sales), 0) * 100, 2) AS profit_margin_pct
FROM superstore_sales
GROUP BY `Year`
ORDER BY `Year` ASC;

/* Query 5: Market comparison; HAVING excludes groups below 100 lines. */
SELECT
    Market,
    COUNT(*) AS transaction_lines,
    ROUND(SUM(Sales), 2) AS total_sales,
    ROUND(SUM(Profit), 2) AS total_profit,
    ROUND(AVG(Discount) * 100, 2) AS average_discount_pct,
    ROUND(SUM(Profit) / NULLIF(SUM(Sales), 0) * 100, 2) AS profit_margin_pct
FROM superstore_sales
GROUP BY Market
HAVING COUNT(*) >= 100
ORDER BY total_sales DESC;

/* ---------------------------------------------------------------------
   E. TWO MULTI-TABLE JOIN QUERIES
   --------------------------------------------------------------------- */

/* JOIN 1: Top customer performance by orders, sales and profit. */
SELECT
    c.Customer_ID,
    c.Customer_Name,
    COUNT(DISTINCT s.`Order ID`) AS order_count,
    COUNT(*) AS transaction_lines,
    ROUND(SUM(s.Sales), 2) AS customer_sales,
    ROUND(SUM(s.Profit), 2) AS customer_profit
FROM customers AS c
INNER JOIN superstore_sales AS s
    ON c.Customer_ID = s.`Customer ID`
GROUP BY c.Customer_ID, c.Customer_Name
ORDER BY customer_sales DESC
LIMIT 20;

/* JOIN 2: Unique customers, orders and profitability by segment. */
SELECT
    s.Segment,
    COUNT(DISTINCT c.Customer_ID) AS unique_customers,
    COUNT(DISTINCT s.`Order ID`) AS unique_orders,
    COUNT(*) AS transaction_lines,
    ROUND(SUM(s.Sales), 2) AS segment_sales,
    ROUND(SUM(s.Profit), 2) AS segment_profit,
    ROUND(AVG(s.Profit), 2) AS average_profit_per_line
FROM superstore_sales AS s
INNER JOIN customers AS c
    ON s.`Customer ID` = c.Customer_ID
GROUP BY s.Segment
ORDER BY segment_sales DESC;

/* ---------------------------------------------------------------------
   F. VALIDATION CHECKS
   --------------------------------------------------------------------- */
SELECT
    COUNT(*) AS total_records,
    COUNT(DISTINCT `Row ID`) AS distinct_row_ids,
    COUNT(DISTINCT `Customer ID`) AS distinct_customers,
    SUM(`Customer ID` IS NULL) AS missing_customer_ids
FROM superstore_sales;

SELECT
    COUNT(*) AS customer_dimension_rows,
    COUNT(DISTINCT Customer_ID) AS distinct_customer_ids
FROM customers;
