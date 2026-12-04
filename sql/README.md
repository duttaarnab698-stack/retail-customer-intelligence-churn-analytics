# MySQL analysis

Use MySQL 8 and MySQL Workbench in a private working copy after executing notebooks 01–09. Select the local server in Workbench, open [01_database_setup.sql](01_database_setup.sql), and execute the script. It creates the retail_customer_intelligence schema, one transaction table and five customer-level tables. Transactions use a generated row key; customer-level tables use customer ID as their primary key.

From the repository root in PowerShell, load the locally regenerated CSVs:

```powershell
.\.venv\Scripts\python.exe sql/02_import_data.py
```

Enter your username and password at the local prompts. The connection defaults to localhost and port 3306. Use --host and --port to change them. Refresh **Schemas** in Workbench and run [03_data_validation.sql](03_data_validation.sql). Expect 400,916 transaction rows, 19,213 distinct orders, 4,312 buyers and £8,798,233.74 gross sales.

Open [04_business_analysis.sql](04_business_analysis.sql), execute the USE statement and run each question with Ctrl+Enter. Q01–Q10 cover sales, order values and rankings; Q11–Q15 cover repeat buyers, markets and RFM; Q16–Q20 cover inactivity, held-out risk, value segments and monthly growth. The queries demonstrate distinct counts, aggregates, customer-grain joins, CTEs and LAG.

For a full local export, run `.\.venv\Scripts\python.exe sql/05_export_sql_results.py` in the private working copy. This writes private outputs, including the Q09 customer ranking. The public selection omits Q09 and the full country breakdowns Q10 and Q13, which contain small markets with as few as one order. [Public aggregate exports](../reports/sql_results/)
