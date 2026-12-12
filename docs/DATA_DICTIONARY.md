# Data Dictionary

**`data/processed/financial_loan_cleaned.csv` — 38,576 rows × 39 columns**

- Grain: **one row per loan** (`id` is unique).
- **Zero null values** in every column (verified in Python and in SQL check V2).
- Rates (`int_rate`, `dti`) and all percentages are stored as **fractions**
  (0.0542 = 5.42%), not as 0–100 numbers.
- Dates are stored as ISO strings (`YYYY-MM-DD`).

Legend: **N** = number of distinct non-null values · **Src** = original column ·
**Eng** = engineered in `python/loan_data_cleaning.ipynb`.

---

## 1 · Identifiers

| Column | Type | N | Range | Description |
|---|---|---|---|---|
| `id` | int64 | 38,576 | 54,734 – 1,077,500 | Loan identifier. **Primary key**, unique. |
| `member_id` | int64 | 38,576 | 70,699 – 1,314,170 | Borrower membership identifier. Also unique in this slice. |

---

## 2 · Loan characteristics

| Column | Type | N | Range / values | Description |
|---|---|---|---|---|
| `loan_amount` | int64 | 880 | 500 – 35,000 | Amount funded, USD. |
| `total_payment` | int64 | 19,525 | 34 – 58,564 | Amount received so far, USD (principal + interest). |
| `installment` | float64 | 15,132 | 15.69 – 1,305.19 | Monthly instalment, USD. |
| `int_rate` | float64 | 371 | 0.0542 – 0.2459 | Interest rate as a **fraction** (5.42% – 24.59%). |
| `term` | string | 2 | `36 months`, `60 months` | Contractual loan term. |
| `grade` | string | 7 | `A` … `G` | Lender risk grade (A = safest). |
| `sub_grade` | string | 35 | `A1` … `G5` | 5 sub-grades per grade. |
| `purpose` | string | 14 | `Car`, `Credit Card`, `Debt Consolidation`, `Educational`, `Home Improvement`, `House`, `Major Purchase`, `Medical`, `Moving`, `Other`, `Renewable Energy`, `Small Business`, `Vacation`, `Wedding` | Stated reason for the loan. |
| `loan_status` | string | 3 | `Fully Paid`, `Current`, `Charged Off` | Repayment outcome. |
| `verification_status` | string | 3 | `Not Verified`, `Source Verified`, `Verified` | Income verification level. |
| `application_type` | string | 1 | `INDIVIDUAL` | **Constant** in this dataset; kept for schema completeness. |
| `issue_date` | string | 65 | 2021-01-01 – 2021-12-12 | Loan issue date (ISO). Latest month is partial. |

---

## 3 · Borrower profile

| Column | Type | N | Range / values | Description |
|---|---|---|---|---|
| `annual_income` | float64 | 5,096 | 4,000 – 6,000,000 | Self-reported annual income, USD. Median $60,000. |
| `dti` | float64 | 2,863 | 0 – 0.2999 | Debt-to-income as a **fraction** (0% – 29.99%). |
| `emp_length` | string | 11 | `< 1 year`, `1 year` … `9 years`, `10+ years` | Employment length band. |
| `emp_title` | string | 28,522 | free text | Job title; mojibake repaired, **1,438** unresolved → `Unknown`. Reference only. |
| `home_ownership` | string | 5 | `RENT`, `MORTGAGE`, `OWN`, `OTHER`, `NONE` | Housing status. |
| `address_state` | string | 50 | two-letter code, e.g. `CA`, `NY`, `TX` | Borrower state. |
| `total_acc` | int64 | 82 | 2 – 90 | Total credit accounts on file. |

---

## 4 · Dates

| Column | Type | N | Range | Description |
|---|---|---|---|---|
| `issue_date` | string | 65 | 2021-01-01 – 2021-12-12 | Loan issue date. Joined to `Calendar[Date]` in Power BI. |
| `last_credit_pull_date` | string | 107 | 2021 | Last credit-file pull. |
| `last_payment_date` | string | 102 | 2021 | Most recent payment received. |
| `next_payment_date` | string | 102 | 2021-02-08 – 2022-01-15 | Next scheduled payment (can spill into 2022). |

---

