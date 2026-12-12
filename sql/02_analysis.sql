-- Stage 2: dashboard queries. Rate/DTI are loan-amount weighted, every percentage is x100 and guarded by NULLIF.

USE [DatavisionDB];
GO

-- 2.1 Core KPIs: applications, funded, received, weighted rate/DTI (simple AVG for reference).
SELECT
    COUNT(id)                                                        AS TotalApplications,
    SUM(loan_amount)                                                 AS TotalFunded,
    SUM(total_payment)                                               AS TotalReceived,
    CAST(SUM(CAST(int_rate AS FLOAT) * loan_amount)
         / NULLIF(SUM(loan_amount), 0) * 100 AS DECIMAL(10,4))       AS AvgInterestRate,
    CAST(SUM(CAST(dti AS FLOAT) * loan_amount)
         / NULLIF(SUM(loan_amount), 0) * 100 AS DECIMAL(10,4))       AS AvgDTI,
    CAST(AVG(CAST(int_rate AS FLOAT)) * 100 AS DECIMAL(10,4))        AS AvgInterestRate_Simple,
    CAST(AVG(CAST(dti AS FLOAT)) * 100 AS DECIMAL(10,4))             AS AvgDTI_Simple
FROM dbo.Loans;
GO

-- 2.2 Loan categories: Good = Fully Paid, Current = Current, Bad = Charged Off (see 2.6 for both good-rate definitions).
WITH CategoryData AS
(
    SELECT
        CASE WHEN loan_status = 'Charged Off'  THEN 'Bad Loan'
             WHEN loan_status = 'Current'      THEN 'Current Loan'
             WHEN loan_status = 'Fully Paid'   THEN 'Good Loan'
             ELSE 'Other' END                                        AS LoanCategory,
        id, loan_amount, total_payment
    FROM dbo.Loans
)
SELECT
    LoanCategory,
    COUNT(id)                                                        AS Applications,
    SUM(loan_amount)                                                 AS TotalFunded,
    SUM(total_payment)                                               AS TotalReceived,
    CAST(COUNT(id) * 100.0
         / NULLIF(SUM(COUNT(id)) OVER (), 0) AS DECIMAL(10,4))       AS PctOfTotalApplications
FROM CategoryData
GROUP BY LoanCategory
ORDER BY CASE LoanCategory WHEN 'Good Loan'    THEN 1
                           WHEN 'Current Loan' THEN 2
                           WHEN 'Bad Loan'     THEN 3
                           ELSE 4 END;
GO

-- 2.2b Status detail: the pivot with weighted rate/DTI and latest-month funded/received.
WITH MaxMonth AS
(
    SELECT DATEFROMPARTS(YEAR(MAX(issue_date)), MONTH(MAX(issue_date)), 1) AS MonthStart
    FROM dbo.Loans
)
SELECT
    l.loan_status                                                    AS LoanStatus,
    COUNT(l.id)                                                      AS Applications,
    SUM(l.loan_amount)                                               AS TotalFunded,
    SUM(l.total_payment)                                             AS TotalReceived,
    CAST(SUM(CAST(l.int_rate AS FLOAT) * l.loan_amount)
         / NULLIF(SUM(l.loan_amount), 0) * 100 AS DECIMAL(10,4))     AS AvgInterestRate,
    CAST(SUM(CAST(l.dti AS FLOAT) * l.loan_amount)
         / NULLIF(SUM(l.loan_amount), 0) * 100 AS DECIMAL(10,4))     AS AvgDTI,
    SUM(CASE WHEN l.issue_date >= m.MonthStart THEN l.loan_amount   ELSE 0 END) AS MTD_Funded,
    SUM(CASE WHEN l.issue_date >= m.MonthStart THEN l.total_payment ELSE 0 END) AS MTD_Received
FROM dbo.Loans l
CROSS JOIN MaxMonth m
GROUP BY l.loan_status
ORDER BY Applications DESC;
GO

