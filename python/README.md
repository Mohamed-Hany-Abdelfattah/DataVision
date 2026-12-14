# Python Layer

[DataVision](../README.md) · **Python** · [SQL Server](../sql/README.md) · [Power BI](../powerbi/README.md) · [Docs](../docs/DOCUMENTATION.md)

Two notebooks: one cleans and engineers, one explores and exports a standalone
dashboard. Everything runs locally with the files in this folder.

```bash
pip install -r python/requirements.txt
```

**Requires:** Python 3.10+ (tested on 3.12) · pandas · NumPy · matplotlib ·
plotly · pygwalker · openpyxl · Jupyter.

---

## 1 · Notebook flow

```
data/raw/financial_loan_data.xlsx      (Excel · 38,576 × 24)
        │
        │  loan_data_cleaning.ipynb
        ▼
data/processed/financial_loan_cleaned.csv   (38,576 × 39)
        │
        ├── loan_data_visualization.ipynb ──► loan_dashboard.html
        │                                 └─► PNG charts
        └── consumed by SQL Server and Power BI
```

Run them in this order — the visualization notebook expects the cleaned CSV.

---

## 2 · `loan_data_cleaning.ipynb`

12 cells: profile → clean → engineer → export.

| Step | What happens | Why |
|---|---|---|
| **Profile** | Shape, dtypes, `isna().sum()`, `duplicated('id')` | Establish that the source is 38,576 × 24 with no nulls/duplicates before changing anything |
| **Read** | `financial_loan_data.xlsx` via `openpyxl` | Excel is the source of record |
| **Text standardisation** | `term`, `purpose`, `emp_length`, `home_ownership`, `verification_status` | One spelling per category so `GROUP BY` never splits a value |
| **Encoding repair** | `emp_title`: `latin-1`/`cp1252` → UTF-8; failed values → `Unknown` (1,438) | Excel exported mojibake (`Ã©`); titles are reference text, so a safe fallback is acceptable |
| **Type work** | dates kept as ISO strings; rates kept as fractions | SQL Server and Power BI parse the same strings; each tool formats percentages itself |
| **Feature engineering** | 15 new columns (below) | Needed by both SQL and Power BI — computed once |
| **Verify** | nulls, duplicates, ranges, status counts | Fail loudly here rather than downstream |
| **Export** | `financial_loan_cleaned.csv` | Single input for every other tool |

### The 15 engineered columns

| Group | Columns |
|---|---|
| Status | `Loan Category`, `Is Bad`, `Is Current` |
| Numeric | `Term Months`, `Emp Length Order`, `Sub Grade No`, `Net Amount` |
| Bands | `Income Band` + `Income Band Order`, `DTI Band` + `DTI Band Order`, `Interest Band` |
| Geography | `State Name`, `Country` |
| Quality | `Is Income Outlier` (`annual_income > 300,000`) |

Full definitions: [`../docs/DOCUMENTATION.md`](../docs/DOCUMENTATION.md#5--engineered-features-15).

> **No rows are dropped and nothing is imputed.** The clean-up is about
> consistency and derived features, not repair of missing data — there was none.

---

## 3 · `loan_data_visualization.ipynb`

18 cells of exploratory charts, ending with an exported interactive dashboard.

| Analysis | Chart |
|---|---|
| Monthly funded vs. received | dual line + area |
| Geography | choropleth map by state |
| Top-10 states by funded amount | horizontal bar |
| Loan purpose mix | bar / donut |
| Interest rate by grade | box plot |
| Profitability by loan status | bar |
| … | interactive PyGWalker exploration |

Outputs:

- **`loan_dashboard.html`** — standalone Plotly dashboard (open in any browser, no
  server needed)
- **PNG figure exports** written locally by the notebook (not part of the repository)

The notebook also opens the HTML automatically with `webbrowser`, so running the
last cells on a laptop pops the dashboard up.

---

## 4 · Key results reproduced in Python

These are the values the other layers must match:

| Metric | Value |
|---|---|
| Rows | 38,576 |
| Funded | $435,757,075 |
| Received | $473,070,933 |
| Net | $37,313,858 |
| Bad loans | 5,333 (13.82%) |
| Portfolio at Risk | $65,532,225 |
| Loss Given Default | 43.10% |
| Weighted interest | 12.81% |
| Weighted DTI | 13.62% |

```python
import pandas as pd
df = pd.read_csv("data/processed/financial_loan_cleaned.csv", low_memory=False)

print(len(df))                                            # 38576
print(df.loan_amount.sum())                               # 435757075
print(df.total_payment.sum())                             # 473070933
print(round(df["Is Bad"].mean() * 100, 2))                # 13.82
print((df.int_rate * df.loan_amount).sum()
      / df.loan_amount.sum() * 100)                       # 12.81
```

---

## 5 · Notes

- **Memory.** The cleaned CSV is ~10 MB; load with `low_memory=False` to avoid
  mixed-type warnings on the text columns.
- **Plotly output size.** `loan_dashboard.html` is ~6 MB because it embeds the
  data and the JS bundle. It is self-contained by design.
- **PyGWalker** needs a notebook/Jupyter environment; it is not used in the
  exported HTML.
- **Reproducibility.** No random sampling and no model training, so results are
  deterministic across runs.

---

<p align="center"><i>DataVision Team · DEPI Graduation Project · 2026</i></p>
