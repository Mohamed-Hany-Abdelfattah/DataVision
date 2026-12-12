-- Stage 1: create the database and table, load the CSV, then validate the load.

-- Create the database only if it does not exist.
IF DB_ID(N'DatavisionDB') IS NULL
    EXEC (N'CREATE DATABASE [DatavisionDB];');
GO

USE [DatavisionDB];
GO

-- Drop the table so the script can be re-run from scratch.
DROP TABLE IF EXISTS dbo.Loans;
GO

-- Create the loans table with the 16 required columns.
CREATE TABLE dbo.Loans
(
    id                  INT           NOT NULL CONSTRAINT PK_Loans PRIMARY KEY,
    address_state       CHAR(2)       NOT NULL,
    grade               CHAR(1)       NOT NULL,
    sub_grade           CHAR(2)       NOT NULL,
    home_ownership      VARCHAR(10)   NOT NULL,
    issue_date          DATE          NOT NULL,
    loan_status         VARCHAR(12)   NOT NULL,
    purpose             VARCHAR(20)   NOT NULL,
    term                VARCHAR(10)   NOT NULL,
    verification_status VARCHAR(20)   NOT NULL,
    emp_length          VARCHAR(12)   NOT NULL,
    int_rate            DECIMAL(9,6)  NOT NULL,
    dti                 DECIMAL(9,6)  NOT NULL,
    annual_income       DECIMAL(18,2) NOT NULL,
    loan_amount         INT           NOT NULL,
    total_payment       INT           NOT NULL
);
GO

-- Load the cleaned CSV: skip the header, comma-separated, UTF-8, LF line endings.
BULK INSERT dbo.Loans
FROM 'C:\ProgramData\Datavision\financial_cleaned_16.csv'
WITH
(
    FIRSTROW        = 2,
    FIELDTERMINATOR = ',',
    ROWTERMINATOR   = '0x0a',
    CODEPAGE        = '65001',
    TABLOCK
);
GO

-- Indexes for the columns used by the views and procedures.
CREATE INDEX IX_Loans_issue_date    ON dbo.Loans (issue_date)    INCLUDE (loan_amount, total_payment, loan_status);
CREATE INDEX IX_Loans_loan_status   ON dbo.Loans (loan_status)   INCLUDE (loan_amount, total_payment);
CREATE INDEX IX_Loans_address_state ON dbo.Loans (address_state) INCLUDE (loan_amount, total_payment, loan_status);
CREATE INDEX IX_Loans_purpose       ON dbo.Loans (purpose)       INCLUDE (loan_amount, total_payment, loan_status);
GO

-- V1: total rows, expected 38,576.
SELECT COUNT(*) AS [RowCount]
FROM dbo.Loans;

-- V2: NULL scan of every column, expected 0.
SELECT
    SUM(CASE WHEN id                  IS NULL THEN 1 ELSE 0 END) AS Null_id,
    SUM(CASE WHEN address_state       IS NULL THEN 1 ELSE 0 END) AS Null_address_state,
    SUM(CASE WHEN grade               IS NULL THEN 1 ELSE 0 END) AS Null_grade,
    SUM(CASE WHEN sub_grade           IS NULL THEN 1 ELSE 0 END) AS Null_sub_grade,
    SUM(CASE WHEN home_ownership      IS NULL THEN 1 ELSE 0 END) AS Null_home_ownership,
    SUM(CASE WHEN issue_date          IS NULL THEN 1 ELSE 0 END) AS Null_issue_date,
    SUM(CASE WHEN loan_status         IS NULL THEN 1 ELSE 0 END) AS Null_loan_status,
    SUM(CASE WHEN purpose             IS NULL THEN 1 ELSE 0 END) AS Null_purpose,
    SUM(CASE WHEN term                IS NULL THEN 1 ELSE 0 END) AS Null_term,
    SUM(CASE WHEN verification_status IS NULL THEN 1 ELSE 0 END) AS Null_verification_status,
    SUM(CASE WHEN emp_length          IS NULL THEN 1 ELSE 0 END) AS Null_emp_length,
    SUM(CASE WHEN int_rate            IS NULL THEN 1 ELSE 0 END) AS Null_int_rate,
    SUM(CASE WHEN dti                 IS NULL THEN 1 ELSE 0 END) AS Null_dti,
    SUM(CASE WHEN annual_income       IS NULL THEN 1 ELSE 0 END) AS Null_annual_income,
    SUM(CASE WHEN loan_amount         IS NULL THEN 1 ELSE 0 END) AS Null_loan_amount,
    SUM(CASE WHEN total_payment       IS NULL THEN 1 ELSE 0 END) AS Null_total_payment
FROM dbo.Loans;

-- V3: duplicate ids, expected 0 rows.
SELECT id, COUNT(*) AS DuplicateCount
FROM dbo.Loans
GROUP BY id
HAVING COUNT(*) > 1;

-- V4: issue-date range, expected 2021-01-01 to 2021-12-12.
SELECT MIN(issue_date) AS MinDate, MAX(issue_date) AS MaxDate
FROM dbo.Loans;

-- V5: control totals, expected 435,757,075 funded and 473,070,933 received.
SELECT SUM(loan_amount) AS TotalFunded, SUM(total_payment) AS TotalReceived
FROM dbo.Loans;

-- V6: status distribution, expected 32,145 / 1,098 / 5,333.
SELECT loan_status, COUNT(*) AS Applications
FROM dbo.Loans
GROUP BY loan_status
ORDER BY Applications DESC;

-- V7: rate ranges, expected int_rate 0.054200-0.245900 and dti 0.000000-0.299900.
SELECT
    MIN(int_rate) AS MinRate,
    MAX(int_rate) AS MaxRate,
    MIN(dti)      AS MinDTI,
    MAX(dti)      AS MaxDTI
FROM dbo.Loans;
