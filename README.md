# Digital Commerce Intelligence

Marketing, conversion and product reporting for an online shop, built on Google BigQuery with a six-page Power BI report and independent validation in Python.

> **Portfolio simulation on public sample data.** The business request is simulated. The data is Google's [obfuscated GA4 sample](https://developers.google.com/analytics/bigquery/web-ecommerce-demo-dataset) of the Google Merchandise Store, 1 November 2020 to 31 January 2021. The figures are **not verified commercial performance of Google**.

![Executive overview](docs/images/01_executive_overview.png)

## The request

Management wants to know why visitors do not become customers: which channels bring people who buy, where purchases are abandoned, and what to improve first.

## What the data shows

- **The clearest loss is between cart and checkout.** In the ordered funnel from 26 November, 64.4% of sessions that reach the cart stage do not reach checkout. Page counts support looking at this stage, but do not measure abandonment within a session.
- **Returning visitors carry the revenue.** They make 27% of sessions and 67% of revenue.
- **Google Ads brings many visitors and few buyers.** 18% of sessions, 5% of purchasing sessions. Costs are not in the data, so nothing is said about profitability.
- **There is insufficient evidence of a meaningful difference between devices or regions.** That does not prove that they perform the same. There is no recommendation about them.
- **Tracking needs repair first.** 29% of sessions have an unknown channel, and most purchases from 26 January arrive without an amount.

More in the [executive summary and recommendations](docs/findings.md).

## Why this data is easy to misread

| Trap | What a simple query would conclude | Treatment |
|---|---|---|
| `add_to_cart` was not tracked at first | The funnel improved sharply in November | Funnel conclusions start on 26 November. The full-period rate is shown next to it |
| Amounts are missing from 26 January | Sales collapsed | Marked as a tracking gap. No conclusion about sales |
| `view_item` fires on category lists, and is missing on many product pages | The best-selling hoodie was viewed in 22 sessions | Product pages are recognised by their title: 3,698 sessions |
| Cart events repeat every product on the page | Cart additions are 11 times too high | Only the product with a quantity counts |
| 311 transaction IDs were sent more than once | Revenue is $21,306 too high | Each valid transaction counts once |
| Some sources appear only later in the visit | Direct traffic converts at 0.84% instead of 0.55% | The channel comes from the landing page only |
| Some products are sold under another name than displayed | They look popular but never bought | A documented list of matching names |

## The Power BI report

| Page | Question it answers |
|---|---|
| Executive overview | How are traffic, conversion and revenue developing? |
| [Acquisition performance](docs/images/02_acquisition_performance.png) | Which channels bring visitors who buy? |
| [Conversion funnel](docs/images/03_conversion_funnel.png) | Where do visitors stop before they buy? |
| [Product intelligence](docs/images/04_product_intelligence.png) | Which products attract interest, and which ones sell? |
| [Growth opportunities](docs/images/05_growth_opportunities.png) | What should management do first? With an interactive scenario |
| [Data quality](docs/images/06_data_quality.png) | How far can these figures be trusted? |

![Conversion funnel](docs/images/03_conversion_funnel.png)

## How it works

```mermaid
flowchart LR
    A[(BigQuery public dataset)] --> B[Staging function with date range]
    B --> C[Sessions, purchases, products]
    C --> D[Dimensional model]
    D --> E[CSV export] --> F[Power BI: model, DAX, report]
    A --> G[Independent Python calculation]
    C --> H{Validation}
    G --> H
    D --> I{Reconciliation}
    F --> I
```

## Validation

| Check | Result |
|---|---|
| Ordered funnel, SQL against Python | 77,317 of 77,317 sessions |
| Purchase status, SQL against Python | 5,692 of 5,692 events |
| Session identification, date and channel, 1 in 20 users | 17,999 of 17,999 sessions |
| Power BI figures against BigQuery | 9,184 of 9,184 figures |
| Automated tests | 73, of which 7 run the real SQL in BigQuery |
| Report pages and filters | 6 pages, 6 filter and scenario cases |

Details in [validation](docs/validation.md).

## Run it

Needs a Google account, Python 3.11 or later and, for the report, Power BI Desktop on Windows. The free BigQuery sandbox is enough. No billing account is needed.

```
powershell -ExecutionPolicy Bypass -File scripts\setup_windows.ps1 -Project "<your project ID>"
.venv\Scripts\python scripts\run_all.py
.venv\Scripts\python scripts\open_report.py
```

The [refresh guide](docs/refresh_guide.md) covers installation, date ranges and common problems.

## Documentation

| Document | Content |
|---|---|
| [Findings](docs/findings.md) | Executive summary, answers to the business questions, recommendations |
| [Business rules](docs/business_rules.md) | Sessions, acquisition, funnel, purchases and products |
| [KPI dictionary](docs/kpi_dictionary.md) | Definition, grain and missing values of every KPI |
| [Data model](docs/data_model.md) | Pipeline, tables and relationships |
| [DAX measures](docs/dax_measures.md) | Every measure with its definition |
| [Validation](docs/validation.md) | Independent calculation, reconciliation, filters and tests |
| [Assumptions and limitations](docs/assumptions_and_limitations.md) | What the figures can and cannot show |
| [Refresh guide](docs/refresh_guide.md) | Installation, refresh and common problems |
| [Cloud usage](docs/cloud_usage.md) | Bytes processed, storage and cost control |

## Tools

BigQuery, GoogleSQL, Power BI Desktop (PBIP, PBIR and TMDL), DAX, Power Query and Python.
