-- ============================================================
--   Sales Data Cleaning  - SQL Server
-- ============================================================
-- STEP 1: Preview the Data Before Making Any Changes
-- ============================================================

SELECT TOP 10 * FROM Sales_Data;
SELECT COUNT(*) AS TotalRows FROM Sales_Data;

-- ============================================================
-- STEP 2: Create the Clean Target Table with Proper Data Types
-- ============================================================

CREATE TABLE Sales_Clean (
    InvoiceID              NVARCHAR(50),
    Branch                 NVARCHAR(5),
    City                   NVARCHAR(50),
    CustomerType           NVARCHAR(50),
    Gender                 NVARCHAR(20),
    ProductLine            NVARCHAR(100),
    UnitPrice              DECIMAL(10,2),
    Quantity               INT,
    Tax5                   DECIMAL(10,4),
    Total                  DECIMAL(10,4),
    SaleDate               DATE,
    SaleTime               TIME,
    Payment                NVARCHAR(50),
    COGS                   DECIMAL(10,2),
    GrossMarginPct         DECIMAL(10,9),
    GrossIncome            DECIMAL(10,4),
    Rating                 DECIMAL(3,1)
);
-- ============================================================
-- STEP 3: Handle 'Null' String Values (Not Real NULLs)
-- ============================================================

-- Preview the corrupt rows
SELECT * FROM Sales_Data
WHERE Unit_price IS NULL
   OR Unit_price < 0;

-- Count them
SELECT COUNT(*) AS NullCount
FROM Sales_Data
WHERE Unit_price IS NULL;

-- Delete them — these rows are fully corrupt and not recoverable
DELETE FROM Sales_Data
WHERE Unit_price IS NULL;


-- ============================================================
-- STEP 4: Remove Duplicate Rows
-- ============================================================

-- Check which Invoice IDs appear more than once
SELECT invoice_id, COUNT(*) AS cnt
FROM Sales_Data
GROUP BY Invoice_ID
HAVING COUNT(*) > 1
ORDER BY cnt DESC;

-- Keep only the first occurrence of each duplicate
WITH CTE_Duplicates AS (
    SELECT *,
           ROW_NUMBER() OVER (
               PARTITION BY Invoice_ID, Branch, Date, Unit_price, Quantity
               ORDER BY (SELECT NULL)
           ) AS RowNum
    FROM Sales_Data
)
DELETE FROM CTE_Duplicates WHERE RowNum > 1;

-- Confirm duplicates are gone
SELECT COUNT(*) AS RowsAfterDedup FROM Sales_Data



-- ============================================================
-- STEP 5: Handle Real NULL Values in Key Columns
-- ============================================================

-- Check how many NULLs exist per column
SELECT
    SUM(CASE WHEN Gender        IS NULL THEN 1 ELSE 0 END) AS NullGender,
    SUM(CASE WHEN Payment      IS NULL THEN 1 ELSE 0 END) AS NullPayment,
    SUM(CASE WHEN Customer_type IS NULL THEN 1 ELSE 0 END) AS NullCustomerType
FROM Sales_Data;

-- Delete those rows entirely (stricter approach)

DELETE FROM Sales_Data WHERE Gender IS NULL OR Payment IS NULL;

-- ============================================================
-- STEP 6: Fix Inconsistent Casing & Extra Spaces (Gender, City)
-- ============================================================

-- Inspect current distinct values
SELECT DISTINCT Gender FROM Sales_Data ORDER BY Gender;
SELECT DISTINCT City   FROM Sales_Data ORDER BY City;

-- Standardize Gender — trim spaces and normalize casing

UPDATE Sales_Data
SET Gender = CASE
    WHEN UPPER(LTRIM(RTRIM(Gender))) = 'MALE'   THEN 'Male'
    WHEN UPPER(LTRIM(RTRIM(Gender))) = 'FEMALE' THEN 'Female'
    ELSE Gender
END;

