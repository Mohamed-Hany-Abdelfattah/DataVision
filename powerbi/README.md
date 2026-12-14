# Power BI Layer

[DataVision](../README.md) · [Python](../python/README.md) · [SQL Server](../sql/README.md) · **Power BI** · [Docs](../docs/DOCUMENTATION.md)

**`powerbi/Datavision.pbix`** — semantic model + six-page report.

Open with **Power BI Desktop** (latest). On first open, point the data source at
`../data/processed/financial_loan_cleaned.csv` and refresh.

---

## 1 · Pages

| # | Page | What it answers |
|---|---|---|
| 1 | **Home** | Where do I start? Navigation to every page + a one-line data-quality note. |
| 2 | **Summary** | How big is the book, and is it healthy right now? Funded, received, MTD vs. PMTD, MoM arrows, Good/Bad donuts, status table. |
| 3 | **Overview** | Where is the money going? Monthly trend, state map, term, purpose, employment length, home ownership — driven by one metric switcher. |
| 4 | **Risk Insights** | Who defaults? Default rate by grade, sub-grade, term and purpose, against interest rate and a heatmap matrix. |
| 5 | **Details** | Which loans? Loan-level table, Good-rate gauge vs. 85% target, profit by purpose, income by grade. |
| 6 | **TT Loan** *(hidden)* | Report-page tooltip: Applications, Funded, Bad Loan %, Avg Interest Rate, Charge-off Rate, LGD. |

Navigation is handled with buttons and bookmarks, not page-level filters, so the
filter context survives a page change.

---

## 2 · Semantic model

```
                     ┌───────────────────────────────┐
                     │  Calendar                     │
                     │  Date (key) · Year · Quarter  │
                     │  Month · Month Name · Day     │
                     │  Weekday · Date Hierarchy     │
                     └──────────────┬────────────────┘
                                    │ 1
                    Loans.issue_date → Calendar.Date
                                    │ *
                     ┌──────────────▼────────────────┐
                     │  Loans  (fact table)          │
                     │  35 columns                   │
                     │  Grade Hierarchy              │
                     └───────────────────────────────┘

  Disconnected control tables (no relationships):
    Metric (3) · Dimension Parameter (6) · Risk Threshold (5–30)
```

### Tables

| Table | Type | Rows / members | Notes |
|---|---|---|---|
| **Loans** | Fact, imported from CSV | 38,576 | 35 columns; `id` is the key. |
| **Calendar** | Calculated (Power Query `List.Dates`) | 346 days (2021-01-01 → 2021-12-12) | `Date` is the key; `dataCategory: Time`. |
| **`_Measures`** | Measure-only table | 88 measures | Grouped into display folders (92 measures in the model including the `Risk Threshold` what-if helpers). |
| **Metric** | Disconnected DAX table | 3 | Applications · Funded Amount · Amount Received, with a hidden sort column. |
| **Dimension Parameter** | Field parameter | 6 | Purpose · Grade · Home Ownership · Term · State · Income Band. |
| **Risk Threshold** | What-if (`GENERATESERIES(5,30,1)`) | 26 | Feeds `Risk Threshold Value` and `Loans Above DTI Threshold`. |

### Relationship

Exactly **one** physical relationship:

```
Loans[issue_date]  (*)  ──────────  (1)  Calendar[Date]
```

Single-direction, one-to-many, no ambiguity. There is no `Date` table conflict
because the calendar is built only from `issue_date`; other date columns
(`last_payment_date`, `next_payment_date`, …) are left unjoined on purpose to
avoid inactive-relationship confusion.

### Hierarchies

| Hierarchy | Levels | Used on |
|---|---|---|
| `Calendar.Date Hierarchy` | Year → Quarter → Month → Date | Overview trend (drill-down active at Month) |
| `Loans.Grade Hierarchy` | Grade → Sub Grade | Details grade chart |

---

## 3 · Measures by folder

88 measures across the display folders below (92 in the model including the
what-if helpers). Presentation helpers are separated from business
logic so one number is never calculated twice.

### `01 Core KPIs` (5)

`Total Loan Applications` · `Total Funded Amount` · `Total Amount Received` ·
`Avg Interest Rate` · `Avg DTI`

```dax
Avg Interest Rate =
VAR WeightedSum  = SUMX ( Loans, Loans[int_rate] * Loans[loan_amount] )
VAR TotalLoanAmt = SUM ( Loans[loan_amount] )
RETURN DIVIDE ( WeightedSum, TotalLoanAmt )
```

### `02 MTD` (5) and `03 PMTD` (5)

Month-to-date and previous-month-to-date versions of the same five KPIs.
`PMTD` is computed with `DATEADD` over the prior month, using the same
day-of-month cut so the comparison is like-for-like.

### `03 Quality / risk` (4)

`Funded Charge-off Rate` · `Loss Given Default` · `Portfolio at Risk` · `Portfolio at Risk %`

### `04 MoM` (5)

Relative change between MTD and PMTD for each KPI
(`DIVIDE(MTD − PMTD, PMTD)`).

### `05 Card labels` (15)

Text and colour helpers consumed by cards:
`MTD Label …`, `MoM Text …` (arrow + value), `MoM Color …` (green/red/grey).
Keeps conditional formatting out of the visual and inside the model.

### `06 Good vs Bad` (12)

`Good Loan Applications` · `Good Loan %` · `Good Loan Funded Amount` ·
`Good Loan Amount Received` · `Good Loan % Remainder` — mirrored for **Bad**, plus
`Current Loan Applications` · `Current Loan %`.

