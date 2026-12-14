# SQL Server Layer

[DataVision](../README.md) · [Python](../python/README.md) · **SQL Server** · [Power BI](../powerbi/README.md) · [Docs](../docs/DOCUMENTATION.md)

**Database:** `DatavisionDB` · **Table:** `dbo.Loans` · **SQL Server 2019+**

Run the scripts **in order** from SSMS (or `sqlcmd`). Every script is idempotent:
it can be re-run from scratch without dropping the database manually.

---

## 1 · Scripts

| # | File | What it does | Expected result |
|---|---|---|---|
| 1 | [`01_load.sql`](01_load.sql) | Creates DB + table, `BULK INSERT`, 4 covering indexes, **7 validation queries** | 38,576 rows |
| 2 | [`02_analysis.sql`](02_analysis.sql) | 11 analysis blocks (KPIs → risk) | matches Power BI |
| 3 | [`03_views.sql`](03_views.sql) | 5 reusable views | see §5 |
| 4 | [`04_procs.sql`](04_procs.sql) | 3 parameterised procedures | see §6 |

### Before you run

`01_load.sql` reads:

```
C:\ProgramData\Datavision\financial_cleaned_16.csv
```

Change that path to your local copy. The file is a **16-column projection** of
`data/processed/financial_loan_cleaned.csv` — only the columns the SQL layer
uses. Because the full CSV is in a different column order, do **not** point
`BULK INSERT` at it directly; regenerate the 16-column file first:

```python
import pandas as pd
cols = ["id","address_state","grade","sub_grade","home_ownership","issue_date",
        "loan_status","purpose","term","verification_status","emp_length",
        "int_rate","dti","annual_income","loan_amount","total_payment"]
df = pd.read_csv("data/processed/financial_loan_cleaned.csv", usecols=cols)
df.to_csv("financial_cleaned_16.csv", index=False, lineterminator="\n")
```

---

## 2 · Table definition

| Column | Type | Notes |
|---|---|---|
| `id` | `INT NOT NULL` | Primary key `PK_Loans` |
| `address_state` | `CHAR(2) NOT NULL` | State code |
| `grade` | `CHAR(1) NOT NULL` | A–G |
| `sub_grade` | `CHAR(2) NOT NULL` | A1–G5 |
| `home_ownership` | `VARCHAR(10) NOT NULL` | |
| `issue_date` | `DATE NOT NULL` | |
| `loan_status` | `VARCHAR(12) NOT NULL` | |
| `purpose` | `VARCHAR(20) NOT NULL` | |
| `term` | `VARCHAR(10) NOT NULL` | |
| `verification_status` | `VARCHAR(20) NOT NULL` | |
| `emp_length` | `VARCHAR(12) NOT NULL` | |
| `int_rate` | `DECIMAL(9,6) NOT NULL` | fraction (0.0542 = 5.42%) |
| `dti` | `DECIMAL(9,6) NOT NULL` | fraction |
| `annual_income` | `DECIMAL(18,2) NOT NULL` | |
| `loan_amount` | `INT NOT NULL` | |
| `total_payment` | `INT NOT NULL` | |

`INT`/`DECIMAL` instead of `FLOAT` keeps control totals exact — the funded total
must be `435,757,075`, not `435,757,074.999`.

### Load options

```sql
BULK INSERT dbo.Loans
FROM '...\financial_cleaned_16.csv'
WITH (FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a',
      CODEPAGE = '65001', TABLOCK);
```

`0x0a` handles Unix line endings; `65001` = UTF-8; `TABLOCK` takes a bulk-update
lock for a faster load into an empty table.

---

## 3 · Indexes

| Index | Key | Include |
|---|---|---|
| `IX_Loans_issue_date` | `issue_date` | `loan_amount, total_payment, loan_status` |
| `IX_Loans_loan_status` | `loan_status` | `loan_amount, total_payment` |
| `IX_Loans_address_state` | `address_state` | `loan_amount, total_payment, loan_status` |
| `IX_Loans_purpose` | `purpose` | `loan_amount, total_payment, loan_status` |

Each index covers every column its query touches, so the aggregations are served
from the index without key lookups. The date procedures are written as half-open
ranges (`>= … AND < …`) — **SARGable** — so `IX_Loans_issue_date` is still used.

