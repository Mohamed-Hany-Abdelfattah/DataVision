# Architecture

**DataVision — Bank Loan Analysis & Credit Risk Intelligence**

How the project is put together, why each decision was made, and how the pieces
fit together. For the column-level reference see
[`DATA_DICTIONARY.md`](DATA_DICTIONARY.md); for the Power BI model see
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
        │  03_views     5 views        │   │  79 DAX measures            │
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

79 measures in 8 display folders — see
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
| Report-page tooltip | `TT Loan` | 320×220, `visibility: HiddenInViewMode`, 6 KPI cards, bound to 8 visuals |
| Metric switcher | Overview | `Metric` table + `Selected Metric` measure driving 6 visuals |
| RLS | model | 8 roles, one table filter each |

> **Scope honesty:** the `Metric` parameter is wired to visuals; the
> `Dimension Parameter` (6 fields) and `Risk Threshold` what-if (5–30) exist in
> the model with their DAX measures and are ready to be surfaced, but are not yet
> bound to report controls. This is documented in every README rather than
> overstated.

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
| `python/loan_data_visualization.ipynb` | `python/loan_dashboard.html`, charts | README, exploration |
| `sql/01_load.sql` | `dbo.Loans` | `02`–`04` |
| `sql/02_analysis.sql` … `04_procs.sql` | analysis, views, procedures | analysts, SSMS |
| `powerbi/Datavision.pbix` | report + model | end users |
| `powerbi/theme/BankLoan_Theme.json` | visual theme | `.pbix` |
| `screenshots/` | report pages, generated charts | README |
| `docs/` | presentation, guides, this documentation | reviewers |

---

<p align="center"><i>DataVision Team · DEPI Graduation Project · 2026</i></p>
