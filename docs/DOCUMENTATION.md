# DataVision — Documentation

[DataVision](../README.md) · [Python](../python/README.md) · [SQL Server](../sql/README.md) · [Power BI](../powerbi/README.md) · **Docs**

Architecture, data dictionary and insights & methodology for the Bank Loan
Analysis & Credit Risk Intelligence project, combined in one file.

## Contents

- [Architecture](#architecture)
- [Data Dictionary](#data-dictionary)
- [Insights & Methodology](#insights--methodology)

---

# Architecture

**DataVision — Bank Loan Analysis & Credit Risk Intelligence**

How the project is put together, why each decision was made, and how the pieces
fit together. For the column-level reference see
[`Data Dictionary`](#data-dictionary); for the Power BI model see
[`../powerbi/README.md`](../powerbi/README.md).

---

## 1 · Design goals

| Goal | How it is achieved |
|---|---|
| **One source of truth** | Exactly one cleaned dataset (`financial_loan_cleaned.csv`, 38,576 × 39) feeds SQL Server, Power BI and the Plotly dashboard. |
| **Numbers you can defend** | Every KPI is loan-amount weighted and reproduced independently in three tools (see [Validation](#7--validation-strategy)). |
| **Analyst-friendly** | SQL exposes reusable views/procedures; Power BI exposes measures grouped into display folders, not raw columns. |
| **Safe sharing** | Eight RLS roles let the same report serve state, grade, income and DTI audiences without duplication. |
| **Reproducible** | Notebooks → CSV → SQL scripts → PBIX, all in order, no manual intermediate steps. |

---

## 2 · End-to-end flow

```
                 ┌──────────────────────────────────────────────┐
                 │  data/raw/financial_loan_data.xlsx           │
                 │  38,576 rows · 24 columns                    │
                 └───────────────────────┬──────────────────────┘
                                         │
                          ┌──────────────▼──────────────┐
                          │  Python · cleaning           │
                          │  loan_data_cleaning.ipynb    │
                          │  · text standardisation      │
                          │  · mojibake repair           │
                          │  · 15 derived features       │
                          └──────────────┬──────────────┘
                                         │
                 ┌───────────────────────▼──────────────────────┐
                 │  data/processed/financial_loan_cleaned.csv   │
                 │  38,576 rows · 39 columns · zero nulls       │
                 └───────┬───────────────────────────┬──────────┘
                         │                           │
        ┌────────────────▼─────────────┐   ┌─────────▼──────────────────┐
        │  SQL Server · DatavisionDB   │   │  Power BI · Datavision.pbix │
        │  01_load    16-col load      │   │  Power Query import         │
        │  02_analysis  12 analyses    │   │  Calendar (M)               │
        │  03_views     5 views        │   │  92 DAX measures            │
        │  04_procs     3 procedures    │   │  6 pages · 8 RLS roles      │
        └────────────────┬─────────────┘   └─────────┬──────────────────┘
                         │                           │
                         └───────────┬───────────────┘
                                     ▼
                        Same totals in all tools
```

A fourth, lighter branch exists for exploration: `loan_data_visualization.ipynb`
reads the same CSV and exports a standalone Plotly dashboard
(`loan_dashboard.html`).

---

## 3 · Layer 1 — Python (ingest & prepare)

| Stage | File | Output |
|---|---|---|
| Ingest | `data/raw/financial_loan_data.xlsx` (Excel, 24 columns) | DataFrame |
| Clean | `python/loan_data_cleaning.ipynb` | typed, standardised frame |
| Engineer | same notebook | +15 analytical columns |
| Export | same notebook | `data/processed/financial_loan_cleaned.csv` |
| Explore | `python/loan_data_visualization.ipynb` | charts + `loan_dashboard.html` |

**Cleaning decisions**

- **Text values** are normalised to a single spelling (`36 months` / `60 months`,
  `Debt Consolidation`, `10+ years`, …) so grouping later never splits a category.
- **Job titles** arrived with mixed encodings (mojibake such as `Ã©`). They are
  re-decoded from `latin-1`/`cp1252` to UTF-8; unresolved values become `Unknown`.
  `emp_title` is kept for reference but is not used as a report dimension.
- **No rows are dropped.** Nulls, duplicates and ID uniqueness are verified rather
  than "fixed" silently, because the source turned out to be clean on those axes.
- **Rates stay as fractions** (`int_rate` 0.0542–0.2459, `dti` 0–0.2999) so that
  every consumer can apply its own percentage formatting consistently.
- **Dates stay ISO strings** in the CSV so that SQL Server and Power BI parse them
  identically (`YYYY-MM-DD`).

**Why the 15 derived columns live in Python, not in the report**

They are needed by *both* SQL Server and Power BI (bands, flags, sort orders).
Computing them once upstream guarantees the two tools cannot drift apart.

---

## 4 · Layer 2 — SQL Server (validate & package)

Database `DatavisionDB`, single table `dbo.Loans`.

### Load strategy

`01_load.sql` loads a **16-column projection** of the cleaned CSV — the columns
the analysis layer actually uses — with `BULK INSERT` (`FIRSTROW = 2`,
`ROWTERMINATOR = 0x0a`, `CODEPAGE = 65001`, `TABLOCK`). Loading a narrow,
strongly-typed table keeps the fact table small and makes control totals exact
(`INT`/`DECIMAL` rather than floating point).

### Indexing

| Index | Key | Included columns | Serves |
|---|---|---|---|
| `IX_Loans_issue_date` | `issue_date` | `loan_amount, total_payment, loan_status` | daily / weekly / monthly views, MTD |
| `IX_Loans_loan_status` | `loan_status` | `loan_amount, total_payment` | Good/Bad split, charge-off rate |
| `IX_Loans_address_state` | `address_state` | `loan_amount, total_payment, loan_status` | state views, `sp_By_State` |
| `IX_Loans_purpose` | `purpose` | `loan_amount, total_payment, loan_status` | purpose views, `sp_By_Purpose` |

Each index **covers** its query, so the report-style aggregations avoid key
lookups. The procedure date filter is written as a half-open range
(`>= DATEFROMPARTS(...) AND < DATEADD(MONTH, 1, ...)`) — SARGable, so the index is
still used instead of being bypassed by `YEAR()`/`MONTH()` on the column.

### Script responsibilities

| Script | Contains | Output |
|---|---|---|
| `01_load.sql` | database, table, 4 indexes, load, **7 validation queries** | trusted fact table |
| `02_analysis.sql` | KPIs, category pivot, state/term/purpose breakdowns, monthly series, MTD vs PMTD (`LAG`), risk & profitability | ad-hoc analysis |
| `03_views.sql` | `vw_Daily`, `vw_Weekly`, `vw_Monthly`, `vw_By_State`, `vw_By_Purpose` | reusable datasets |
| `04_procs.sql` | `sp_By_State`, `sp_By_Purpose`, `sp_By_Month` | parameterised reporting |

Detail and expected results: [`../sql/README.md`](../sql/README.md).

---

## 5 · Layer 3 — Power BI (model & report)

### Semantic model

```
                 ┌──────────────────────────┐
                 │  Calendar                │   ← built in Power Query (M)
                 │  Date (key) Year Quarter │      from MIN/MAX issue_date
                 │  Month Name Day Weekday  │
                 │  Date Hierarchy          │
                 └───────────┬──────────────┘
                             │ 1
                             │   Loans.issue_date → Calendar.Date
                             │ *
                 ┌───────────▼──────────────┐
                 │  Loans  (fact)           │
                 │  35 columns              │
                 │  Grade Hierarchy         │
                 └──────────────────────────┘

  Disconnected helper tables (no relationship — used as slicers/controls):
  ┌───────────────┐  ┌────────────────────┐  ┌──────────────────┐
  │ Metric        │  │ Dimension Parameter │  │ Risk Threshold   │
  │ 3 metrics     │  │ 6 dimensions        │  │ 5–30 (what-if)   │
  └───────────────┘  └────────────────────┘  └──────────────────┘
```

- **Single physical relationship**: `Loans[issue_date]` (many) → `Calendar[Date]`
  (one). Everything else is a measure, a hierarchy or a disconnected parameter
  table, which keeps the model simple and the filter behaviour predictable.
- **Calendar is generated, not imported** — `List.Dates` between the minimum and
  maximum `issue_date`, so it can never fall out of sync with the fact table, and
  `Month`/`Weekday` sort columns are explicit rather than locale-dependent.
- **Parameter tables are disconnected on purpose**: a field parameter and a
  what-if series must not filter the fact table through a relationship; their
  selection is read by DAX instead.

### Measure design

92 measures in display folders — see
[`../powerbi/README.md`](../powerbi/README.md#measures-by-folder). Three rules:

1. **Weight, don't average.** `Avg Interest Rate` and `Avg DTI` are
   `SUMX(Loans, rate * loan_amount) / SUM(loan_amount)` — a 7% loan of $30k and a
   20% loan of $1k must not count equally.
2. **Guard every division.** `DIVIDE`/`NULLIF` means an empty slicer selection
   returns blank, never `#DIV/0!`.
3. **Presentation is separate from logic.** Numeric measures are wrapped by label
   measures (`MTD Label …`, `MoM Text …`, `MoM Color …`) so a visual can show an
   arrow and a colour without duplicating business logic.

### Report structure

Six pages, one narrative: Home → Summary → Overview → Risk Insights → Details →
TT Loan (hidden tooltip). Navigation buttons and a custom theme
(`powerbi/theme/BankLoan_Theme.json`) keep the look consistent: navy `#0B1F4B`,
gold `#C9A227`.

### Interaction features

| Feature | Where | Implementation detail |
|---|---|---|
| Drill-through | `Details` | Targets `State Name` and `grade`, `requireSingleSelect = true` on both |
| Drill-down | Overview / Details | `Calendar.Date Hierarchy` (Year→Quarter→Month→Date), `Grade Hierarchy` (Grade→Sub Grade) |
| Report-page tooltip | `TT Loan` | 320×220, `visibility: HiddenInViewMode`, 6 KPI cards, bound to all 64 data visuals |
| Metric switcher | Overview | `Metric` table + `Selected Metric` measure driving 6 visuals |
| Dimension switcher | Overview | `Dimension Parameter` (6 dimensions) driving the `BREAK DOWN BY` dropdown + `Breakdown Metric` |
| Risk appetite | Risk Insights | `Risk Threshold` what-if (5–30, default 15) with a live `Threshold Impact` readout |
| RLS | model | 8 roles, one table filter each |

> **Scope honesty:** all three parameters are wired to report controls: the
> `Metric` switcher across the Overview page, the `Dimension Parameter` (6 fields)
> as the break-down-by dropdown, and the `Risk Threshold` what-if (5–30) on the
> Risk Insights page with a live loan-count readout. This is kept in sync in
> every README rather than overstated.

---

## 6 · Why three tools?

The pipeline deliberately overlaps. Python is the fastest place to explore and
clean; SQL Server is the place to enforce types, keys and repeatable aggregates;
Power BI is the place to *communicate*. Running the same KPIs through all three
turns a bug into a visible disagreement instead of a silent wrong number.

---

## 7 · Validation strategy

| Check | Where | Expected |
|---|---|---|
| Row count | SQL V1 · Power BI card · Python `len(df)` | 38,576 |
| NULL scan | SQL V2 · Python `isna().sum()` | 0 |
| Duplicate `id` | SQL V3 · Python `duplicated()` | 0 |
| Date range | SQL V4 | 2021-01-01 → 2021-12-12 |
| Control totals | SQL V5 vs. Power BI cards | $435,757,075 funded · $473,070,933 received |
| Status distribution | SQL V6 vs. donuts | 32,145 / 1,098 / 5,333 |
| Value ranges | SQL V7 | rate 0.0542–0.2459 · DTI 0–0.2999 |

---

## 8 · Known limitations

- **December 2021 is partial** (data ends 12 Dec), so the last month must never be
  read as a decline in volume — the charts annotate this.
- **`Current` loans (2.9%) have not finished repaying.** Counting their partial
  payments as profit understates the true return; the report therefore also
  reports return *excluding current loans* (7.67% vs. 8.56% overall).
- **`G` grade + 36-month is a small cell** (low n), so its 37.5% default rate is
  noisy; grade-level and term-level conclusions are drawn from the full
  distributions, not from that single cell.
- **Descriptive, not predictive.** The project ranks risk tiers; it does not train
  a probability-of-default model. See the roadmap in the main README.
- **`application_type` is constant** (`INDIVIDUAL`) and `Country` is always
  `United States`; both are kept for schema completeness, not as dimensions.

---

## 9 · Repository map (what produces what)

| Path | Produces | Consumed by |
|---|---|---|
| `data/raw/financial_loan_data.xlsx` | — | cleaning notebook |
| `data/raw/financial_loan.csv` | — | reference / parity checks |
| `python/loan_data_cleaning.ipynb` | `data/processed/financial_loan_cleaned.csv` | SQL, Power BI, viz notebook |
| `python/loan_data_visualization.ipynb` | `python/loan_dashboard.html`, PNG exports | exploration |
| `sql/01_load.sql` | `dbo.Loans` | `02`–`04` |
| `sql/02_analysis.sql` … `04_procs.sql` | analysis, views, procedures | analysts, SSMS |
| `powerbi/Datavision.pbix` | report + model | end users |
| `powerbi/theme/BankLoan_Theme.json` | visual theme | `.pbix` |
| `screenshots/` | report pages | README |
| `docs/` | presentation, this documentation | reviewers |

---

<p align="center"><i>DataVision Team · DEPI Graduation Project · 2026</i></p>

---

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

---

# Insights & Methodology

**DataVision — Bank Loan Analysis & Credit Risk Intelligence**

What the data says, how each number was calculated, and where the conclusions
stop being trustworthy. Every figure below is reproducible from
`data/processed/financial_loan_cleaned.csv` (38,576 loans, 2021).

---

## 0 · Headline numbers

| Metric | Value |
|---|---|
| Loans | 38,576 |
| Funded | $435,757,075 |
| Received | $473,070,933 |
| Net profit | $37,313,858 |
| Default rate | **13.82%** (5,333 loans) |
| Portfolio at Risk | **$65,532,225** (15.04% of funded) |
| Loss Given Default | **43.10%** |
| Recovery rate | 56.90% |
| Weighted interest | 12.81% |
| Weighted DTI | 13.62% |

> **How to read "return".** Overall `net / funded` is 8.56%, but that treats
> still-running `Current` loans as if their partial payments were final. Excluding
> current loans the return is **7.67%**, which is the fairer number. Both are
> reported so the difference is visible.

---

## 1 · Risk is priced — but not perfectly

Interest rate rises monotonically with grade, and so does default:

| Grade | Weighted interest | Default rate | Loans |
|---|---|---|---|
| A | 7.39% | **5.7%** | 9,689 |
| B | 11.09% | 11.5% | 11,674 |
| C | 13.60% | 16.0% | 7,904 |
| D | 15.85% | 20.7% | 5,182 |
| E | 17.91% | 24.8% | 2,786 |
| F | 19.94% | 30.3% | 1,028 |
| G | 21.51% | **31.3%** | 313 |

**Risk lift: 5.5×** from A to G.

**So what?** The ordering is right — the lender prices risk in the correct
direction — but the *spread* is the problem. Grade G earns 2.9× the rate of A
while defaulting 5.5× as often. At 31.3% default and 43.1% LGD, expected loss on
G is roughly `0.313 × 0.431 ≈ 13.5%` of principal — the 21.5% rate covers it only
if the surviving 68.7% pay in full, which leaves almost no margin for
concentration. Grades E–G should be **limit-capped**, not just priced up.

---

## 2 · Term is the second-strongest lever

| Term | Loans | Default |
|---|---|---|
| 36 months | 28,237 | **10.7%** |
| 60 months | 10,339 | **22.3%** |

Default doubles — and it doubles *within* the same grade:

| Grade | 36-month | 60-month |
|---|---|---|
| A | 5.6% | 8.4% |
| B | 10.2% | 16.2% |
| C | 14.0% | 20.9% |
| D | 17.5% | 25.6% |
| E | 19.7% | 27.1% |
| F | 26.2% | 31.3% |
| G | 37.5%* | 30.0% |

\* **Small cell** — Grade G / 36-month has very few loans. Do not quote 37.5% as a
finding; the reliable statement is "60-month loans default about twice as often at
every grade A–F". The effect is a *term* effect, not a grade effect.

---

## 3 · Purpose separates the tail

| Purpose | Default | Loans |
|---|---|---|
| Wedding | 9.3% | 928 |
| Major Purchase | 9.8% | 2,110 |
| Credit Card | 10.2% | 4,998 |
| Car | 10.4% | 1,497 |
| Home Improvement | 11.4% | 2,876 |
| Vacation | 14.2% | 352 |
| **Debt Consolidation** | **14.6%** | 18,214 |
| Medical | 15.0% | 667 |
| Moving | 15.0% | 559 |
| Other | 15.4% | 3,824 |
| House | 15.6% | 366 |
| Educational | 15.9% | 315 |
| **Small Business** | **25.6%** | 1,776 |

*(Renewable Energy omitted: 94 loans — too few to rate.)*

**Debt Consolidation** is the engine of the book — **53.3% of funded amount** at
14.6%, just above the 13.8% portfolio average. It is not the problem. **Small
Business** is: 4.6% of loans but **25.6% default** — 1.9× the portfolio rate. This
is the one segment where a dedicated policy (lower limits, stronger verification,
or a separate product) is clearly justified.

---

## 4 · Income and DTI behave as expected — with a caveat

| Income band | Default | Loans |
|---|---|---|
| `< 40K` | **17.1%** | 8,415 |
| `40K – 60K` | 14.5% | 10,698 |
| `60K – 80K` | 13.5% | 8,547 |
| `80K – 100K` | 11.6% | 4,771 |
| `100K +` | **10.4%** | 6,145 |

| DTI band | Default | Loans |
|---|---|---|
| `0 – 5%` | 11.9% | 4,953 |
| `5 – 10%` | 12.1% | 7,822 |
| `10 – 15%` | 13.8% | 9,646 |
| `15 – 20%` | 15.0% | 8,864 |
| `20 – 25%` | **15.9%** | 6,643 |
| `25%+` | 12.2% | 648 |

Income falls and risk rises smoothly — a 6.7-point gap from bottom to top band.
**DTI is monotonic only up to 25%**, then drops. That is a **selection effect**, not
a protective one: borrowers above 25% DTI are few (648) and were probably approved
only with compensating strengths. Do not read `25%+` as "safe".

**Verification status** is counter-intuitive:

| Status | Default | Loans |
|---|---|---|
| Not Verified | 12.2% | 16,464 |
| Source Verified | 14.1% | 9,777 |
| Verified | **15.7%** | 12,335 |

Verified loans default *more*. This is adverse selection in the approval process
(verification is applied to applicants who look riskier), not evidence that
verification hurts. It does mean "verified" must not be used as a risk-relief flag.

---

## 5 · Geography is concentrated

| State | Share of funded |
|---|---|
| **California** | **18.01%** |
| New York | 9.66% |
| Texas | 7.17% |
| Florida | 6.90% |
| New Jersey | 4.97% |
| Illinois | 3.93% |

The top three states are **34.8%** of the book, California alone nearly one fifth.
State risk is *not* dramatically different (default rates cluster near the average),
so this is a **concentration risk**, not a quality risk: a California-specific
shock (housing, employment) would hit a fifth of the portfolio at once.

---

## 6 · The portfolio is profitable but thin

| | Value |
|---|---|
| Funded | $435,757,075 |
| Received | $473,070,933 |
| Net | $37,313,858 |
| Return on funded | 8.56% |
| Return excl. current loans | **7.67%** |
| Loss on bad loans | $28,247,462 funded − received gap |

A 13.8% default rate consumes most of the interest margin: gross interest is
roughly 12.8% weighted, and after the 43.1% loss on the 15% of funded amount that
goes bad, the residual return is in the high single digits. There is very little
room for a rise in default rates — which is exactly why the grade/term/purpose
findings above matter operationally, not just descriptively.

---

## 7 · Recommendations (in priority order)

1. **Cap exposure to Grades E–G.** They are 10.7% of loans and default at
   24.8%–31.3%. Cap per-loan limits and total E–G exposure rather than relying on
   a higher rate to compensate.
2. **Restrict 60-month terms.** Twice the default at the same grade. Require
   stronger income/DTI evidence, or price 60-month loans off the next grade up.
3. **Treat Small Business as its own product.** 25.6% default is a different
   business, not an outlier to be averaged away.
4. **Set an income floor / band policy.** Under-$40K borrowers default at 17.1%;
   a minimum income band with lower limits is defensible.
5. **Cap state concentration.** California ≤ 18% today; set a ceiling before it
   grows, then New York and Texas.
6. **Do not use verification status as a risk-relief signal.** The data shows the
   opposite association; use grade, term, purpose and income band instead.

---

## 8 · Methodology notes

- **Weighted, not simple, averages.** Interest and DTI are weighted by
  `loan_amount` in SQL (`SUM(rate*amount)/SUM(amount)`) and in DAX
  (`SUMX`/`DIVIDE`), so a $500 loan cannot move a portfolio KPI.
- **Bad = `Charged Off`.** `Current` loans are excluded from default rates but are
  included in funded/return totals; return excluding current is reported
  separately.
- **LGD** = `(bad funded − bad received) / bad funded`. It measures loss *given*
  default, independent of how many loans default.
- **PAR** = funded amount of bad loans. **PAR %** divides by total funded.
- **No imputation.** Nulls were verified to be zero rather than filled. The one
  data-quality exception, extreme incomes (> $300K, 173 rows), is **flagged**
  (`Is Income Outlier`) not deleted, so the reader can choose.
- **December is partial** (ends 12 Dec 2021). Monthly charts annotate this; do not
  interpret the final month as a trend.

---

## 9 · Caveats

| Caveat | Impact |
|---|---|
| December 2021 partial | Final month looks like a dip; it is a truncated month. |
| `Current` loans still open | Overall return (8.56%) overstates realised return; use 7.67%. |
| Small cells (G + 36m; `25%+` DTI; Renewable Energy) | Rates are noisy; not used for conclusions. |
| Self-reported income | `annual_income` is borrower-declared; verification status is an imperfect proxy. |
| Descriptive only | Risk tiers, not a probability-of-default model — no PD score, no uplift. |
| One year of data | No through-the-cycle view; 2021 was a specific macro environment. |

---

<p align="center"><i>DataVision Team · DEPI Graduation Project · 2026</i></p>
