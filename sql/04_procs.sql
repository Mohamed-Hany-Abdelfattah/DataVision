-- Stage 4: three procedures; two take one value, one takes a year and a month; each returns apps, funded, received and profit.

USE [DatavisionDB];
GO

-- 1) Summary for one state.
CREATE OR ALTER PROCEDURE dbo.sp_By_State
    @State VARCHAR(2)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        address_state                          AS State,
        COUNT(id)                              AS Total_Applications,
        SUM(loan_amount)                       AS Total_Funded,
        SUM(total_payment)                     AS Total_Received,
        SUM(total_payment) - SUM(loan_amount)  AS Profit
    FROM dbo.Loans
    WHERE address_state = @State
    GROUP BY address_state;
END;
GO

-- Run for California.
EXEC dbo.sp_By_State @State = 'CA';
GO

-- 2) Summary for one purpose (use the stored value, e.g. 'Debt Consolidation').
CREATE OR ALTER PROCEDURE dbo.sp_By_Purpose
    @Purpose VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        purpose                                AS Purpose,
        COUNT(id)                              AS Total_Applications,
        SUM(loan_amount)                       AS Total_Funded,
        SUM(total_payment)                     AS Total_Received,
        SUM(total_payment) - SUM(loan_amount)  AS Profit
    FROM dbo.Loans
    WHERE purpose = @Purpose
    GROUP BY purpose;
END;
GO

-- Run for Debt Consolidation.
EXEC dbo.sp_By_Purpose @Purpose = 'Debt Consolidation';
GO

-- 3) Summary for one month (SARGable date range so IX_Loans_issue_date is used).
CREATE OR ALTER PROCEDURE dbo.sp_By_Month
    @Year  INT,
    @Month INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Start DATE = DATEFROMPARTS(@Year, @Month, 1);
    DECLARE @End   DATE = DATEADD(MONTH, 1, @Start);

    SELECT
        @Year                                  AS Yr,
        @Month                                 AS Mn,
        COUNT(id)                              AS Total_Applications,
        SUM(loan_amount)                       AS Total_Funded,
        SUM(total_payment)                     AS Total_Received,
        SUM(total_payment) - SUM(loan_amount)  AS Profit
    FROM dbo.Loans
    WHERE issue_date >= @Start
      AND issue_date <  @End;
END;
GO

-- Run for December 2021.
EXEC dbo.sp_By_Month @Year = 2021, @Month = 12;
GO
