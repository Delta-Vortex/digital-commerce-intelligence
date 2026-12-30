"""Profiles the source dataset. Prints the size of every query before it runs and saves the results in local/profile."""
import argparse
import json
from pathlib import Path

from google.cloud import bigquery

from warehouse import connect

ROOT = Path(__file__).resolve().parent.parent
MAX_BYTES = 20 * 1024**3  # A query that would read more than this is refused by BigQuery


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--start", default="20201101", help="First day, YYYYMMDD")
    parser.add_argument("--first", default="01", help="Number of the first query to run")
    parser.add_argument("--end", default="20210131", help="Last day, YYYYMMDD")
    args = parser.parse_args()

    client = connect()
    parameters = [
        bigquery.ScalarQueryParameter("start_suffix", "STRING", args.start),
        bigquery.ScalarQueryParameter("end_suffix", "STRING", args.end),
    ]
    out = ROOT / "local" / "profile"
    out.mkdir(parents=True, exist_ok=True)
    log, failed = [], 0
    for path in sorted((ROOT / "sql" / "profile").glob("*.sql")):
        if path.stem[:2] < args.first:
            continue
        sql = path.read_text(encoding="utf-8")
        try:
            dry = client.query(sql, job_config=bigquery.QueryJobConfig(query_parameters=parameters, dry_run=True, use_query_cache=False))
            job = client.query(sql, job_config=bigquery.QueryJobConfig(query_parameters=parameters, maximum_bytes_billed=MAX_BYTES))
            rows = [dict(row) for row in job.result()]
        except Exception as error:
            failed += 1
            print(f"FAILED  {path.stem}: {error}")
            continue
        (out / f"{path.stem}.json").write_text(json.dumps(rows, indent=1, default=str), encoding="utf-8")
        log.append({"query": path.stem, "estimated_bytes": dry.total_bytes_processed, "billed_bytes": job.total_bytes_billed, "rows": len(rows)})
        print(f"OK      {path.stem}: {dry.total_bytes_processed / 1024**2:,.0f} MB, {len(rows)} rows")
    (out / "_queries.json").write_text(json.dumps(log, indent=1), encoding="utf-8")
    print(f"TOTAL   {sum(q['estimated_bytes'] for q in log) / 1024**3:.2f} GB of the free 1 TB per month")
    print("PROFILE FINISHED" if not failed else f"{failed} QUERIES FAILED")
    raise SystemExit(1 if failed else 0)


if __name__ == "__main__":
    main()
