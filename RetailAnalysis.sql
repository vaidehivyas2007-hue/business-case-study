-- =====================================================================
--  RetailAnalysis.sql      Exam: "Sales Uplift: Strategy Insights from Multi-Region Retail Data"
--  Database : MySQL 8.0        Table : RetailTransactions (120,000 rows, Jan-Dec 2024)
--  Amounts are in INR.  "Last quarter" = the quarter that contains MAX(Date) in the data (Q4 2024).
-- =====================================================================

-- ---------------------------------------------------------------------
-- PART 0 : SCHEMA + IMPORT
-- ---------------------------------------------------------------------
CREATE DATABASE IF NOT EXISTS retail_db;
USE retail_db;

DROP TABLE IF EXISTS RetailTransactions;
CREATE TABLE RetailTransactions (
    TransactionID  INT            NOT NULL,
    Date           DATE           NOT NULL,
    ProductName    VARCHAR(100)   NOT NULL,
    Category       VARCHAR(50)    NOT NULL,
    Region         VARCHAR(10)    NOT NULL,
    SalesChannel   VARCHAR(10)    NOT NULL,
    Quantity       INT            NOT NULL,
    UnitPrice      DECIMAL(10,2)  NOT NULL,
    TotalAmount    DECIMAL(12,2)  NOT NULL,
    PaymentMode    VARCHAR(20)    NOT NULL,
    CustomerID     VARCHAR(15)    NOT NULL,
    PRIMARY KEY (TransactionID),
    CONSTRAINT chk_region  CHECK (Region IN ('East','West','North','South')),
    CONSTRAINT chk_channel CHECK (SalesChannel IN ('Online','Offline')),
    CONSTRAINT chk_payment CHECK (PaymentMode IN ('Credit Card','Cash','UPI','Net Banking')),
    CONSTRAINT chk_qty     CHECK (Quantity > 0),
    CONSTRAINT chk_total   CHECK (TotalAmount = Quantity * UnitPrice)
);
CREATE INDEX idx_date     ON RetailTransactions (Date);
CREATE INDEX idx_region   ON RetailTransactions (Region);
CREATE INDEX idx_category ON RetailTransactions (Category);
CREATE INDEX idx_customer ON RetailTransactions (CustomerID);

-- IMPORT: first copy RetailTransactions.csv into this folder (MySQL only reads files from here):
--   C:\ProgramData\MySQL\MySQL Server 8.0\Uploads\      (ProgramData is a hidden folder: type it in the address bar)
-- Then just run the statement below, nothing to edit.
LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/RetailTransactions.csv'
INTO TABLE RetailTransactions
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

-- Sanity checks (expect 120000 rows, 2024-01-01 to 2024-12-31)
SELECT COUNT(*) AS total_rows, MIN(Date) AS first_date, MAX(Date) AS last_date FROM RetailTransactions;

-- ---------------------------------------------------------------------
-- Q1. Total sales amount per region for the LAST QUARTER
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS out_q1_region_sales_last_qtr;
CREATE TABLE out_q1_region_sales_last_qtr AS
WITH lastq AS (SELECT MAX(Date) AS max_d FROM RetailTransactions)
SELECT  t.Region,
        SUM(t.TotalAmount) AS TotalSales
FROM    RetailTransactions t
CROSS JOIN lastq l
WHERE   YEAR(t.Date)    = YEAR(l.max_d)
  AND   QUARTER(t.Date) = QUARTER(l.max_d)
GROUP BY t.Region
ORDER BY TotalSales DESC;
SELECT * FROM out_q1_region_sales_last_qtr;
-- OUTPUT:
--   | Region | TotalSales |
--   |--------|------------|
--   | North  | 182628450  |
--   | West   | 168569065  |
--   | South  | 146094125  |
--   | East   | 102639055  |

-- ---------------------------------------------------------------------
-- Q2. Top 5 best-selling products (by revenue)
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS out_q2_top5_products;
CREATE TABLE out_q2_top5_products AS
SELECT  ProductName, Category,
        SUM(Quantity)    AS UnitsSold,
        SUM(TotalAmount) AS Revenue