---

## 4 · Validation — 7 checks in `01_load.sql`

| # | Query | Expected |
|---|---|---|
| V1 | `COUNT(*)` | **38,576** |
| V2 | NULL scan over all 16 columns | **0** in every column |
| V3 | Duplicate `id` (`GROUP BY … HAVING COUNT(*) > 1`) | **0 rows** |
| V4 | `MIN/MAX(issue_date)` | **2021-01-01 → 2021-12-12** |
| V5 | `SUM(loan_amount)`, `SUM(total_payment)` | **435,757,075** / **473,070,933** |
| V6 | `loan_status` distribution | **32,145 / 1,098 / 5,333** |
| V7 | `int_rate`, `dti` ranges | **0.0542–0.2459** / **0.0000–0.2999** |

These are the control totals that Power BI cards and the Python notebook must
also produce. A mismatch anywhere means a broken load.

---

## 5 · Analysis blocks (`02_analysis.sql`)

| Block | Content |
|---|---|
| 2.1 | Core KPIs — applications, funded, received, **weighted** rate/DTI, plus simple `AVG` for comparison |
| 2.2 | Loan category pivot (Good / Bad / Current) with % of total |
| 2.2b | Status detail — per-status weighted rate/DTI and latest-month funded/received |
| 2.3a–e | Breakdown by purpose, state, term, grade, home ownership |
| 2.4 | Monthly series with bad-loan % and **month-over-month** % (`LAG`) |
| 2.5 | **MTD vs. PMTD** with MoM % — chained CTEs + `DATEFROMPARTS` |
| 2.6 | Risk & profit — charge-off rate, recovery, PAR, net profit, portfolio return |

Weighted KPIs use the same formula as the report:

```sql
CAST(SUM(CAST(int_rate AS FLOAT) * loan_amount)
     / NULLIF(SUM(loan_amount), 0) * 100 AS DECIMAL(10,4)) AS AvgInterestRate
```

`NULLIF` prevents division by zero on an empty selection.

---

## 6 · Views (`03_views.sql`)

All five return the same shape: period, `Applications`, `TotalFunded`,
`TotalReceived`, `BadLoanPct`.

| View | Grain |
|---|---|
| `vw_Daily` | one row per `issue_date` |
| `vw_Weekly` | one row per week, Monday start |
| `vw_Monthly` | one row per issue month |
| `vw_By_State` | one row per `address_state` |
| `vw_By_Purpose` | one row per `purpose` |

```sql
SELECT * FROM dbo.vw_By_State ORDER BY TotalFunded DESC;
```

Week start is computed as
`DATEADD(DAY, -(DATEDIFF(DAY, '19000101', issue_date) % 7), issue_date)` — no
`SET DATEFIRST` dependency.

---

## 7 · Procedures (`04_procs.sql`)

| Procedure | Parameters | Returns |
|---|---|---|
| `sp_By_State` | `@State VARCHAR(2)` | State · Applications · Funded · Received · Profit |
| `sp_By_Purpose` | `@Purpose VARCHAR(50)` | Purpose · Applications · Funded · Received · Profit |
| `sp_By_Month` | `@Year INT, @Month INT` | that month's metrics |

```sql
EXEC dbo.sp_By_State   @State = 'CA';
EXEC dbo.sp_By_Purpose @Purpose = 'Debt Consolidation';
EXEC dbo.sp_By_Month   @Year = 2021, @Month = 12;
```

`sp_By_Month` filters with a half-open range so the index is used:

```sql
WHERE issue_date >= DATEFROMPARTS(@Year, @Month, 1)
  AND issue_date <  DATEADD(MONTH, 1, DATEFROMPARTS(@Year, @Month, 1))
```

---

## 8 · Cross-check with the report

| Metric | SQL | Power BI |
|---|---|---|
| Rows | 38,576 | 38,576 |
| Funded | 435,757,075 | 435,757,075 |
| Received | 473,070,933 | 473,070,933 |
| Good / Bad / Current | 32,145 / 5,333 / 1,098 | 32,145 / 5,333 / 1,098 |
| Weighted interest | 12.81% | 12.81% |
| Weighted DTI | 13.62% | 13.62% |

---

<p align="center"><i>DataVision Team · DEPI Graduation Project · 2026</i></p>