-- 2.3a Breakdown by loan purpose.
SELECT
    purpose                                                          AS Purpose,
    COUNT(id)                                                        AS Applications,
    SUM(loan_amount)                                                 AS TotalFunded,
    SUM(total_payment)                                               AS TotalReceived,
    CAST(SUM(CASE WHEN loan_status = 'Charged Off' THEN 1 ELSE 0 END) * 100.0
        / NULLIF(COUNT(id), 0) AS DECIMAL(10,4))                     AS BadLoanPct
FROM dbo.Loans
GROUP BY purpose
ORDER BY Applications DESC;
GO

-- 2.3b Breakdown by borrower state.
SELECT
    address_state                                                    AS State,
    COUNT(id)                                                        AS Applications,
    SUM(loan_amount)                                                 AS TotalFunded,
    SUM(total_payment)                                               AS TotalReceived,
    CAST(SUM(CASE WHEN loan_status = 'Charged Off' THEN 1 ELSE 0 END) * 100.0
        / NULLIF(COUNT(id), 0) AS DECIMAL(10,4))                     AS BadLoanPct
FROM dbo.Loans
GROUP BY address_state
ORDER BY Applications DESC;
GO

-- 2.3c Breakdown by loan term.
SELECT
    term                                                             AS Term,
    COUNT(id)                                                        AS Applications,
    SUM(loan_amount)                                                 AS TotalFunded,
    SUM(total_payment)                                               AS TotalReceived,
    CAST(SUM(CASE WHEN loan_status = 'Charged Off' THEN 1 ELSE 0 END) * 100.0
        / NULLIF(COUNT(id), 0) AS DECIMAL(10,4))                     AS BadLoanPct
FROM dbo.Loans
GROUP BY term
ORDER BY Term;
GO

-- 2.3d Breakdown by loan grade.
SELECT
    grade                                                            AS Grade,
    COUNT(id)                                                        AS Applications,
    SUM(loan_amount)                                                 AS TotalFunded,
    SUM(total_payment)                                               AS TotalReceived,
    CAST(SUM(CASE WHEN loan_status = 'Charged Off' THEN 1 ELSE 0 END) * 100.0
        / NULLIF(COUNT(id), 0) AS DECIMAL(10,4))                     AS BadLoanPct
FROM dbo.Loans
GROUP BY grade
ORDER BY Grade;
GO

-- 2.3e Breakdown by home ownership.
SELECT
    home_ownership                                                   AS HomeOwnership,
    COUNT(id)                                                        AS Applications,
    SUM(loan_amount)                                                 AS TotalFunded,
    SUM(total_payment)                                               AS TotalReceived,
    CAST(SUM(CASE WHEN loan_status = 'Charged Off' THEN 1 ELSE 0 END) * 100.0
        / NULLIF(COUNT(id), 0) AS DECIMAL(10,4))                     AS BadLoanPct
FROM dbo.Loans
GROUP BY home_ownership
ORDER BY Applications DESC;
GO

-- 2.4 Monthly series with bad-loan % and month-over-month %.
WITH MonthlyData AS
(
    SELECT
        DATEFROMPARTS(YEAR(issue_date), MONTH(issue_date), 1)        AS MonthStart,
        COUNT(id)                                                    AS Applications,
        SUM(loan_amount)                                             AS TotalFunded,
        SUM(total_payment)                                           AS TotalReceived,
        SUM(CASE WHEN loan_status = 'Charged Off' THEN 1 ELSE 0 END) AS BadApplications
    FROM dbo.Loans
    GROUP BY DATEFROMPARTS(YEAR(issue_date), MONTH(issue_date), 1)
)
SELECT
    MonthStart,
    Applications,
    TotalFunded,
    TotalReceived,
    CAST(BadApplications * 100.0
         / NULLIF(Applications, 0) AS DECIMAL(10,4))                 AS BadLoanPct,
    CAST((Applications  - LAG(Applications)  OVER (ORDER BY MonthStart)) * 100.0
         / NULLIF(LAG(Applications)  OVER (ORDER BY MonthStart), 0) AS DECIMAL(10,4)) AS ApplicationsMoM_Pct,
    CAST((TotalFunded   - LAG(TotalFunded)   OVER (ORDER BY MonthStart)) * 100.0
         / NULLIF(LAG(TotalFunded)   OVER (ORDER BY MonthStart), 0) AS DECIMAL(10,4)) AS FundedMoM_Pct,
    CAST((TotalReceived - LAG(TotalReceived) OVER (ORDER BY MonthStart)) * 100.0
         / NULLIF(LAG(TotalReceived) OVER (ORDER BY MonthStart), 0) AS DECIMAL(10,4)) AS ReceivedMoM_Pct