-- Standardize City — trim spaces and normalize casing
UPDATE Sales_Data
SET City = LTRIM(RTRIM(
    CASE
        WHEN UPPER(LTRIM(RTRIM(City))) = 'YANGON'    THEN 'Yangon'
        WHEN UPPER(LTRIM(RTRIM(City))) = 'MANDALAY'  THEN 'Mandalay'
        WHEN UPPER(LTRIM(RTRIM(City))) = 'NAYPYITAW' THEN 'Naypyitaw'
        ELSE City
    END
));

-- Verify the results
SELECT DISTINCT Gender FROM Sales_Data;
SELECT DISTINCT City   FROM Sales_Data;

-- ============================================================
-- STEP 7: Fix Typos in Product Line
-- ============================================================

-- See all current variations

SELECT DISTINCT Product_line, COUNT(*) AS cnt
FROM Sales_Data
GROUP BY Product_line
ORDER BY Product_line;

-- Map all typos and variations to the correct standard values

UPDATE Sales_Data
SET Product_line = CASE
    WHEN Product_line LIKE '%Health%'     THEN 'Health and beauty'
    WHEN Product_line LIKE '%Electronic%' THEN 'Electronic accessories'
    WHEN Product_line LIKE '%Home%'       THEN 'Home and lifestyle'
    WHEN Product_line LIKE '%Sport%'      THEN 'Sports and travel'
    WHEN Product_line LIKE '%Food%'       THEN 'Food and beverages'
    WHEN Product_line LIKE '%Fashion%'    THEN 'Fashion accessories'
    ELSE Product_line
END;

-- Confirm exactly 6 distinct values remain
SELECT DISTINCT Product_Line FROM Sales_Data;

-- ============================================================
-- STEP 8: Fix Invalid Invoice IDs (correct format: XXX-XX-XXXX)
-- ============================================================

-- Preview rows with wrong format

SELECT Invoice_ID
FROM Sales_Data
WHERE Invoice_ID NOT LIKE '[0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9][0-9][0-9]';

-- Count them

SELECT COUNT(*) AS WrongFormat
FROM Sales_Data
WHERE Invoice_ID NOT LIKE '[0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9][0-9][0-9]';

-- Delete rows with unrecoverable Invoice IDs
DELETE FROM Sales_Data
WHERE Invoice_ID NOT LIKE '[0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9][0-9][0-9]';


-- ============================================================
-- STEP 9: Normalize Mixed Date Formats to YYYY-MM-DD
-- ============================================================

-- Preview the different formats in the data

SELECT DISTINCT Date FROM Sales_Data ORDER BY date;

-- Check which rows fail a standard conversion

SELECT date,
       TRY_CONVERT(DATE, Date, 101) AS Converted_101,
       TRY_CONVERT(DATE, Date, 105) AS Converted_105,
       TRY_CONVERT(DATE, Date, 111) AS Converted_111
FROM Sales_Data
WHERE TRY_CONVERT(DATE, Date, 101) IS NULL;

-- Convert every known format to ISO date (YYYY-MM-DD)

UPDATE Sales_Data
SET Date =
    CONVERT(NVARCHAR(50),
        CASE
            -- MM/DD/YYYY
            WHEN Date LIKE '[0-9]%/[0-9]%/[0-9][0-9][0-9][0-9]'
                THEN TRY_CONVERT(DATE, Date, 101)

            -- DD-MM-YYYY
            WHEN Date LIKE '[0-9][0-9]-[0-9][0-9]-[0-9][0-9][0-9][0-9]'
                THEN TRY_CONVERT(DATE, Date, 105)

            -- YYYY/MM/DD
            WHEN Date LIKE '[0-9][0-9][0-9][0-9]/[0-9][0-9]/[0-9][0-9]'
                THEN TRY_CONVERT(DATE, Date, 111)

            -- MM-DD-YYYY
            WHEN Date LIKE '[0-9][0-9]-[0-9][0-9]-[0-9][0-9][0-9][0-9]'
                THEN TRY_CONVERT(DATE, Date, 110)

            ELSE TRY_CONVERT(DATE, Date)
        END,
    23);

-- Check for any dates that still could not be converted

