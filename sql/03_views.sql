-- Stage 3: five views; each returns applications, funded, received and bad-loan %.

USE [DatavisionDB];
GO

-- vw_Daily: one row per issue date.
CREATE OR ALTER VIEW dbo.vw_Daily
AS
SELECT
    issue_date                                                       AS [Date],
    COUNT(id)                                                        AS Applications,
    SUM(loan_amount)                                                 AS TotalFunded,
    SUM(total_payment)                                               AS TotalReceived,
    CAST(SUM(CASE WHEN loan_status = 'Charged Off' THEN 1 ELSE 0 END) * 100.0
        / NULLIF(COUNT(id), 0) AS DECIMAL(10,4))                     AS BadLoanPct
FROM dbo.Loans
GROUP BY issue_date;
GO

-- vw_Weekly: one row per week, Monday start.
CREATE OR ALTER VIEW dbo.vw_Weekly
AS
SELECT
    DATEADD(DAY, -(DATEDIFF(DAY, CONVERT(DATE, '19000101', 112), issue_date) % 7), issue_date) AS WeekStart,
    COUNT(id)                                                        AS Applications,
    SUM(loan_amount)                                                 AS TotalFunded,
    SUM(total_payment)                                               AS TotalReceived,
    CAST(SUM(CASE WHEN loan_status = 'Charged Off' THEN 1 ELSE 0 END) * 100.0
        / NULLIF(COUNT(id), 0) AS DECIMAL(10,4))                     AS BadLoanPct
FROM dbo.Loans
GROUP BY DATEADD(DAY, -(DATEDIFF(DAY, CONVERT(DATE, '19000101', 112), issue_date) % 7), issue_date);
GO

-- vw_Monthly: one row per issue month.
CREATE OR ALTER VIEW dbo.vw_Monthly
AS
SELECT
    DATEFROMPARTS(YEAR(issue_date), MONTH(issue_date), 1)            AS MonthStart,
    COUNT(id)                                                        AS Applications,
    SUM(loan_amount)                                                 AS TotalFunded,
    SUM(total_payment)                                               AS TotalReceived,
    CAST(SUM(CASE WHEN loan_status = 'Charged Off' THEN 1 ELSE 0 END) * 100.0
        / NULLIF(COUNT(id), 0) AS DECIMAL(10,4))                     AS BadLoanPct
FROM dbo.Loans
GROUP BY DATEFROMPARTS(YEAR(issue_date), MONTH(issue_date), 1);
GO

-- vw_By_State: one row per borrower state.
CREATE OR ALTER VIEW dbo.vw_By_State
AS
SELECT
    address_state                                                    AS State,
    COUNT(id)                                                        AS Applications,
    SUM(loan_amount)                                                 AS TotalFunded,
    SUM(total_payment)                                               AS TotalReceived,
    CAST(SUM(CASE WHEN loan_status = 'Charged Off' THEN 1 ELSE 0 END) * 100.0
        / NULLIF(COUNT(id), 0) AS DECIMAL(10,4))                     AS BadLoanPct
FROM dbo.Loans
GROUP BY address_state;
GO

-- vw_By_Purpose: one row per loan purpose.
CREATE OR ALTER VIEW dbo.vw_By_Purpose
AS
SELECT
    purpose                                                          AS Purpose,
    COUNT(id)                                                        AS Applications,
    SUM(loan_amount)                                                 AS TotalFunded,
    SUM(total_payment)                                               AS TotalReceived,
    CAST(SUM(CASE WHEN loan_status = 'Charged Off' THEN 1 ELSE 0 END) * 100.0
        / NULLIF(COUNT(id), 0) AS DECIMAL(10,4))                     AS BadLoanPct
FROM dbo.Loans
GROUP BY purpose;
GO