FROM MonthlyData
ORDER BY MonthStart;
GO

-- 2.5 Latest month (MTD) versus the previous month (PMTD) with MoM %.
WITH MonthlyData AS
(
    SELECT
        DATEFROMPARTS(YEAR(issue_date), MONTH(issue_date), 1)        AS MonthStart,
        COUNT(id)                                                    AS Applications,
        SUM(loan_amount)                                             AS TotalFunded,
        SUM(total_payment)                                           AS TotalReceived,
        SUM(CAST(int_rate AS FLOAT) * loan_amount)                   AS WeightedRateSum,
        SUM(CAST(dti AS FLOAT) * loan_amount)                        AS WeightedDtiSum
    FROM dbo.Loans
    GROUP BY DATEFROMPARTS(YEAR(issue_date), MONTH(issue_date), 1)
),
Metrics AS
(
    SELECT
        MonthStart,
        Applications,
        TotalFunded,
        TotalReceived,
        WeightedRateSum / NULLIF(TotalFunded, 0) * 100               AS AvgInterestRate,
        WeightedDtiSum  / NULLIF(TotalFunded, 0) * 100               AS AvgDTI
    FROM MonthlyData
),
LagData AS
(
    SELECT
        MonthStart,
        Applications,
        TotalFunded,
        TotalReceived,
        AvgInterestRate,
        AvgDTI,
        LAG(Applications)    OVER (ORDER BY MonthStart)              AS PrevApplications,
        LAG(TotalFunded)     OVER (ORDER BY MonthStart)              AS PrevTotalFunded,
        LAG(TotalReceived)   OVER (ORDER BY MonthStart)              AS PrevTotalReceived,
        LAG(AvgInterestRate) OVER (ORDER BY MonthStart)              AS PrevAvgInterestRate,
        LAG(AvgDTI)          OVER (ORDER BY MonthStart)              AS PrevAvgDTI
    FROM Metrics
)
SELECT
    MonthStart                                                       AS LatestMonth,
    Applications                                                     AS MTD_Applications,
    PrevApplications                                                 AS PMTD_Applications,
    CAST((Applications - PrevApplications) * 100.0
         / NULLIF(PrevApplications, 0) AS DECIMAL(10,4))             AS ApplicationsMoM_Pct,
    TotalFunded                                                      AS MTD_Funded,
    PrevTotalFunded                                                  AS PMTD_Funded,
    CAST((TotalFunded - PrevTotalFunded) * 100.0
         / NULLIF(PrevTotalFunded, 0) AS DECIMAL(10,4))              AS FundedMoM_Pct,
    TotalReceived                                                    AS MTD_Received,
    PrevTotalReceived                                                AS PMTD_Received,
    CAST((TotalReceived - PrevTotalReceived) * 100.0
         / NULLIF(PrevTotalReceived, 0) AS DECIMAL(10,4))            AS ReceivedMoM_Pct,
    CAST(AvgInterestRate AS DECIMAL(10,4))                           AS MTD_AvgInterestRate,
    CAST(PrevAvgInterestRate AS DECIMAL(10,4))                       AS PMTD_AvgInterestRate,
    CAST((AvgInterestRate - PrevAvgInterestRate) * 100.0
         / NULLIF(PrevAvgInterestRate, 0) AS DECIMAL(10,4))          AS AvgInterestRateMoM_Pct,
    CAST(AvgDTI AS DECIMAL(10,4))                                    AS MTD_AvgDTI,
    CAST(PrevAvgDTI AS DECIMAL(10,4))                                AS PMTD_AvgDTI,
    CAST((AvgDTI - PrevAvgDTI) * 100.0
         / NULLIF(PrevAvgDTI, 0) AS DECIMAL(10,4))                   AS AvgDTIMoM_Pct