### `07 Risk` (14)

| Measure | Definition |
|---|---|
| `Charge-off Rate` | Bad applications / all applications |
| `Portfolio Bad Loan %` | Bad funded / total funded |
| `Portfolio at Risk` | `CALCULATE ( SUM ( loan_amount ), Loans[Is Bad] = 1 )` |
| `Portfolio at Risk %` | PAR / total funded |
| `Loss Given Default` | `(bad funded − bad received) / bad funded` |
| `Bad Loan Recovery Rate` | bad received / bad funded |
| `Net Loss on Bad Loans` | bad funded − bad received |
| `Risk Lift` | segment bad rate / portfolio bad rate |
| `Net Profit` | received − funded |
| `Net Profit Excl Current` | received − funded for non-current loans |
| `Portfolio Return` | `DIVIDE ( Net Profit, Total Funded Amount )` |
| `Avg Annual Income` | `AVERAGE ( Loans[annual_income] )` |
| `Heatmap Color` · `Purpose Color` · `Profit Color` · `Status Color` | conditional-format helpers |

### `08 Metric switch & text` (22)

`Selected Metric` · `Selected Metric Label` · `Selected Filters` · `Data As Of` ·
the seven `Overview Title …` strings · `Breakdown Metric` · `Breakdown Tooltip Apps` ·
`Breakdown Tooltip Risk Lift` · `Insight Key Takeaways` · `Insight Term` ·
`Insight Riskiest Purpose` · `Gauge Min` / `Gauge Max` / `Internal Target (85%)` ·
`Label Current Loans` / `Label Current Pct` / `Label Income Outliers`.

```dax
Selected Metric =
SWITCH (
    SELECTEDVALUE ( Metric[Metric], "Applications" ),
    "Applications",    [Total Loan Applications],
    "Funded Amount",   [Total Funded Amount],
    "Amount Received", [Total Amount Received]
)
```

---

## 4 · Row-Level Security — 8 roles

Each role applies a single table filter on `Loans`, `modelPermission: read`.

| Role | Filter |
|---|---|
| `California Only` | `[address_state] == "CA"` |
| `New York Only` | `[address_state] == "NY"` |
| `Texas Only` | `[address_state] == "TX"` |
| `Grade A-B Only` | `[grade] IN {"A","B"}` |
| `Grade C-D Only` | `[grade] IN {"C","D"}` |
| `Grade E-G Only` | `[grade] IN {"E","F","G"}` |
| `High Income Only` | `[annual_income] >= 80000` |
| `Low DTI Only` | `[dti] <= 0.15` |

**Test it:** *Modeling → View as role* → pick a role. Every page filters; because
RLS is on the fact table and the only relationship is to `Calendar`, the date
slicer stays consistent. In the Service, members are assigned to a role and the
same filters apply server-side.

> RLS filters **rows**, not columns. A role never sees other states' or grades'
> loans, but the measure definitions are unchanged — which is what makes the
> comparison fair.

---

## 5 · Interaction features

| Feature | Page / visual | Configuration |
|---|---|---|
| **Drill-through** | `Details` | Targets: `Loans[State Name]`, `Loans[grade]`; `requireSingleSelect = true` for both. Right-click a state or grade → *Drill through → Details*. |
| **Drill-down** | Overview line chart | `Calendar.Date Hierarchy`, currently expanded to **Month**. |
| | Details column chart | `Loans.Grade Hierarchy`, Grade active, Sub Grade available. |
| **Report-page tooltip** | `TT Loan` | Page size 320×220, `visibility: HiddenInViewMode`, 6 KPI cards. Assigned to **all 64 data visuals** across the six pages (slicers can't carry tooltips); chart visuals also expose `Risk Lift` + `Total Loan Applications` in the native tooltip. |
| **Metric switcher** | Overview | Slicer on `Metric[Metric]`, drives `Selected Metric` across 6 visuals and the dynamic page titles. |
| **Field parameter** | Overview | `Dimension Parameter` with 6 fields, sort column included; surfaced as the `BREAK DOWN BY` dropdown driving `Breakdown Metric` on the breakdown chart. |
| **What-if** | Risk Insights | `Risk Threshold` 5–30 (default 15); numeric slicer + `Threshold Impact` readout card (e.g. 15 → 16,155 loans · 41.9% of book). |

> All three parameters are now wired to report controls; the counts above track
> the current model (92 measures).

---

## 6 · Theme

`powerbi/theme/BankLoan_Theme.json` — imported via *View → Themes → Browse*.

| Token | Colour | Use |
|---|---|---|
| Navy | `#0B1F4B` | Backgrounds, headers, primary series |
| Gold | `#C9A227` | Accents, KPI values, highlights |
| Cream | `#F4F1EA` | Page background on light pages |
| Green / Red | `#5FA67E` / `#C9655A` | Good / Bad semantics |

The theme sets fonts (Segoe UI), card defaults, axis and gridline colours, and
consistent number formats, so new visuals inherit the look without manual styling.

---

## 7 · Refresh checklist

1. Open `Datavision.pbix`.
2. *Transform data → Data source settings* → set the CSV path to your local
   `data/processed/financial_loan_cleaned.csv`.
3. *Refresh*. The `Loans` and `Calendar` queries rebuild; measures recalculate.
4. Verify the four cards on **Summary**: 38,576 · $435,757,075 · $473,070,933 ·
   13.82%.
5. `Data As Of` should read **2021-12-12**.

---

<p align="center"><i>DataVision Team · DEPI Graduation Project · 2026</i></p>