FROM    RetailTransactions
GROUP BY ProductName, Category
ORDER BY Revenue DESC
LIMIT 5;
SELECT * FROM out_q2_top5_products;
-- OUTPUT:
--   | ProductName   | Category       | UnitsSold | Revenue   |
--   |---------------|----------------|-----------|-----------|
--   | Laptop Pro 14 | Electronics    | 14215     | 838670785 |
--   | Smartphone X  | Electronics    | 20516     | 512879484 |
--   | Smart Watch   | Electronics    | 8695      | 69551305  |
--   | Air Fryer     | Home & Kitchen | 7867      | 55061133  |
--   | Mixer Grinder | Home & Kitchen | 11608     | 52224392  |

-- ---------------------------------------------------------------------
-- Q3. Monthly sales trend across all regions (with month-over-month %)
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS out_q3_monthly_sales;
CREATE TABLE out_q3_monthly_sales AS
SELECT  m.YearMonth, m.Region, m.TotalSales,
        ROUND(100 * (m.TotalSales - LAG(m.TotalSales) OVER (PARTITION BY m.Region ORDER BY m.YearMonth))
              / LAG(m.TotalSales) OVER (PARTITION BY m.Region ORDER BY m.YearMonth), 2) AS MoM_Pct
FROM (  SELECT DATE_FORMAT(Date,'%Y-%m') AS YearMonth, Region, SUM(TotalAmount) AS TotalSales
        FROM RetailTransactions
        GROUP BY DATE_FORMAT(Date,'%Y-%m'), Region ) m
ORDER BY m.YearMonth, m.Region;
SELECT * FROM out_q3_monthly_sales;
-- OUTPUT:
--   | YearMonth | Region | TotalSales | MoM_Pct |
--   |-----------|--------|------------|---------|
--   | 2024-01   | East   | 20271606   |         |
--   | 2024-01   | North  | 35779211   |         |
--   | 2024-01   | South  | 31334918   |         |
--   | 2024-01   | West   | 33880576   |         |
--   | 2024-02   | East   | 16926321   | -16.5   |
--   | 2024-02   | North  | 35040533   | -2.06   |
--   | 2024-02   | South  | 28051123   | -10.48  |
--   | 2024-02   | West   | 30528483   | -9.89   |
--   | 2024-03   | East   | 21284588   | 25.75   |
--   | 2024-03   | North  | 37623838   | 7.37    |
--   | 2024-03   | South  | 33575957   | 19.7    |
--   | 2024-03   | West   | 34987942   | 14.61   |
--   ... (48 rows in total, first 12 shown)

-- All-region monthly total (for the line chart)
DROP TABLE IF EXISTS out_q3_monthly_total;
CREATE TABLE out_q3_monthly_total AS
SELECT  DATE_FORMAT(Date,'%Y-%m') AS YearMonth,
        SUM(TotalAmount)          AS TotalSales,
        COUNT(*)                  AS Transactions
FROM    RetailTransactions
GROUP BY DATE_FORMAT(Date,'%Y-%m')
ORDER BY YearMonth;
SELECT * FROM out_q3_monthly_total;
-- OUTPUT:
--   | YearMonth | TotalSales | Transactions |
--   |-----------|------------|--------------|
--   | 2024-01   | 121266311  | 9262         |
--   | 2024-02   | 110546460  | 8228         |
--   | 2024-03   | 127472325  | 9383         |
--   | 2024-04   | 125300451  | 9223         |
--   | 2024-05   | 138172912  | 9725         |
--   | 2024-06   | 128935828  | 8996         |
--   | 2024-07   | 137952324  | 9174         |
--   | 2024-08   | 148597677  | 9672         |
--   | 2024-09   | 153972241  | 9860         |
--   | 2024-10   | 174279536  | 11201        |
--   | 2024-11   | 202408561  | 12147        |
--   | 2024-12   | 223242598  | 13129        |

-- ---------------------------------------------------------------------
-- Q4. Region-wise contribution to total sales (%)
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS out_q4_region_contribution;
CREATE TABLE out_q4_region_contribution AS
SELECT  Region,
        SUM(TotalAmount) AS TotalSales,
        ROUND(100 * SUM(TotalAmount) / SUM(SUM(TotalAmount)) OVER (), 2) AS ContributionPct
