![DataVision — Bank Loan Analysis & Credit Risk Intelligence](assets/hero_banner.png)

# Bank Loan Analysis & Credit Risk Intelligence

**English** · [العربية](README_AR.md)

**DataVision Team** · Graduation Project · Digital Egypt Pioneers Initiative (DEPI)

[![Repo](https://img.shields.io/badge/repo-DataVision-0B1F4B)](https://github.com/Mohamed-Hany-Abdelfattah/DataVision)
[![Python](https://img.shields.io/badge/Python-3.12-3776AB?logo=python&logoColor=white)](https://www.python.org/)
[![SQL Server](https://img.shields.io/badge/SQL%20Server-T--SQL-CC2927?logo=microsoftsqlserver&logoColor=white)](https://www.microsoft.com/sql-server)
[![Power BI](https://img.shields.io/badge/Power%20BI-DAX%20%7C%20RLS-F2C811?logo=powerbi&logoColor=black)](https://powerbi.microsoft.com/)
[![Docs](https://img.shields.io/badge/docs-AR%20%2B%20EN-6B7A99)](#-documentation)

---

## 🎯 The question

> **A bank funded $435.8M in 2021. Which loans won't come back — and can we tell before we lend?**

This project follows **38,576 US loans** through a complete analytics pipeline and turns the answer into four concrete lending decisions.

| | |
|---|---|
| **Loans analysed** | 38,576 (Jan – Dec 2021) |
| **Funded / received** | $435,757,075 / $473,070,933 |
| **Default rate** | 13.82% — 1 in every 7 loans |
| **Portfolio at risk** | $65,532,225 |
| **Loss given default** | 43.10% |
| **Tools** | Python · SQL Server · Power BI |

### What makes it different

- **Money-weighted KPIs** — average interest (12.81%) and DTI (13.62%) are weighted by loan amount, not simple row averages.
- **Real risk metrics** — Loss Given Default, Portfolio at Risk, Recovery Rate and Risk Lift, not just counts.
- **Triple verification** — the same totals are reproduced independently in Python, SQL Server and Power BI.

---

## 📑 Contents

| | |
|---|---|
| [Dataset](#-dataset) | Source, size and derived features |
| [1 · Python](#-1--python--cleaning--exploration) | Cleaning, feature engineering, EDA |
| [2 · SQL Server](#-2--sql-server--load-validate-package) | Load, 7 validation checks, views, procedures |
| [3 · Power BI](#-3--power-bi--interactive-risk-report) | Model, DAX, report pages |
| [Interactivity](#-advanced-interactivity) | RLS · drill-through · drill-down · tooltips · parameters |
| [Insights](#-key-insights) | Findings and recommendations |
| [Validation](#-validation--three-tools-one-number) | Cross-tool consistency |
| [Structure](#-repository-structure) | Repository map |
| [Quick start](#-quick-start) | Reproduce the project |
| [Team](#-team--datavision) | Roles and supervisors |
| [Documentation](#-documentation) | Presentation and defense guides |

---

## 📊 Dataset

| Item | Value |
|---|---|
| Records | **38,576 loans** |
| Period | Jan 2021 – Dec 2021 *(data ends 2021-12-12)* |
| Geography | United States (50 states) |
| Columns | 24 source → **39 analytical** (15 engineered) |
| Status mix | Good **83.3%** · Bad **13.8%** · Current **2.9%** |
| Grain | One row per loan (`id` is the primary key) |

**15 engineered features:** `Loan Category` · `Is Bad` · `Is Current` · `Term Months` · `Emp Length Order` · `Sub Grade No` · `Income Band` (+ order) · `DTI Band` (+ order) · `Interest Band` · `State Name` · `Country` · `Net Amount` · `Is Income Outlier`

Full column-by-column reference: **[docs/DATA_DICTIONARY.md](docs/DATA_DICTIONARY.md)**

---

## 🐍 1 · Python — Cleaning & Exploration

Notebook: **[python/loan_data_cleaning.ipynb](python/loan_data_cleaning.ipynb)**

| Step | What we handled |
|---|---|
| Profiling | Shape, dtypes, nulls, duplicates on `id` |
| Text standardization | `term`, `purpose`, `emp_length`, `home_ownership`, `verification_status` |
| Encoding repair | Mojibake job titles (`latin-1`/`cp1252` → UTF-8); missing titles → `Unknown` |
| Derived features | 15 analytical columns (bands, flags, orders, mapped state names) |
| Export | `financial_loan_cleaned.csv` — 39 columns, zero nulls |

Notebook: **[python/loan_data_visualization.ipynb](python/loan_data_visualization.ipynb)** — trend, geography, purpose mix, interest distribution, profitability, and an exported interactive Plotly dashboard (`loan_dashboard.html`).

| Default rate by grade | Funded vs. received by month |
|---|---|
| ![Default rate by grade](screenshots/charts/default_rate_by_grade.png) | ![Monthly funded vs received](screenshots/charts/monthly_funded_vs_received.png) |

| Default rate by purpose |
|---|
| ![Default rate by purpose](screenshots/charts/default_rate_by_purpose.png) |

---

## 🗄️ 2 · SQL Server — Load, Validate, Package

Scripts run in order: [`01_load.sql`](sql/01_load.sql) → [`02_analysis.sql`](sql/02_analysis.sql) → [`03_views.sql`](sql/03_views.sql) → [`04_procs.sql`](sql/04_procs.sql)

### Load & validation — 7 checks

| Check | Result |
|---|---|
| Row count vs. source | ✅ 38,576 |
| NULL scan (16 columns) | ✅ 0 nulls |
| Duplicate `id` scan | ✅ 0 duplicates |
| Funded amount control total | ✅ $435,757,075 |
| Received amount control total | ✅ $473,070,933 |
| Date range | ✅ 2021-01-01 → 2021-12-12 |
| Status distribution | ✅ Good 83.3% / Bad 13.8% / Current 2.9% |

### Analysis layer

- Core KPIs (count, funded, received, weighted interest, weighted DTI)
- Status pivot and MTD for the latest month (`CTE` + `DATEFROMPARTS`)
- State / term / purpose breakdowns with `NULLIF` guards
- Monthly series with `LAG`-based month-over-month change
- MTD vs. PMTD comparison using **chained CTEs**
- Risk & profitability: recovery rate, portfolio at risk, net profit, portfolio return

### Reusable objects

| Type | Objects |
|---|---|
| **Views** | `vw_Daily` · `vw_Weekly` · `vw_Monthly` · `vw_By_State` · `vw_By_Purpose` |
| **Procedures** | `sp_By_State @State` · `sp_By_Purpose @Purpose` · `sp_By_Month @Year, @Month` |

Procedures use **SARGable date ranges** (`>= DATEFROMPARTS(...) AND < DATEADD(MONTH, 1, ...)`) so indexes are still used.

Details and sample results: **[sql/README.md](sql/README.md)**

---

## 📈 3 · Power BI — Interactive Risk Report

Six pages, one narrative: **Home → Summary → Overview → Risk Insights → Details → Tooltip**

| Page | Purpose |
|---|---|
| **Home** | Landing page with navigation to every analytical page and the data-quality line |
| **Summary** | Executive KPIs — funded, received, MTD vs. PMTD, MoM arrows, Good/Bad donuts, status table |
| **Overview** | Trend, geography, term, purpose, employment length, home ownership — all driven by **one metric switcher** |
| **Risk Insights** | Default rate by grade / sub-grade / term, alongside average interest — with a heatmap matrix |
| **Details** | Loan-level table, Good-rate gauge vs. 85% target, profit by purpose, income by grade |
| **TT Loan** | Hidden **report-page tooltip** with six KPIs |

<p align="center">
  <img src="screenshots/01_home.png" width="100%" alt="Home page"/>
</p>
<p align="center">
  <img src="screenshots/03_overview.png" width="49%" alt="Overview page"/>
  <img src="screenshots/05_risk_insights.png" width="49%" alt="Risk Insights page"/>
</p>
<p align="center">
  <img src="screenshots/02_summary.png" width="49%" alt="Summary page"/>
  <img src="screenshots/04_details.png" width="49%" alt="Details page"/>
</p>

Model, DAX and RLS documentation: **[powerbi/README.md](powerbi/README.md)**

---

## 🎛️ Advanced interactivity

| Feature | Implementation |
|---|---|
| **Row-Level Security (RLS)** | 8 roles: California / New York / Texas Only · Grade A–B / C–D / E–G Only · High Income Only · Low DTI Only |
| **Drill-through** | `Details` page is a drill-through target on `State Name` and `grade`, single-select enforced |
| **Drill-down** | `Date Hierarchy` (Year → Quarter → Month → Date) and `Grade Hierarchy` (Grade → Sub Grade) |
| **Report-page tooltip** | `TT Loan` (320×220) with Applications · Funded · Bad Loan % · Avg Interest · Charge-off Rate · LGD — assigned to 8 visuals |
| **Dynamic parameters** | Metric parameter (3 metrics · 6 visuals) · Field parameter (6 dimensions) · What-if `Risk Threshold` 5%–30% |

> **Note on scope:** the metric parameter is wired across the Overview page; the field and what-if parameters are built in the semantic model and ready to be surfaced on any page.

---

## 🔍 Key insights

| # | Finding | Evidence |
|---|---|---|
| 1 | **1 in 7 loans defaults** | 13.82% bad rate · 5,333 loans |
| 2 | **$65.5M is at risk; 43.1% is lost per default** | PAR $65,532,225 · LGD 43.10% · recovery 56.90% |
| 3 | **Grade is the strongest risk signal** | G 31.3% vs. A 5.7% — **5.5×** |
| 4 | **Term doubles the risk** | 60-month **22.3%** vs. 36-month **10.7%** |
| 5 | **Small Business is the riskiest purpose** | **25.6%** — while Debt Consolidation is 53.3% of funded volume at 14.6% |
| 6 | **Lower income, higher default** | under $40K **17.1%** vs. over $100K **10.4%** |
| 7 | **Geographic concentration** | California = **18%** of funded amount |
| 8 | **The portfolio is profitable, but thin** | net **$37.3M**, return **7.67%** excluding current loans |

### Recommendations

1. **Price the risk.** Grades E–G default at 24.8%–31.3%; rates and limits must reflect the grade, not the average.
2. **Be selective on 60-month terms.** Twice the default rate at the same grade — tighter limits or stronger verification.
3. **Monitor lower-income segments.** 17.1% default rate under $40K deserves its own policy band.
4. **Cap geographic concentration.** California first, then New York and Texas.

Full analysis, caveats and methodology: **[docs/INSIGHTS.md](docs/INSIGHTS.md)**

---

## ✅ Validation — three tools, one number

| Metric | Python | SQL Server | Power BI |
|---|---|---|---|
| Loan count | 38,576 | 38,576 | 38,576 |
| Funded amount | $435,757,075 | $435,757,075 | $435,757,075 |
| Amount received | $473,070,933 | $473,070,933 | $473,070,933 |
| Good / Bad rate | 83.3% / 13.8% | 83.3% / 13.8% | 83.3% / 13.8% |
| Weighted interest | 12.81% | 12.81% | 12.81% |
| Weighted DTI | 13.62% | 13.62% | 13.62% |

> Three independent tools producing identical totals is the project's core proof of correctness.

---

## 📁 Repository structure

```
DataVision/
├── assets/                 # README banner and social preview
├── data/
│   ├── raw/                # original dataset (24 columns)
│   └── processed/          # cleaned dataset (39 columns)
├── python/                 # cleaning + visualization notebooks
├── sql/                    # load · analysis · views · procedures
├── powerbi/                # .pbix report, semantic model docs, theme
├── screenshots/            # report pages and generated charts
├── docs/                   # architecture, dictionary, insights, guides
├── README.md               # English
├── README_AR.md            # العربية
├── CITATION.cff
└── LICENSE
```

---

## ▶️ Quick start

```bash
# 1 — Python environment
pip install -r python/requirements.txt

# 2 — Reproduce the pipeline
#     python/loan_data_cleaning.ipynb        → financial_loan_cleaned.csv
#     python/loan_data_visualization.ipynb   → loan_dashboard.html

# 3 — SQL Server (run in order)
#     01_load.sql → 02_analysis.sql → 03_views.sql → 04_procs.sql
#     point BULK INSERT at data/processed/financial_loan_cleaned.csv

# 4 — Power BI
#     open powerbi/Datavision.pbix
#     update the data folder to data/processed, then Refresh
```

**Requirements:** Python 3.10+ · SQL Server 2019+ · Power BI Desktop (latest)

---

## 👥 Team — DataVision

| Member | Role |
|---|---|
| **Mohamed Hany** | Team Leader · SQL Views & Procedures · Power BI Home & Summary |
| **Roqia Elsayed** | SQL Load & Analysis · Power BI Overview |
| **Kenzy Elrahbeny** | Python Data Cleaning |
| **Mariam Makhlouf** | Python Data Visualization |
| **Mostafa Mahmoud** | Power BI Risk Insights & Details |
| **Abdulrahman Mohamed** | Power BI Semantic Model & DAX |

**Supervisors:** Aya Tarek & Ahmed Maher
**Program:** Digital Egypt Pioneers Initiative (DEPI) — Ministry of Communications and Information Technology

---

## 📚 Documentation

| File | Content |
|---|---|
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) | Data flow, design decisions, model and indexing strategy |
| [`docs/DATA_DICTIONARY.md`](docs/DATA_DICTIONARY.md) | All 39 columns with type, range and meaning |
| [`docs/INSIGHTS.md`](docs/INSIGHTS.md) | Deep-dive findings, methodology and caveats |
| [`powerbi/README.md`](powerbi/README.md) | Model, relationships, DAX measures, RLS roles |
| [`sql/README.md`](sql/README.md) | Scripts, validation results, views and procedures |
| [`python/README.md`](python/README.md) | Notebook flow, cleaning steps, engineered features |
| `docs/DataVision_Presentation.pptx` | Final 49-slide graduation presentation |
| `docs/*_AR.pdf` | Arabic discussion guides (Power BI · SQL · Python) |

---

## 🛣️ If we had more time

- Surface the field and what-if parameters on the Risk page as first-class controls.
- Add a forecasting layer (Propensity/PD model) instead of descriptive risk tiers.
- Publish the report to Power BI Service with RLS-driven app audiences.
- Automate the pipeline (parameterised load → scheduled refresh).

---

## 📜 License & acknowledgement

Released under the [MIT License](LICENSE) — free to learn from, with attribution.

Built with the guidance of **Aya Tarek** and **Ahmed Maher** within the **Digital Egypt Pioneers Initiative (DEPI)**.

<p align="center"><i>DataVision Team · 2026</i></p>