## 5 · Engineered features (15)

### 5.1 Status flags

| Column | Type | Values | Formula / rule | Used for |
|---|---|---|---|---|
| `Loan Category` | string | `Good Loan`, `Bad Loan`, `Current Loan` | `Fully Paid` → Good · `Charged Off` → Bad · `Current` → Current | Donuts, status table |
| `Is Bad` | int64 | 0 / 1 | 1 when `loan_status = 'Charged Off'` (5,333 loans) | Every default rate |
| `Is Current` | int64 | 0 / 1 | 1 when `loan_status = 'Current'` (1,098 loans) | Return-excluding-current |

### 5.2 Numeric helpers

| Column | Type | Values | Formula / rule | Used for |
|---|---|---|---|---|
| `Term Months` | int64 | 36 / 60 | `36 months` → 36, `60 months` → 60 | Numeric term axis |
| `Emp Length Order` | int64 | 0 – 10 | `< 1 year` → 0 … `10+ years` → 10 | Sort order for `emp_length` |
| `Sub Grade No` | int64 | 1 – 5 | numeric part of `sub_grade` (`B3` → 3) | Sub-grade axis ordering |
| `Net Amount` | int64 | −34,196 – 23,564 | `total_payment − loan_amount` | Profit per loan |

### 5.3 Analytic bands

| Column | Type | Values | Rule | Order column |
|---|---|---|---|---|
| `Income Band` | string | `< 40K`, `40K - 60K`, `60K - 80K`, `80K - 100K`, `100K +` | bins on `annual_income` | `Income Band Order` (0–4) |
| `DTI Band` | string | `0 - 5%`, `5 - 10%`, `10 - 15%`, `15 - 20%`, `20 - 25%`, `25%+` | bins on `dti` | `DTI Band Order` (0–5) |
| `Interest Band` | string | `< 8%`, `8 - 11%`, `11 - 14%`, `14 - 17%`, `17%+` | bins on `int_rate` | *(sorted by label order)* |

### 5.4 Geography & quality

| Column | Type | Values | Rule | Used for |
|---|---|---|---|---|
| `State Name` | string | 50 full names, e.g. `California` | mapped from `address_state` | Labels, drill-through |
| `Country` | string | `United States` | constant | Map visual |
| `Is Income Outlier` | int64 | 0 / 1 | 1 when `annual_income > 300,000` (173 loans) | Data-quality card |

---

## 6 · Derived metrics (not columns)

These are computed at query time, identically in SQL and DAX:

| Metric | Definition | Portfolio value |
|---|---|---|
| Default / bad rate | `SUM(Is Bad) / COUNT(id)` | **13.82%** |
| Good rate | `SUM(loan_status='Fully Paid') / COUNT(id)` | **83.33%** |
| Weighted interest | `Σ(int_rate × loan_amount) / Σ(loan_amount)` | **12.81%** |
| Weighted DTI | `Σ(dti × loan_amount) / Σ(loan_amount)` | **13.62%** |
| Portfolio at Risk (PAR) | `Σ(loan_amount where Is Bad) ` | **$65,532,225** |
| PAR % | `PAR / Σ(loan_amount)` | **15.04%** |
| Loss Given Default (LGD) | `(bad funded − bad received) / bad funded` | **43.10%** |
| Recovery rate | `bad received / bad funded` | **56.90%** |
| Charge-off rate (funded) | `Σ(loan_amount where Is Bad) / Σ(loan_amount)` | **15.04%** |
| Net profit | `Σ(total_payment) − Σ(loan_amount)` | **$37,313,858** |
| Portfolio return | `net profit / Σ(loan_amount)` | **8.56%** (7.67% excl. current) |

---

## 7 · Data quality summary

| Check | Result |
|---|---|
| Rows | 38,576 |
| Columns | 39 (24 source + 15 engineered) |
| Null cells | **0** |
| Duplicate `id` | **0** |
| Date range | 2021-01-01 → 2021-12-12 |
| `isna` after cleaning | 0 in all 39 columns |
| Constant columns | `application_type`, `Country` |
| Known outliers | 173 incomes above $300,000 (flagged `Is Income Outlier`) |

---

<p align="center"><i>DataVision Team · DEPI Graduation Project · 2026</i></p>
