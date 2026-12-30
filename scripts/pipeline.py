"""Builds the reporting layer in BigQuery and exports it for Power BI.

    python scripts/pipeline.py                                        the whole period
    python scripts/pipeline.py --start 2020-12-01 --end 2020-12-31    another period
"""
import argparse
import csv
import re
from datetime import date
from pathlib import Path

from google.cloud import bigquery

from warehouse import LOCATION, ROOT, connect

SOURCE = "bigquery-public-data.ga4_obfuscated_sample_ecommerce"
DATASET = "digital_commerce"
FIRST_DAY, LAST_DAY = date(2020, 11, 1), date(2021, 1, 31)
MAX_BYTES = 10 * 1024**3  # BigQuery refuses a statement that would read more than this
EXPORTS = ["dim_date", "dim_channel", "dim_first_channel", "dim_country", "dim_product",
           "fct_session", "fct_product", "fct_purchase_quality", "rpt_data_quality", "rpt_attribution_check", "rpt_stage_coverage"]


def statements(folder):
    """Yields (name, sql) for every statement, in file order."""
    for path in sorted(Path(folder).glob("*.sql")):
        for sql in path.read_text(encoding="utf-8").split(";\n"):
            name = re.search(r"\{target\}\.(\w+)", sql)
            if name:
                yield name.group(1), sql


def build(client, source, target, start, end, log=print):
    """Runs every pipeline statement. Returns the bytes processed by each one."""
    usage = []
    for name, sql in statements(ROOT / "sql" / "pipeline"):
        sql = sql.replace("{source}", source).replace("{target}", target)
        # A function definition cannot use query parameters. Everything else gets the date range.
        parameters = [] if "TABLE FUNCTION" in sql else [
            bigquery.ScalarQueryParameter("start_date", "DATE", start),
            bigquery.ScalarQueryParameter("end_date", "DATE", end),
        ]
        job = client.query(sql, job_config=bigquery.QueryJobConfig(query_parameters=parameters, maximum_bytes_billed=MAX_BYTES))
        job.result()
        usage.append((name, job.total_bytes_processed or 0, job.total_bytes_billed or 0))
        log(f"  {name}: {(job.total_bytes_processed or 0) / 1024**2:,.0f} MB read")
    return usage


def export(client, target, folder, log=print):
    """Writes the reporting tables to CSV files. The folder is ignored by Git."""
    folder.mkdir(parents=True, exist_ok=True)
    for table in EXPORTS:
        rows = client.list_rows(f"{target}.{table}")
        columns = [field.name for field in rows.schema]
        with open(folder / f"{table}.csv", "w", newline="", encoding="utf-8") as file:
            writer = csv.writer(file)
            writer.writerow(columns)
            count = 0
            for row in rows:
                writer.writerow(row.values())
                count += 1
        log(f"  {table}: {count:,} rows")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--start", type=date.fromisoformat, default=FIRST_DAY)
    parser.add_argument("--end", type=date.fromisoformat, default=LAST_DAY)
    args = parser.parse_args()
    if not FIRST_DAY <= args.start <= args.end <= LAST_DAY:
        raise SystemExit(f"The dates must be in order and between {FIRST_DAY} and {LAST_DAY}")

    client = connect()
    target = f"{client.project}.{DATASET}"
    client.create_dataset(bigquery.Dataset(target), exists_ok=True)
    print(f"Building {DATASET} for {args.start} to {args.end}")
    usage = build(client, SOURCE, target, args.start, args.end)

    (ROOT / "validation").mkdir(exist_ok=True)
    with open(ROOT / "validation" / "query_usage.csv", "w", newline="", encoding="utf-8") as file:
        writer = csv.writer(file)
        writer.writerow(["statement", "bytes_processed", "bytes_billed"])
        writer.writerows(usage)
        for table in EXPORTS + ["int_session", "int_purchase", "int_session_product"]:
            writer.writerow([f"stored: {table}", client.get_table(f"{target}.{table}").num_bytes, 0])
    print(f"  Total: {sum(u[1] for u in usage) / 1024**3:.1f} GB of the free 1 TB per month")

    print("Exporting to data/export")
    export(client, target, ROOT / "data" / "export")
    print("PIPELINE FINISHED")


if __name__ == "__main__":
    main()
