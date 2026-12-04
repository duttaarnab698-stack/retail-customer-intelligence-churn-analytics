"""Load the six existing project CSVs into empty MySQL tables."""
import argparse
from decimal import Decimal
from getpass import getpass
from pathlib import Path
import sys

import mysql.connector
import pandas as pd


DATABASE = "retail_customer_intelligence"
DATA = Path(__file__).resolve().parents[1] / "data" / "processed"
BATCH_SIZE = 1000

# Each source column corresponds to the target column in the same position.
SOURCES = {
    "retail_transactions": (
        "cleaned_retail_data.csv",
        "Invoice|StockCode|Description|Quantity|InvoiceDate|Price|Customer ID|Country".split("|"),
        "invoice_no stock_code description quantity invoice_date price customer_id country".split(),
    ),
    "rfm_customer_segments": (
        "rfm_customer_segments.csv",
        "Customer ID|Recency|Frequency|Monetary|R_rank|F_rank|M_rank|R_Score|F_Score|M_Score|RFM_Score|RFM_Total|Customer_Segment".split("|"),
        "customer_id recency frequency monetary r_rank f_rank m_rank r_score f_score m_score rfm_score rfm_total customer_segment".split(),
    ),
    "customer_churn": (
        "customer_churn_data.csv",
        "Customer ID|LastPurchase|TotalOrders|TotalRevenue|DaysInactive|Churn_Status".split("|"),
        "customer_id last_purchase total_orders total_revenue days_inactive churn_status".split(),
    ),
    "customer_churn_predictions": (
        "customer_churn_predictions.csv",
        "Customer ID|Recency|Frequency|Monetary|Actual Churn|Predicted Churn|Churn Probability|Risk Level".split("|"),
        "customer_id recency frequency monetary actual_churn predicted_churn churn_probability risk_level".split(),
    ),
    "kmeans_customer_segments": (
        "kmeans_customer_segments.csv",
        "Customer ID|Recency|Frequency|Monetary|Cluster|Segment".split("|"),
        "customer_id recency frequency monetary cluster_id segment".split(),
    ),
    "customer_clv_aov": (
        "customer_clv_aov.csv",
        "customer_id|total_revenue_gbp|total_orders|total_quantity|first_purchase_date|last_purchase_date|customer_tenure_days|average_order_value_gbp|historical_customer_value_gbp|customer_value_segment|customer_type".split("|"),
        "customer_id total_revenue_gbp total_orders total_quantity first_purchase_date last_purchase_date customer_tenure_days average_order_value_gbp historical_customer_value_gbp customer_value_segment customer_type".split(),
    ),
}


def prepare_batch(frame, source_columns, target_columns):
    if frame.columns.tolist() != source_columns:
        raise ValueError(f"Unexpected CSV header: {frame.columns.tolist()}")
    frame.columns = target_columns
    # Inputs such as 12346.0 and 3396.0 represent whole IDs and ranks.
    for col in ("customer_id", "r_rank", "f_rank", "m_rank"):
        if col in frame:
            frame[col] = pd.to_numeric(frame[col], errors="raise").astype("Int64")
    for col in ("invoice_date", "last_purchase", "first_purchase_date", "last_purchase_date"):
        if col in frame:
            dates = pd.to_datetime(frame[col], errors="raise")
            fmt = "%Y-%m-%d" if col.endswith("purchase_date") else "%Y-%m-%d %H:%M:%S"
            frame[col] = dates.dt.strftime(fmt)
    # Keep prices as decimal strings; never round unit prices to whole pennies.
    # MySQL converts the remaining numeric strings into their declared column types.
    frame = frame.astype(object).where(frame.notna(), None)
    return list(frame.itertuples(index=False, name=None))


def load_tables(connection):
    counts = {}
    with connection.cursor() as cursor:
        # Require our InnoDB tables before writing; rollback must cover all six.
        cursor.execute("SELECT table_name, engine, table_comment FROM information_schema.tables "
                       "WHERE table_schema = %s", (DATABASE,))
        metadata = {name: (engine, comment) for name, engine, comment in cursor.fetchall()}
        for table in SOURCES:
            if metadata.get(table) != ("InnoDB", "Retail Customer Intelligence CSV import v1"):
                raise ValueError(f"Missing or unrecognized target {table}. Check 01_database_setup.sql.")
            cursor.execute(f"SELECT 1 FROM `{table}` LIMIT 1")
            if cursor.fetchone():
                raise ValueError(f"{table} already contains rows. Inspect it with 03_data_validation.sql.")
        for table, (filename, source, target) in SOURCES.items():
            columns = ", ".join(f"`{col}`" for col in target)
            placeholders = ", ".join(["%s"] * len(target))
            insert = f"INSERT INTO `{table}` ({columns}) VALUES ({placeholders})"
            count = 0
            # Only empty fields become SQL NULL. Literal strings such as NA remain intact.
            with pd.read_csv(DATA / filename, dtype="string", chunksize=BATCH_SIZE,
                             keep_default_na=False, na_values=[""]) as chunks:
                for frame in chunks:
                    rows = prepare_batch(frame, source, target)
                    cursor.executemany(insert, rows)
                    count += len(rows)
            cursor.execute(f"SELECT COUNT(*) FROM `{table}`")
            if cursor.fetchone()[0] != count:
                raise ValueError(f"Row-count mismatch in {table}.")
            counts[table] = count

        cursor.execute("SELECT COUNT(DISTINCT customer_id), COUNT(DISTINCT invoice_no), "
                       "ROUND(SUM(quantity * price), 2) FROM retail_transactions")
        metrics = cursor.fetchone()
        if metrics != (4312, 19213, Decimal("8798233.74")) or list(counts.values()) != EXPECTED_ROWS:
            raise ValueError(f"Reconciliation differs from the inspected source: {counts}, {metrics}")
    connection.commit()
    print("Committed rows:", counts)
    print("Customers, distinct orders, gross sales (GBP):", *metrics)


EXPECTED_ROWS = [400916, 4312, 4312, 676, 4312, 4312]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--host", default="localhost")
    parser.add_argument("--port", type=int, default=3306)
    args = parser.parse_args()
    if not sys.stdin.isatty():
        parser.exit(1, "Run this command in an interactive terminal for the secure password prompt.\n")
    username = input("MySQL username: ").strip()
    with mysql.connector.connect(host=args.host, port=args.port, database=DATABASE,
                                 user=username, password=getpass("MySQL password: "),
                                 autocommit=False, connection_timeout=10,
                                 sql_mode="STRICT_ALL_TABLES,NO_ENGINE_SUBSTITUTION") as connection:
        try:
            load_tables(connection)
        except BaseException:
            connection.rollback()
            raise


if __name__ == "__main__":
    try:
        main()
    except (mysql.connector.Error, ValueError, OSError) as error:
        sys.exit(f"Import stopped: {error}")
