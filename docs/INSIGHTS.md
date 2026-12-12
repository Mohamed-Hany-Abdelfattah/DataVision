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