SELECT * FROM Sales_Data WHERE TRY_CONVERT(DATE, Date) IS NULL;

-- ============================================================
-- STEP 10: Remove Out-of-Range Values
-- ============================================================

-- --- Rating (must be between 1 and 10) ---

SELECT * FROM Sales_Data
WHERE TRY_CAST(Rating AS DECIMAL(3,1)) < 1
   OR TRY_CAST(Rating AS DECIMAL(3,1)) > 10;

DELETE FROM Sales_Data
WHERE TRY_CAST(Rating AS DECIMAL(3,1)) < 1
   OR TRY_CAST(Rating AS DECIMAL(3,1)) > 10;

-- --- Unit Price (must be positive) ---

SELECT * FROM Sales_Data
WHERE TRY_CAST(Unit_price AS DECIMAL(10,2)) < 0;

-- Convert negative prices to positive using ABS()

UPDATE Sales_Data
SET Unit_price = CAST(ABS(TRY_CAST(Unit_price AS DECIMAL(10,2))) AS NVARCHAR(50))
WHERE TRY_CAST(Unit_price AS DECIMAL(10,2)) < 0;

-- --- Quantity (must be greater than zero) ---
DELETE FROM Sales_Data
WHERE TRY_CAST(Quantity AS INT) <= 0;


-- ============================================================
-- STEP 11: Fix Branch–City Mismatches
-- ============================================================

-- Check current Branch vs City combinations

SELECT Branch, City, COUNT(*) AS cnt
FROM Sales_Data
GROUP BY Branch, City
ORDER BY Branch, City;

-- Correct mapping: A = Yangon, B = Mandalay, C = Naypyitaw
-- Preview mismatches

SELECT * FROM Sales_Data
WHERE (Branch = 'A' AND City <> 'Yangon')
   OR (Branch = 'B' AND City <> 'Mandalay')
   OR (Branch = 'C' AND City <> 'Naypyitaw');

-- Fix mismatches — Branch is the trusted source of truth

UPDATE Sales_Data
SET City = CASE Branch
    WHEN 'A' THEN 'Yangon'
    WHEN 'B' THEN 'Mandalay'
    WHEN 'C' THEN 'Naypyitaw'
    ELSE City
END
WHERE (Branch = 'A' AND City <> 'Yangon')
   OR (Branch = 'B' AND City <> 'Mandalay')
   OR (Branch = 'C' AND City <> 'Naypyitaw');


-- ============================================================
-- STEP 12: Fix Calculation Errors (Business Logic)
-- Expected: Total = COGS + Tax5%
--           Tax5% = UnitPrice * Quantity * 0.05
-- ============================================================

-- Preview rows where Total does not match COGS + Tax
SELECT
    Invoice_ID,
    TRY_CAST(Unit_Price AS DECIMAL(10,2))  AS UnitPrice,
    TRY_CAST(Quantity  AS INT)             AS Quantity,
    TRY_CAST(Tax_5      AS DECIMAL(10,4))  AS Tax5_Current,
    TRY_CAST(Unit_price AS DECIMAL(10,2)) * TRY_CAST(Quantity AS INT) * 0.05
                                           AS Tax5_Expected,
    TRY_CAST(Total     AS DECIMAL(10,4))  AS Total_Current,
    TRY_CAST(COGS      AS DECIMAL(10,2)) + TRY_CAST(Tax_5 AS DECIMAL(10,4))
                                           AS Total_Expected
FROM Sales_Data
WHERE ABS(
    TRY_CAST(Total AS DECIMAL(10,4)) -
    (TRY_CAST(COGS AS DECIMAL(10,2)) + TRY_CAST(Tax_5 AS DECIMAL(10,4)))
) > 0.01;

-- Recalculate Total from COGS + Tax5

UPDATE Sales_Data
SET Total = CAST(
    ROUND(TRY_CAST(COGS AS DECIMAL(10,2)) + TRY_CAST(Tax_5 AS DECIMAL(10,4)), 4)
AS NVARCHAR(50))
WHERE ABS(
    TRY_CAST(Total AS DECIMAL(10,4)) -
    (TRY_CAST(COGS AS DECIMAL(10,2)) + TRY_CAST(Tax_5 AS DECIMAL(10,4)))
) > 0.01;