FROM LagData
WHERE MonthStart = (SELECT MAX(MonthStart) FROM Metrics);
GO

-- 2.6 Risk and profit KPIs.
WITH Base AS
(
    SELECT
        COUNT(id)                                                    AS Applications,
        SUM(loan_amount)                                             AS TotalFunded,
        SUM(total_payment)                                           AS TotalReceived,
        SUM(CASE WHEN loan_status = 'Charged Off' THEN 1            ELSE 0 END) AS BadApplications,
        SUM(CASE WHEN loan_status = 'Charged Off' THEN loan_amount  ELSE 0 END) AS BadFunded,
        SUM(CASE WHEN loan_status = 'Charged Off' THEN total_payment ELSE 0 END) AS BadReceived,
        SUM(CASE WHEN loan_status = 'Fully Paid'  THEN 1            ELSE 0 END) AS GoodApplications,
        SUM(CASE WHEN loan_status = 'Current'     THEN 1            ELSE 0 END) AS CurrentApplications,
        SUM(CASE WHEN loan_status <> 'Current' THEN loan_amount     ELSE 0 END) AS FundedExclCurrent,
        SUM(CASE WHEN loan_status <> 'Current' THEN total_payment   ELSE 0 END) AS ReceivedExclCurrent,
        SUM(CASE WHEN annual_income > 300000 THEN 1 ELSE 0 END)     AS IncomeOutlierRows,
        AVG(CASE WHEN annual_income <= 300000 THEN annual_income END) AS AvgAnnualIncome
    FROM dbo.Loans
)
SELECT
    CAST(BadApplications * 100.0
         / NULLIF(Applications, 0) AS DECIMAL(10,4))                 AS BadLoanPct,
    CAST(GoodApplications * 100.0
         / NULLIF(Applications, 0) AS DECIMAL(10,4))                 AS GoodLoanPct,
    CAST((GoodApplications + CurrentApplications) * 100.0
         / NULLIF(Applications, 0) AS DECIMAL(10,4))                 AS GoodLoanPct_InclCurrent,
    CAST(CurrentApplications * 100.0
         / NULLIF(Applications, 0) AS DECIMAL(10,4))                 AS CurrentLoanPct,
    GoodApplications + BadApplications                               AS ResolvedApplications,
    CAST(BadApplications * 100.0
         / NULLIF(GoodApplications + BadApplications, 0) AS DECIMAL(10,4)) AS BadLoanPct_ExclCurrent,
    CAST(GoodApplications * 100.0
         / NULLIF(GoodApplications + BadApplications, 0) AS DECIMAL(10,4)) AS GoodLoanPct_ExclCurrent,
    CAST(BadFunded * 100.0
         / NULLIF(TotalFunded, 0) AS DECIMAL(10,4))                  AS FundedChargeOffRate,
    CAST((BadFunded - BadReceived) * 100.0
         / NULLIF(BadFunded, 0) AS DECIMAL(10,4))                    AS LossGivenDefault,
    CAST(BadReceived * 100.0
         / NULLIF(BadFunded, 0) AS DECIMAL(10,4))                    AS BadLoanRecoveryRate,
    BadFunded                                                        AS PortfolioAtRisk,
    TotalReceived - TotalFunded                                      AS NetProfit,
    ReceivedExclCurrent - FundedExclCurrent                          AS NetProfitExclCurrent,
    CAST((ReceivedExclCurrent - FundedExclCurrent) * 100.0
         / NULLIF(FundedExclCurrent, 0) AS DECIMAL(10,4))            AS PortfolioReturn,
    CAST(AvgAnnualIncome AS DECIMAL(18,2))                           AS AvgAnnualIncome,
    IncomeOutlierRows
FROM Base;
GO
