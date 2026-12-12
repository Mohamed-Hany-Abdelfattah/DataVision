![DataVision — Bank Loan Analysis & Credit Risk Intelligence](assets/cover.png)

# Bank Loan Analysis & Credit Risk Intelligence

### An end-to-end data pipeline — from a raw Excel file to an interactive lending-risk dashboard

**DataVision Team** · Graduation Project · Digital Egypt Pioneers Initiative (DEPI)

[![Python](https://img.shields.io/badge/Python-3.12-3776AB?logo=python&logoColor=white)](https://www.python.org/)
[![SQL Server](https://img.shields.io/badge/SQL%20Server-T--SQL-CC2927?logo=microsoftsqlserver&logoColor=white)](https://www.microsoft.com/sql-server)
[![Power BI](https://img.shields.io/badge/Power%20BI-DAX%20%7C%20Model-F2C811?logo=powerbi&logoColor=black)](https://powerbi.microsoft.com/)
[![Rows](https://img.shields.io/badge/records-38%2C576-0B1F4B)](#-dataset)
[![License](https://img.shields.io/badge/use-academic%20project-6B7A99)](#)

![DataVision Home dashboard](screenshots/01_home.png)

---

## 📌 Overview

A bank lends money every day — and every day some of that money never comes back.
This project answers one question that every lending business cares about:

> **Can data tell us which loans will default — before we lend?**

We followed **38,576 loans** through a complete analytics pipeline: cleaning in **Python**, validation and modeling in **SQL Server**, and an interactive risk report in **Power BI** — then turned the findings into concrete lending decisions.

**What makes it different:**

- **Loan-amount-weighted KPIs** instead of naive averages, so every rate reflects real money at risk.
- **Loss Given Default (LGD)** and **Portfolio at Risk (PAR)** — risk metrics, not just counts.
- **One number, three tools** — the same results were reproduced independently in Python, SQL Server, and Power BI.

---

## 📊 Dataset

| Item | Value |
|---|---|
| Records | **38,576 loans** |
| Period | Jan 2021 – Dec 2021 (data ends 2021-12-12) |
| Geography | United States (50 states) |
| Columns | 24 source → **39 analytical** (15 engineered features) |
| Loan statuses | Good 83.3% · Bad 13.8% · Current 2.9% |

Derived features include `Loan Category`, `Is Bad`, `Is Current`, `Term Months`, `Income Band`, `DTI Band`, `Interest Band`, `Sub Grade No`, `State Name`, `Net Amount`, and `Is Income Outlier`.

---

## 🏗️ Architecture

```mermaid
flowchart LR
    A["Raw Excel<br/>24 columns<br/>38,576 rows"] --> B["Python<br/>Cleaning + Feature Engineering"]
    B --> C["Clean CSV<br/>39 columns"]
    C --> D["SQL Server<br/>Load · Validate · Views · Procedures"]
    C --> E["Power BI<br/>Semantic Model · DAX · Report"]
    C --> F["Python Visualization<br/>Plotly dashboard"]
    D --> G["Validated numbers"]
    E --> G
    F --> G
    G --> H["Lending decisions"]
```

---

## 🧰 Tech Stack

| Layer | Tools |
|---|---|
| **Python** | Pandas · NumPy · Matplotlib · Plotly · PyGWalker · openpyxl · Jupyter |
| **SQL** | SQL Server · T-SQL · BULK INSERT · Indexes · Views · Stored Procedures · SSMS |
| **Power BI** | Semantic model · DAX measures · Custom theme · RLS · Drill-through / Drill-down · Report-page tooltips · Field & What-if parameters |

---

## 🐍 1. Python — Cleaning & Exploration

**Data cleaning** (`python/loan_data_cleaning.ipynb`)

- Standardized inconsistent text values (`"1 year"` / `"1 years"`, `term`, `purpose`, `emp_length`).
- Repaired **mojibake** job titles (latin-1/cp1252 → UTF-8) and mapped missing titles to `Unknown`.
- Scanned for NULLs and duplicate IDs; produced a clean, analysis-ready dataset.
- Engineered **15 new columns** used across SQL and Power BI.

**Exploratory visualization** (`python/loan_data_visualization.ipynb`)

- Monthly funded vs. received trend, state-level choropleth, top-10 states by funded amount.
- Loan purpose mix, interest-rate distribution by grade (box plot), profitability by loan status.
- Exported a standalone interactive dashboard: `python/loan_dashboard.html`.

| Monthly trend | Geographic concentration |
|---|---|
| Funding grew **+116%** (Jan $25M → Dec $54M) | California alone = **18%** of the portfolio |

---

## 🗄️ 2. SQL Server — Load, Validate, Package

**Scripts:** `sql/01_load.sql` → `02_analysis.sql` → `03_views.sql` → `04_procs.sql`

**Load & validation (7 checks)**
- 38,576 rows loaded — **zero NULLs**, **zero duplicates** on `id`.
- Control totals matched the source and Power BI exactly: **$435,757,075** funded, **$473,070,933** received.
- Date range verified: `2021-01-01` → `2021-12-12`.
- Four covering indexes for report performance.

**Analysis layer**
- Core KPIs, status pivot, state / term / purpose breakdowns, monthly time series.
- Month-over-month comparison using chained CTEs and `LAG` (MTD vs. PMTD).
- Risk & profitability metrics: recovery rate, portfolio at risk, net profit, portfolio return.

**Reusable objects**
- 5 views: Daily · Weekly · Monthly · By State · By Purpose.
- 3 stored procedures with parameters: `sp_By_State`, `sp_By_Purpose`, `sp_By_Month` — using SARGable date ranges so indexes are still used.

---

## 📈 3. Power BI — Interactive Risk Report

Six pages, one narrative: **Home → Summary → Overview → Risk Insights → Details → Tooltip**.

| Page | Purpose |
|---|---|
| **Home** | Landing page with navigation to every analytical page |
| **Summary** | Executive KPIs: funded, received, MTD vs. PMTD, Good vs. Bad donuts, status table |
| **Overview** | Trend, geography, term, purpose, employment length, home ownership — driven by one metric switcher |
| **Risk Insights** | Default rate by grade, sub-grade and term, side-by-side with average interest rate |
| **Details** | Loan-level record table, Good-rate gauge vs. 85% target, profit by purpose, income by grade |
| **TT Loan** | Hidden **report-page tooltip** with 6 KPIs |

<p align="center">
  <img src="screenshots/03_overview.png" width="49%" alt="Overview page"/>
  <img src="screenshots/05_risk_insights.png" width="49%" alt="Risk Insights page"/>
</p>
<p align="center">
  <img src="screenshots/02_summary.png" width="49%" alt="Summary page"/>
  <img src="screenshots/04_details.png" width="49%" alt="Details page"/>
</p>

### Advanced interactivity implemented

| Feature | Implementation |
|---|---|
| **Row-Level Security (RLS)** | 8 roles in the semantic model — California / New York / Texas Only, Grade A–B / C–D / E–G Only, High Income Only, Low DTI Only |
| **Drill-through** | `Details` page configured as a drill-through target on `State Name` and `grade`, single-select enforced |
| **Drill-down** | `Calendar.Date Hierarchy` (Year → Quarter → Month → Date) and `Loans.Grade Hierarchy` (Grade → Sub Grade) |
| **Report-page tooltip** | `TT Loan` page (320×220) with Applications, Funded, Bad Loan %, Avg Interest Rate, Charge-off Rate, LGD — assigned to 8 visuals |
| **Dynamic parameters** | Metric parameter driving 6 visuals on Overview; Field parameter across 6 dimensions; What-if `Risk Threshold` (5%–30%) feeding `Loans Above DTI Threshold` |

---

## 🔍 Key Insights

| # | Finding | Evidence |
|---|---|---|
| 1 | **1 in 7 loans defaults** | 13.8% bad rate (5,333 loans) |
| 2 | **$65.5M is at risk**, 43.1% lost per default | PAR $65,532,225 · LGD 43.10% |
| 3 | **Grade is the strongest risk signal** | G = 31.3% default vs. A = 5.7% (≈5.5×) |
| 4 | **Term doubles the risk** | 60-month 22.3% vs. 36-month 10.7% |
| 5 | **Small Business is the riskiest purpose** | 25.6% default — while Debt Consolidation is 53.3% of volume |
| 6 | **Low income, high risk** | Under $40K = 17.1% vs. over $100K = 10.4% |
| 7 | **Geographic concentration** | California = 18% of funded amount |
| 8 | **The portfolio is profitable — but thin** | Net $37.3M, 7.67% return excluding current loans |

### Recommendations

1. **Price the risk** — Grades E–G default at 24.8%–31.3%; rates and limits must reflect it.
2. **Be selective on 60-month terms** — twice the default rate at the same grade.
3. **Monitor lower-income segments** — default rate 17.1% under $40K.
4. **Cap geographic concentration** — California, then New York and Texas.

---

## ✅ Validation — three tools, one number

| Metric | Python | SQL Server | Power BI |
|---|---|---|---|
| Loan count | 38,576 | 38,576 | 38,576 |
| Funded amount | $435.8M | $435.8M | $435.8M |
| Amount received | $473.1M | $473.1M | $473.1M |
| Good / Bad rate | 83.3% / 13.8% | 83.3% / 13.8% | 83.3% / 13.8% |

> Consistency across three independent tools is the project's core proof of correctness.

---

## 📁 Repository Structure

```
DataVision/
├── data/
│   ├── raw/            # original dataset (38,576 loans, 24 columns)
│   └── processed/      # cleaned dataset (39 columns)
├── python/
│   ├── loan_data_cleaning.ipynb        # cleaning + feature engineering
│   ├── loan_data_visualization.ipynb   # EDA + Plotly dashboard
│   ├── loan_dashboard.html             # exported interactive dashboard
│   └── requirements.txt
├── sql/
│   ├── 01_load.sql        # database, table, BULK INSERT, indexes
│   ├── 02_analysis.sql    # KPIs, breakdowns, MTD/PMTD, risk metrics
│   ├── 03_views.sql       # daily / weekly / monthly / by state / by purpose
│   └── 04_procs.sql       # parameterized stored procedures
├── powerbi/
│   ├── Datavision.pbix    # report + semantic model
│   └── theme/             # custom BankLoan theme
├── screenshots/           # report pages
└── docs/                  # presentation + discussion guides (Arabic)
```

---

## ▶️ Getting Started

```bash
# 1. Python environment
pip install -r python/requirements.txt

# 2. Run the notebooks in order
#    python/loan_data_cleaning.ipynb      → produces financial_loan_cleaned.csv
#    python/loan_data_visualization.ipynb → produces loan_dashboard.html

# 3. SQL Server
#    Run the scripts in order: 01_load.sql → 02_analysis.sql → 03_views.sql → 04_procs.sql
#    Update the file path inside 01_load.sql to point to data/processed/financial_loan_cleaned.csv

# 4. Power BI
#    Open powerbi/Datavision.pbix
#    If prompted, update the data source folder to your local data/processed path, then Refresh.
```

**Requirements:** Python 3.10+ · SQL Server 2019+ · Power BI Desktop (latest).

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
| `docs/DataVision_Presentation.pptx` | Final 49-slide graduation presentation |
| `docs/DataVision_Presentation_Explained_AR.pdf` | Slide-by-slide explanation + technical glossary (Arabic) |
| `docs/PowerBI_Pages_Discussion_Guide_AR.pdf` / `_EN.pdf` | Per-page dashboard defense guide |
| `docs/SQL_Discussion_Guide_AR.pdf` | 36 SQL Q&A for the defense |
| `docs/Python_Discussion_Guide_AR.pdf` | 25 Python Q&A for the defense |
| `docs/DataVision_Discussion_Notes_AR.pdf` | Project discussion notes |

---

## 📝 نبذة بالعربية

مشروع تحليل مخاطر الائتمان على **38,576 قرضاً** بنكياً. مرّت البيانات عبر ثلاث مراحل: تنظيف وهندسة خصائص بـ **Python**، ثم تحميل وتحقق ونمذجة بـ **SQL Server**، ثم تقرير تفاعلي بـ **Power BI** يعتمد على مقاييس موزونة بمبلغ القرض و**Loss Given Default**.

أهم النتائج: **13.8%** نسبة تعثر، **65.5 مليون دولار** معرضة للخطر، درجة **G** تتعثر بنسبة **31.3%** مقابل **5.7%** لدرجة **A**، وقروض **60 شهراً** أخطر بمرتين من **36 شهراً**. وتم التحقق من نفس الأرقام في الأدوات الثلاث.

---

<p align="center"><i>Built by DataVision Team — DEPI Graduation Project 2026</i></p>