-- ============================================================
-- STEP 13: Load Clean Data into the Final Typed Table
-- ============================================================

INSERT INTO Sales_Clean
SELECT
    LTRIM(RTRIM(Invoice_ID)),
    LTRIM(RTRIM(Branch)),
    LTRIM(RTRIM(City)),
    LTRIM(RTRIM(Customer_type)),
    LTRIM(RTRIM(Gender)),
    LTRIM(RTRIM(Product_line)),
    TRY_CAST(Unit_price      AS DECIMAL(10,2)),
    TRY_CAST(Quantity       AS INT),
    TRY_CAST(Tax_5           AS DECIMAL(10,4)),
    TRY_CAST(Total          AS DECIMAL(10,4)),
    TRY_CONVERT(DATE, Date),
    TRY_CAST( Time       AS TIME),
    LTRIM(RTRIM(Payment)),
    TRY_CAST(COGS           AS DECIMAL(10,2)),
    TRY_CAST(gross_margin_percentage AS DECIMAL(10,9)),
    TRY_CAST(gross_income    AS DECIMAL(10,4)),
    TRY_CAST(Rating         AS DECIMAL(3,1))
FROM Sales_Data
WHERE TRY_CONVERT(DATE, Date) IS NOT NULL           -- Skip unconvertible dates
  AND TRY_CAST(Unit_price AS DECIMAL(10,2)) > 0          -- Skip invalid prices
  AND TRY_CAST(Rating AS DECIMAL(3,1)) BETWEEN 1 AND 10; -- Skip invalid ratings


-- ============================================================
-- STEP 14: Final Validation — Confirm Everything Is Clean
-- ============================================================

-- Total row count after cleaning

SELECT COUNT(*) AS FinalRowCount FROM Sales_Clean;

-- Check for NULLs in critical columns
SELECT
    SUM(CASE WHEN InvoiceID IS NULL THEN 1 ELSE 0 END) AS NullInvoiceID,
    SUM(CASE WHEN Gender    IS NULL THEN 1 ELSE 0 END) AS NullGender,
    SUM(CASE WHEN Payment   IS NULL THEN 1 ELSE 0 END) AS NullPayment,
    SUM(CASE WHEN UnitPrice IS NULL THEN 1 ELSE 0 END) AS NullUnitPrice,
    SUM(CASE WHEN SaleDate  IS NULL THEN 1 ELSE 0 END) AS NullDate
FROM Sales_Clean;

-- Confirm categorical columns have only valid values
SELECT DISTINCT Gender      FROM Sales_Clean;
SELECT DISTINCT City        FROM Sales_Clean;
SELECT DISTINCT ProductLine FROM Sales_Clean ORDER BY ProductLine;
SELECT DISTINCT Payment     FROM Sales_Clean;

-- Confirm Branch–City mapping is correct
SELECT Branch, City, COUNT(*) AS cnt
FROM Sales_Clean
GROUP BY Branch, City
ORDER BY Branch;

-- Confirm Rating is within range
SELECT MIN(Rating) AS MinRating, MAX(Rating) AS MaxRating FROM Sales_Clean;

-- Confirm all Unit Prices are positive
SELECT MIN(UnitPrice) AS MinPrice FROM Sales_Clean;

-- Confirm all Invoice IDs match the correct format
SELECT COUNT(*) AS WrongFormatCount
FROM Sales_Clean
WHERE InvoiceID NOT LIKE '[0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9][0-9][0-9]';

-- Confirm no calculation errors remain in Total
SELECT COUNT(*) AS CalcErrors
FROM Sales_Clean
WHERE ABS(Total - (COGS + Tax5)) > 0.01;

-- Before vs After summary
SELECT 'Before Cleaning' AS Stage, 1020 AS TotalRows
UNION ALL
SELECT 'After Cleaning',  COUNT(*) FROM Sales_Clean;

