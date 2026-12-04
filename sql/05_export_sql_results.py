"""Export the project's twenty MySQL queries and write their business findings."""
import argparse
from decimal import Decimal
from getpass import getpass
from pathlib import Path
import re
import sys
from tempfile import TemporaryDirectory

import mysql.connector
import pandas as pd


ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data" / "processed"
REPORTS = ROOT / "reports"
DATABASE = "retail_customer_intelligence"
NAMES = (
    "gross_revenue unique_customers distinct_orders overall_aov monthly_revenue "
    "monthly_orders top_products top_countries top_customers country_aov "
    "repeat_vs_one_time repeat_rate country_revenue_share rfm_distribution "
    "rfm_revenue_share historical_churn historical_churn_by_rfm held_out_risk "
    "customer_value_revenue_share monthly_revenue_growth"
).split()


def load_queries():
    text = (ROOT / "sql/04_business_analysis.sql").read_text(encoding="utf-8")
    parts = re.split(r"^-- Q(\d{2})\. [^\n]+$", text, flags=re.M)
    if parts[1::2] != [f"{i:02}" for i in range(1, 21)]:
        raise ValueError("Expected the numbered questions Q01 through Q20 in order.")
    queries = {}
    for number, block in zip(parts[1::2], parts[2::2]):
        sql = re.sub(r"^--[^\n]*", "", block, flags=re.M).strip().removesuffix(";")
        if not sql.startswith(("SELECT ", "WITH ")) or ";" in sql:
            raise ValueError(f"Q{number}: expected one read-only query.")
        queries[int(number)] = sql
    return queries


def reconcile(results, transaction_rows):
    kpi = pd.read_csv(DATA / "business_kpi_summary.csv").iloc[0]
    buyers = pd.read_csv(DATA / "repeat_customer_summary.csv").set_index("customer_type")
    predictions = pd.read_csv(DATA / "customer_churn_predictions.csv")
    python_rows = sum(len(chunk) for chunk in pd.read_csv(
        DATA / "cleaned_retail_data.csv", usecols=["Invoice"], chunksize=100_000))
    sql_buyers = results[11].set_index("buyer_type")["customers"]
    # Compare the database, the existing Python outputs and the agreed project baseline.
    checks = [
        ("Transaction rows", transaction_rows, python_rows, 400916),
        ("Customers", results[2].iat[0, 0], kpi.total_customers, 4312),
        ("Orders", results[3].iat[0, 0], kpi.total_orders, 19213),
        ("Gross sales GBP", results[1].iat[0, 0], round(kpi.gross_revenue_gbp, 2), 8798233.74),
        ("AOV GBP", results[4].iat[0, 0], round(kpi.average_order_value_gbp, 2), 457.93),
        ("Repeat buyers", sql_buyers["Repeat"], buyers.loc["Repeat", "customer_count"], 2893),
        ("One-time buyers", sql_buyers["One-time"], buyers.loc["One-time", "customer_count"], 1419),
        ("Repeat rate %", results[12].iloc[0].repeat_customer_pct,
         round(buyers.loc["Repeat", "customer_percentage"], 2), 67.09),
        ("Held-out customers", results[18].held_out_customers.sum(),
         predictions["Customer ID"].nunique(), 676),
    ]
    failures = []
    for label, actual, python, expected in checks:
        print(f"{label}: MySQL={actual}, Python={python}, expected={expected}")
        if len({Decimal(str(v)) for v in (actual, python, expected)}) != 1:
            failures.append(label)
    if failures:
        raise ValueError("Reconciliation failed for " + ", ".join(failures))


