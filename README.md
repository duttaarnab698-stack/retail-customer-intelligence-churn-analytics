# Retail Customer Intelligence & Churn Analytics

**Which customers drive sales, who returns, and where could a retention test make a difference?** This portfolio follows a UK retailer from transaction cleaning and MySQL analysis to customer segmentation, churn evaluation and a three-page Power BI dashboard.

![Sales Overview showing monthly sales, order volume and leading products and markets](reports/screenshots/sales_overview.png)

| Customer Intelligence | Churn & Retention |
| --- | --- |
| ![Customer Intelligence with repeat purchase and segment summaries](reports/screenshots/customer_intelligence.png) | ![Churn and Retention with historical inactivity and aggregate held-out risk](reports/screenshots/churn_retention.png) |

[Dashboard guide](powerbi/README.md) · [Business recommendations](reports/business_recommendations.md) · [SQL questions](sql/04_business_analysis.sql)

## Business results

| Metric | Observed result |
| --- | ---: |
| Gross positive sales | £8,798,233.74 |
| Identified customers | 4,312 |
| Distinct orders | 19,213 |
| Average order value | £457.93 |
| Units sold | 5,519,578 |
| Merchandise products | 4,008 |
| Repeat buyers | 2,893 (67.09%) |
| Historically inactive buyers | 1,435 (33.28%) |
| High-value buyers | 863 (73.55% of gross sales) |

Revenue sums positive quantity × unit price before returns. Average order value divides gross sales by distinct invoices. Merchandise rankings exclude nine service, adjustment and test codes. [Sales KPIs](data/processed/business_kpi_summary.csv) · [Customer value](data/processed/customer_value_summary.csv) · [Historical inactivity](reports/sql_results/q16_historical_churn.csv)

## From invoices to decisions

```mermaid
flowchart LR
    A[Clean invoices] --> B[Customer features]
    B --> C[RFM and historical value]
    B --> D[Churn evaluation]
    B --> E[K-Means segments]
    C --> F[SQL and Power BI]
    D --> F
    E --> F
    F --> G[Retention tests]
```

| Analysis | Approach and finding |
| --- | --- |
| Sales and markets | November 2010 was the highest complete month at £1.17m. UK sales contributed 83.90%. [Monthly results](data/processed/monthly_sales_summary.csv) |
| Repeat buying | Buyers with two or more invoices accounted for 94.36% of gross sales. [Repeat customer summary](data/processed/repeat_customer_summary.csv) |
| RFM and historical value | Ranked recency, frequency and spend define six rule-based segments. Historical value sums observed spend. The top value band averaged £616.42 per order. [RFM distribution](reports/sql_results/q14_rfm_distribution.csv) |
| K-Means | Four groups on standardized RFM features gave a silhouette score of 0.6108. Recent regulars were the largest group at 3,204. [Cluster summary](data/processed/kmeans_cluster_summary.csv) |
| SQL | Twenty MySQL 8 questions cover sales, purchasing, segmentation and churn using aggregates, joins, CTEs and window functions. The public selection contains 17 aggregate exports. [SQL guide](sql/README.md) |

![Monthly gross sales with partial December identified](reports/charts/eda_monthly_revenue.png)

## Churn model evaluation

Both models used seven historical features and the same stratified split of 2,701 training and 676 test customers. The target was no purchase in the following 90 days. Historical inactivity on the dashboard separately measures at least 90 days since the last observed purchase.

| Model | Accuracy | Precision | Recall | F1 | ROC-AUC |
| --- | ---: | ---: | ---: | ---: | ---: |
| Logistic Regression | 0.6672 | 0.6062 | 0.6167 | 0.6114 | 0.7301 |
| Random Forest | 0.6701 | 0.6096 | 0.6202 | 0.6149 | 0.7248 |

Random Forest found one more churner among equally sized sets of flags; Logistic Regression ranked risk slightly better. The public dashboard displays only tier totals for the historical test set. Calibration and performance on a later period remain untested. [Model evaluation](data/processed/model_comparison.csv) · [Aggregate risk tiers](reports/sql_results/q18_held_out_risk.csv) · [Limitations](reports/project_limitations.md)

## Reproduce the analysis locally

The public repository includes Python code in nine output-cleared Jupyter notebooks, MySQL scripts, aggregate tables and charts, and a Power BI theme. Customer-level datasets, fitted model binaries and the original embedded PBIX are intentionally excluded. Running the notebooks or database export locally can regenerate individual records. Keep those outputs in a private working copy.

1. Download and extract the Online Retail II workbook into `data/raw/online_retail_II.xlsx`. The notebooks read the first worksheet. [UCI dataset download](https://archive.ics.uci.edu/dataset/502/online+retail+ii)
2. From the private working copy's root in Windows PowerShell, create the environment and output folders:

   ```powershell
   py -3.14 -m venv .venv
   .\.venv\Scripts\python.exe -m pip install -r requirements.txt
   New-Item -ItemType Directory -Force data/raw, data/processed, models, reports/charts
   ```
3. In VS Code with the Jupyter extension, select the environment as the kernel and run notebooks 01–09 in order, using `notebooks/` as the working directory. pandas, NumPy, Matplotlib and Seaborn support preparation and exploration; scikit-learn and joblib handle modeling. [Notebooks](notebooks/)
4. Follow the MySQL Workbench setup, validation and export instructions. For dashboard presentation, use the saved screenshots and dark theme. [Database instructions](sql/README.md) · [Power BI presentation](powerbi/README.md)

## Dataset attribution

Daqing Chen (2012), *Online Retail II*, UCI Machine Learning Repository. The public aggregates derive from the first worksheet, covering 1 December 2009 through 9 December 2010. Adaptations include cleaning, aggregation, segmentation, modeling and visualization. The source dataset is licensed under CC BY 4.0. [Dataset DOI](https://doi.org/10.24432/C5CG6D) · [License](https://creativecommons.org/licenses/by/4.0/)
