# 🛒 Retail Sales Analytics (R)

[![R](https://img.shields.io/badge/R-4.x-276DC3?logo=r&logoColor=white)](https://www.r-project.org/)
![Parquet](https://img.shields.io/badge/Apache_Arrow-Parquet-E8710A)
![Tests](https://img.shields.io/badge/tests-testthat-4C9A2A)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

## 👋 About

A reproducible **R** workflow on a 1,000-transaction retail sales dataset: a validated ingest to Parquet, exploratory summaries, non-parametric hypothesis tests, a leakage-safe baseline classifier, and a data-contract test.

> [!IMPORTANT]
> **Headline finding:** category, age band and gender show **no statistically significant difference** in order value (all p > 0.77), and a baseline model predicting high-value baskets reaches only **ROC-AUC 0.513**, essentially chance. The honest conclusion is that these three customer attributes carry almost no signal about basket size in this dataset.

```mermaid
mindmap
  root((Retail Sales Analytics))
    Ingest
      CSV to Parquet
      Column renaming
      Age bands
      Formula check
    EDA
      Category summary
      Segment summary
    Tests
      Kruskal-Wallis
      Wilcoxon rank-sum
    Model
      Logistic regression
      Stratified 5-fold CV
      No leakage
    Quality
      testthat data contract
```

---

## 🧭 Pipeline Overview

```mermaid
flowchart LR
    A[(retail_sales_dataset.csv)] --> B[ingest_to_parquet.R]
    B --> C[(retail_sales_clean.parquet)]
    C --> D[eda_and_tests.R]
    C --> E[baseline_auc.R]
    C --> F[test_contract.R]
    D --> G[(category_summary.csv)]
    D --> H[(segment_summary.csv)]
    D --> I[(hypothesis_tests.csv)]
    E --> J[(model_metrics.json)]
    F --> K{{Data contract passes?}}

    style A fill:#fde68a,stroke:#b45309
    style C fill:#bbf7d0,stroke:#15803d
    style G fill:#bbf7d0,stroke:#15803d
    style H fill:#bbf7d0,stroke:#15803d
    style I fill:#bbf7d0,stroke:#15803d
    style J fill:#bbf7d0,stroke:#15803d
```

---

## 🗃️ Dataset

1,000 transactions from **2023-01-01 to 2024-01-01**, 1,000 unique customers, no missing values, 510 female and 490 male, ages 18 to 64, across 3 product categories.

```mermaid
erDiagram
    TRANSACTION {
        int transaction_id
        date tx_date
        string customer_id
        string gender
        int age
        string product_category
        int quantity
        int price_per_unit
        int total_amount
    }
    DERIVED_FEATURES {
        date month
        factor age_band
        bool formula_ok
        int high_value_basket
    }
    TRANSACTION ||--|| DERIVED_FEATURES : "ingest adds"
```

Order value is **heavily right-skewed** (mean $456 vs median $135), which is why the tests below are non-parametric.

---

## 🧹 Ingest (`ingest_to_parquet.R`)

```mermaid
flowchart TD
    A[Read raw CSV] --> B[Rename columns to snake_case]
    B --> C[Parse tx_date as Date]
    C --> D["Derive month (floor to month)"]
    D --> E["Bin age into 18-29, 30-44, 45-64"]
    E --> F["Check quantity x price_per_unit equals total_amount"]
    F --> G{All rows consistent?}
    G -- No --> X[stopifnot aborts the run]
    G -- Yes --> H["Flag high_value_basket<br/>total_amount at or above the 75th percentile"]
    H --> I[(Write Parquet)]
```

---

## 📊 Exploratory Summaries (`eda_and_tests.R`)

```mermaid
xychart-beta
    title "Revenue by product category (USD)"
    x-axis [Electronics, Clothing, Beauty]
    y-axis "Revenue ($)" 0 --> 180000
    bar [156905, 155580, 143515]
```

| Category | Transactions | Revenue | Mean order | Median order | High-value rate |
|---|---:|---:|---:|---:|---:|
| Electronics | 342 | $156,905 | $458.79 | $150 | 26.6% |
| Clothing | 351 | $155,580 | $443.25 | $120 | 24.8% |
| Beauty | 307 | $143,515 | $467.48 | $120 | 28.0% |

| Gender | Age band | Transactions | Revenue | Median order | High-value rate |
|---|---|---:|---:|---:|---:|
| Female | 18-29 | 129 | $63,525 | $150 | 28.7% |
| Female | 30-44 | 157 | $77,210 | $150 | 29.9% |
| Female | 45-64 | 224 | $92,105 | $120 | 24.1% |
| Male | 18-29 | 122 | $59,630 | $150 | 29.5% |
| Male | 30-44 | 151 | $68,210 | $150 | 23.8% |
| Male | 45-64 | 217 | $95,320 | $120 | 24.9% |

---

## 🧪 Hypothesis Tests

```mermaid
flowchart LR
    Q[Does order value differ by...] --> A[Product category]
    Q --> B[Age band]
    Q --> C[Gender]
    A -->|"Kruskal-Wallis<br/>H = 0.055, p = 0.973"| RA[❌ No difference]
    B -->|"Kruskal-Wallis<br/>H = 0.461, p = 0.794"| RB[❌ No difference]
    C -->|"Wilcoxon rank-sum<br/>W = 126,263.5, p = 0.773"| RC[❌ No difference]
```

| Test | Statistic | p-value |
|---|---:|---:|
| Kruskal-Wallis: total amount by product category | 0.0553 | 0.9727 |
| Kruskal-Wallis: total amount by age band | 0.4607 | 0.7943 |
| Wilcoxon rank-sum: total amount by gender | 126,263.5 | 0.7731 |

---

## 🤖 Baseline Model (`baseline_auc.R`)

**Task:** predict a **high-value basket**, defined as an order of **$900 or more** (the 75th percentile; ties at the cutoff make the positive rate 26.4% rather than exactly 25%).

```mermaid
flowchart LR
    subgraph Features
        F1[product_category]
        F2[gender]
        F3[age_band]
        F4[age]
    end
    subgraph Excluded["Excluded to avoid leakage"]
        X1[quantity]
        X2[price_per_unit]
    end
    Features --> M["Logistic regression (glm, binomial)"]
    M --> CV["Stratified 5-fold CV<br/>set.seed(42)"]
    CV --> AUC[Out-of-fold ROC-AUC via pROC]
    AUC --> R[(model_metrics.json)]
    X1 -.-> |"total = quantity x price"| M
    X2 -.-> |"would reveal the target"| M
```

Because `total_amount = quantity × price_per_unit`, including either would let the model reconstruct the target. They are excluded on purpose.

| Metric | Value |
|---|---:|
| Rows | 1,000 |
| Positive rate | 26.4% |
| Threshold | $900 |
| CV folds | 5 |
| Out-of-fold ROC-AUC | **0.5126** |

```mermaid
flowchart LR
    A["AUC 0.5126"] --> B{"Compared with 0.5 (random guessing)"}
    B --> C["Near-chance performance"]
    C --> D["Consistent with the non-significant tests above"]
```

The model result and the hypothesis tests agree: the available demographics and category do not explain basket size.

---

## ✅ Data Contract Test (`test_contract.R`)

```mermaid
flowchart LR
    T[testthat] --> A[Parquet file exists]
    T --> B[Exactly 1,000 rows]
    T --> C[All 10 required columns present]
    T --> D[Zero missing values]
    T --> E["quantity x price equals total_amount"]
    T --> F["high_value_basket is 0 or 1"]
```

---

## 🚀 Run It

```mermaid
flowchart LR
    S1["1. Rscript spark/ingest_to_parquet.R"] --> S2["2. Rscript r/eda_and_tests.R"]
    S2 --> S3["3. Rscript r/baseline_auc.R"]
    S3 --> S4["4. Run the contract test"]
```

Place the raw file at `data/raw/retail_sales_dataset.csv`, then run everything **from the project root**:

```bash
Rscript spark/ingest_to_parquet.R
Rscript r/eda_and_tests.R
Rscript r/baseline_auc.R
Rscript -e 'testthat::test_file("tests/test_contract.R")'
```

Install the dependencies once:

```r
install.packages(c("arrow", "dplyr", "lubridate", "readr", "jsonlite", "pROC", "testthat"))
```

---

## 🗂️ Project Structure

```mermaid
flowchart TD
    root[retail-sales-analytics/]
    root --> d[data/]
    d --> d1[raw/retail_sales_dataset.csv]
    d --> d2[processed/retail_sales_clean.parquet]
    root --> o[outputs/]
    o --> o1[category_summary.csv]
    o --> o2[segment_summary.csv]
    o --> o3[hypothesis_tests.csv]
    o --> o4[model_metrics.json]
    root --> sp[spark/]
    sp --> s1[ingest_to_parquet.R]
    root --> r[r/]
    r --> s2[eda_and_tests.R]
    r --> s3[baseline_auc.R]
    root --> t[tests/test_contract.R]
    root --> gh[.github/workflows/]
    gh --> ci[CI workflow]
    root --> l[LICENSE]
```

---

## ⚠️ Limitations

```mermaid
flowchart TD
    L[Limitations] --> L1["Only 3 categories and 3 demographic fields"]
    L --> L2["price_per_unit takes just 5 distinct values<br/>so it acts like a price tier"]
    L --> L3["About one year of data; Jan 2024 has a single day"]
    L --> L4["One row per customer, so no repeat-purchase behaviour"]
    L --> L5["Logistic baseline only; no tuning"]
```

## 🔭 Next Steps

```mermaid
flowchart LR
    A[Today] --> B[Monthly seasonality analysis]
    B --> C["Add features that carry signal<br/>such as price tier or quantity bands"]
    C --> D[Compare tree-based models]
    D --> E[Publish an interactive dashboard]
```

---

## 📄 License

This project is released under the [MIT License](LICENSE). You are free to use, modify and distribute it, provided the copyright notice is kept.

---

## 👤 Author

**Ashutosh Tembhekar**: Data Analytics Portfolio

[GitHub](https://github.com/AshutoshTembhekar) | [LinkedIn](https://www.linkedin.com/in/ashutoshtembhekar/)