FROM    RetailTransactions
GROUP BY Region
ORDER BY TotalSales DESC;
SELECT * FROM out_q4_region_contribution;
-- OUTPUT:
--   | Region | TotalSales | ContributionPct |
--   |--------|------------|-----------------|
--   | North  | 542818603  | 30.29           |
--   | West   | 501159922  | 27.96           |
--   | South  | 446791778  | 24.93           |
--   | East   | 301376921  | 16.82           |

-- ---------------------------------------------------------------------
-- Q5. Online vs Offline sales across all months
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS out_q5_channel_monthly;
CREATE TABLE out_q5_channel_monthly AS
SELECT  DATE_FORMAT(Date,'%Y-%m') AS YearMonth,
        SUM(CASE WHEN SalesChannel='Online'  THEN TotalAmount ELSE 0 END) AS OnlineSales,
        SUM(CASE WHEN SalesChannel='Offline' THEN TotalAmount ELSE 0 END) AS OfflineSales,
        ROUND(100 * SUM(CASE WHEN SalesChannel='Online' THEN TotalAmount ELSE 0 END)
              / SUM(TotalAmount), 2) AS OnlineSharePct
FROM    RetailTransactions
GROUP BY DATE_FORMAT(Date,'%Y-%m')
ORDER BY YearMonth;
SELECT * FROM out_q5_channel_monthly;
-- OUTPUT:
--   | YearMonth | OnlineSales | OfflineSales | OnlineSharePct |
--   |-----------|-------------|--------------|----------------|
--   | 2024-01   | 44644702    | 76621609     | 36.82          |
--   | 2024-02   | 39426482    | 71119978     | 35.67          |
--   | 2024-03   | 49287063    | 78185262     | 38.66          |
--   | 2024-04   | 48314908    | 76985543     | 38.56          |
--   | 2024-05   | 57417079    | 80755833     | 41.55          |
--   | 2024-06   | 54645028    | 74290800     | 42.38          |
--   | 2024-07   | 60153386    | 77798938     | 43.6           |
--   | 2024-08   | 69511916    | 79085761     | 46.78          |
--   | 2024-09   | 75110111    | 78862130     | 48.78          |
--   | 2024-10   | 83375870    | 90903666     | 47.84          |
--   | 2024-11   | 100265143   | 102143418    | 49.54          |
--   | 2024-12   | 113999850   | 109242748    | 51.07          |

-- ---------------------------------------------------------------------
-- Q6. Sales trend by Category - which are rising / falling?
-- ---------------------------------------------------------------------
-- 6a. Monthly sales per category with month-over-month change
DROP TABLE IF EXISTS out_q6_category_monthly;
CREATE TABLE out_q6_category_monthly AS
SELECT  c.YearMonth, c.Category, c.TotalSales,
        ROUND(100 * (c.TotalSales - LAG(c.TotalSales) OVER (PARTITION BY c.Category ORDER BY c.YearMonth))
              / LAG(c.TotalSales) OVER (PARTITION BY c.Category ORDER BY c.YearMonth), 2) AS MoM_Pct
FROM (  SELECT DATE_FORMAT(Date,'%Y-%m') AS YearMonth, Category, SUM(TotalAmount) AS TotalSales
        FROM RetailTransactions
        GROUP BY DATE_FORMAT(Date,'%Y-%m'), Category ) c
ORDER BY c.Category, c.YearMonth;
SELECT * FROM out_q6_category_monthly;

-- 6b. Verdict: compare each category's share of sales, H1 vs H2.
--     (Share is used instead of raw sales, because festive months lift every category.)
DROP TABLE IF EXISTS out_q6_category_verdict;
CREATE TABLE out_q6_category_verdict AS
WITH h AS (
    SELECT Category,
           SUM(CASE WHEN MONTH(Date) <= 6 THEN TotalAmount ELSE 0 END) AS H1_Sales,
           SUM(CASE WHEN MONTH(Date) >  6 THEN TotalAmount ELSE 0 END) AS H2_Sales
    FROM RetailTransactions GROUP BY Category
), s AS (
    SELECT Category, H1_Sales, H2_Sales,
           100 * H1_Sales / SUM(H1_Sales) OVER () AS H1_Share,
           100 * H2_Sales / SUM(H2_Sales) OVER () AS H2_Share
    FROM h
)
SELECT Category, H1_Sales, H2_Sales,
       ROUND(H1_Share,2) AS H1_SharePct, ROUND(H2_Share,2) AS H2_SharePct,
       ROUND(H2_Share - H1_Share,2) AS ShareChange_pp,
       CASE WHEN H2_Share - H1_Share >  0.5 THEN 'Rising'
            WHEN H2_Share - H1_Share < -0.5 THEN 'Falling'
            ELSE 'Stable' END AS Trend
