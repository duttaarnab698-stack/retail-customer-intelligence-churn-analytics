# Dashboard presentation

All three captures come from Power BI Desktop. The private presentation copy retains the midnight canvas, emerald and purple accents, horizontal navigation and KPI cards. The public repository distributes screenshots and the [dark theme](retail_dark_premium_theme.json). The original PBIX embeds individual purchases and scores and stays private.

| Page | What to look for |
| --- | --- |
| [Sales Overview](../reports/screenshots/sales_overview.png) | Revenue trends, order counts and the leading merchandise and markets |
| [Customer Intelligence](../reports/screenshots/customer_intelligence.png) | Repeat buyers, observed value and customer segments |
| [Churn & Retention](../reports/screenshots/churn_retention.png) | Historical inactivity and aggregate model risk on the held-out cohort |

The retention table groups the 676 test customers by risk tier. Low Risk contains 187 (27.66%), Medium Risk 487 (72.04%), and High Risk 2 (0.30%). To reproduce it using public inputs, import the [aggregate risk CSV](../reports/sql_results/q18_held_out_risk.csv) in Desktop, add a table visual with its three columns, and display the existing percentages as numbers with two decimals and a percent suffix. The values are already on a 0–100 scale. Apply the supplied JSON under **View → Themes → Browse for themes**.