def write_insights(results, path):
    monthly = results[20]
    complete = monthly[monthly.month_coverage == "Complete"]
    peak = complete.sort_values("gross_revenue_gbp", ascending=False).iloc[0]
    repeat = results[12].iloc[0]
    product = results[7].iloc[0]
    market = results[13].iloc[0]
    segment = results[15].iloc[0]
    churn = results[16].iloc[0]
    risk = results[18].set_index("risk_level")
    path.write_text(f"""# Retail sales, customers and retention

These findings use the twenty MySQL results in [sql_results](sql_results/). Sales are gross positive sales in GBP before returns.

1. **Sales peak (Q05, Q20).** {peak.sales_month} led complete months with GBP {peak.gross_revenue_gbp:,.2f}. December 2010 covers only 1–9 December. Review stock availability ahead of the observed peak and use another year to check whether it recurs.
2. **Repeat purchasing (Q11, Q12).** {repeat.repeat_customers:,} customers placed multiple orders, or {repeat.repeat_customer_pct:.2f}% of buyers. Test a second-order reminder for one-time buyers and measure purchases over an equal follow-up period.
3. **Merchandise (Q07).** {product.product_name.strip()} led merchandise sales at GBP {product.gross_revenue_gbp:,.2f}. Check availability and replenishment lead times before promoting this item.
4. **Market concentration (Q08, Q13).** {market.country} generated {market.revenue_pct:.2f}% of gross sales. Prioritize delivery reliability there and review the next-largest markets before expanding delivery coverage.
5. **Customer segmentation (Q15).** The {segment.segment} RFM segment contributed GBP {segment.gross_revenue_gbp:,.2f}, or {segment.revenue_pct:.2f}% of sales. Test a retention offer for this segment and track repeat orders against a comparison group.
6. **Historical inactivity and predicted risk (Q16, Q18).** At the historical snapshot, {churn.churned_customers:,} of {churn.customers:,} customers ({churn.historical_churn_pct:.2f}%) had been inactive for at least 90 days. Separately, the model classified {risk.loc['High Risk', 'held_out_customers']} of {risk.held_out_customers.sum():,} historical test customers as high risk of making no purchase in the following 90 days. Review past reactivation rates and validate model scores on a later period before using them to prioritize outreach.
""", encoding="utf-8")


def export(connection, queries):
    connection.start_transaction(isolation_level="REPEATABLE READ", readonly=True)
    results = {}
    with connection.cursor() as cursor:
        cursor.execute("SELECT COUNT(*) FROM retail_transactions")
        rows = cursor.fetchone()[0]
        for number, sql in queries.items():
            try:
                cursor.execute(sql)
                frame = pd.DataFrame(cursor.fetchall(), columns=cursor.column_names)
            except mysql.connector.Error as error:
                raise ValueError(f"Q{number:02} failed: {error}") from error
            if frame.empty:
                raise ValueError(f"Q{number:02} returned no rows.")
            results[number] = frame
            print(f"Q{number:02}: {len(frame)} rows")
    connection.rollback()  # Release the read-only snapshot.
    reconcile(results, rows)

    directory = REPORTS / "sql_results"
    directory.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=REPORTS) as temp:
        stage = Path(temp)
        files = []
        for number, frame in results.items():
            file = stage / f"q{number:02}_{NAMES[number - 1]}.csv"
            frame.to_csv(file, index=False)
            # Compare every header and value, preserving codes, decimals and SQL NULLs.
            saved = pd.read_csv(file, dtype=str, keep_default_na=False)
            expected = frame.fillna("").astype(str)
            if saved.columns.tolist() != expected.columns.tolist() or saved.values.tolist() != expected.values.tolist():
                raise ValueError(f"CSV verification failed for {file.name}")
            files.append(file)
        report = stage / "sql_business_insights.md"
        write_insights(results, report)
        for file in files:
            file.replace(directory / file.name)
        report.replace(REPORTS / report.name)
    print(f"Verified and saved {len(files)} CSVs in {directory} and reports/sql_business_insights.md")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--host", default="localhost")
    parser.add_argument("--port", default=3306, type=int)
    args = parser.parse_args()
    queries = load_queries()
    if not sys.stdin.isatty():
        parser.exit(1, "Run the exporter in an interactive terminal for the password prompt.\n")
    username = input("MySQL username: ").strip()
    with mysql.connector.connect(host=args.host, port=args.port, database=DATABASE,
                                 user=username, password=getpass("MySQL password: "),
                                 connection_timeout=10) as connection:
        export(connection, queries)


if __name__ == "__main__":
    try:
        main()
    except (mysql.connector.Error, ValueError, OSError, KeyError) as error:
        sys.exit(f"Export stopped: {error}")
