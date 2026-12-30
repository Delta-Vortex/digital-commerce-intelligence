# Cloud usage and cost control

The project runs in the free BigQuery sandbox. No billing account is connected, so it cannot create costs.

| Limit of the sandbox | This project |
|---|---|
| 1 TiB of query data per month | 14.6 GiB for a full build |
| 10 GiB of storage in total. Deleting tables does not free it | 0.2 GiB for a full build |
| Tables expire after 60 days | Power BI reads exported files, so the report keeps working |

## Bytes processed by a full build

| Step | GiB |
|---|---:|
| Product names | 2.3 |
| Purchases | 2.5 |
| Sessions, channel and funnel | 1.7 |
| Products per session | 1.6 |
| Product dimension | 1.6 |
| Tracking coverage | 2.4 |
| Data quality checks | 2.4 |
| Other dimensions and facts | 0.2 |
| **Total** | **14.6** |

The exact figures of the last build are in [query_usage.csv](../validation/query_usage.csv). The independent validation reads the source again.

## Measures

- **Only the needed days are read.** The source has one table per day, and the date range becomes a filter on `_TABLE_SUFFIX`.
- **Only the needed columns are read.** BigQuery bills by column. No pipeline step uses `SELECT *` on the source.
- **Staging stores nothing.** `stg_event` is a table function. Storing 4.3 million events in every build would use up the lifetime storage of the sandbox.
- **A limit per query.** Every pipeline statement has `maximum_bytes_billed` set to 10 GiB, so a mistake is refused instead of billed.
- **Later steps read small tables.** Facts and reports use the session tables, not the source.
- **No partitioning.** The sandbox deletes partitions older than 60 days. Partitions with dates from 2020 would disappear at once.

A shorter period reads less: `python scripts/pipeline.py --start 2020-12-01 --end 2020-12-31`.