FROM s
ORDER BY ShareChange_pp DESC;
SELECT * FROM out_q6_category_verdict;
-- OUTPUT:
--   | Category       | H1        | H2        | H1_Pct | H2_Pct | Chg   | Trend   |
--   |----------------|-----------|-----------|--------|--------|-------|---------|
--   | Electronics    | 592434640 | 865955777 | 78.81  | 83.23  | 4.42  | Rising  |
--   | Beauty         | 18137783  | 23593404  | 2.41   | 2.27   | -0.15 | Stable  |
--   | Grocery        | 15030019  | 16896767  | 2      | 1.62   | -0.38 | Stable  |
--   | Home & Kitchen | 79924145  | 95698413  | 10.63  | 9.2    | -1.43 | Falling |
--   | Clothing       | 46167700  | 38308576  | 6.14   | 3.68   | -2.46 | Falling |

-- ---------------------------------------------------------------------
-- Q7. Customers who purchased more than 10 times
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS out_q7_loyal_customers;
CREATE TABLE out_q7_loyal_customers AS
SELECT  CustomerID,
        COUNT(*)                    AS Purchases,
        SUM(TotalAmount)            AS TotalSpent,
        ROUND(AVG(TotalAmount),2)   AS AvgOrderValue,
        MIN(Date) AS FirstPurchase, MAX(Date) AS LastPurchase
FROM    RetailTransactions
GROUP BY CustomerID
HAVING  COUNT(*) > 10
ORDER BY Purchases DESC, TotalSpent DESC;
SELECT * FROM out_q7_loyal_customers;
-- OUTPUT: 2856 customers purchased more than 10 times (total spent 679,803,798; max purchases by one customer = 61).
-- Top rows: C02171 (61 purchases), C27335 (55 purchases) ... full list is in Dashboard.xlsx, sheet Q7_LoyalCustomers.

-- ---------------------------------------------------------------------
-- EXTRA (for dashboard KPI cards and category/region insights)
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS out_kpi_summary;
CREATE TABLE out_kpi_summary AS
SELECT  SUM(TotalAmount)            AS TotalSales,
        COUNT(*)                    AS TotalTransactions,
        COUNT(DISTINCT CustomerID)  AS UniqueCustomers,
        ROUND(SUM(TotalAmount)/COUNT(*),2) AS AvgOrderValue
FROM    RetailTransactions;
SELECT * FROM out_kpi_summary;
-- OUTPUT:
--   | TotalSales | Tx     | Cust  | AOV      |
--   |------------|--------|-------|----------|
--   | 1792147224 | 120000 | 23272 | 14934.56 |

-- Region x Channel growth: Q4 vs Q1 (which region needs marketing support?)
DROP TABLE IF EXISTS out_region_growth;
CREATE TABLE out_region_growth AS
SELECT  Region,
        SUM(CASE WHEN QUARTER(Date)=1 THEN TotalAmount END) AS Q1_Sales,
        SUM(CASE WHEN QUARTER(Date)=4 THEN TotalAmount END) AS Q4_Sales,
        ROUND(100*(SUM(CASE WHEN QUARTER(Date)=4 THEN TotalAmount END)
                 / SUM(CASE WHEN QUARTER(Date)=1 THEN TotalAmount END) - 1),2) AS Q4_vs_Q1_Pct
FROM    RetailTransactions
GROUP BY Region
ORDER BY Q4_vs_Q1_Pct;
SELECT * FROM out_region_growth;
-- OUTPUT:
--   | Region | Q1        | Q4        | pct   |
--   |--------|-----------|-----------|-------|
--   | South  | 92961998  | 146094125 | 57.15 |
--   | North  | 108443582 | 182628450 | 68.41 |
--   | West   | 99397001  | 168569065 | 69.59 |
--   | East   | 58482515  | 102639055 | 75.5  |

-- Export tip: right-click any result grid > Export recordset to external file (CSV)
-- to feed Excel / Power BI.
