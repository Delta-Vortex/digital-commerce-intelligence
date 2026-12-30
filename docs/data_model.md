# Data model

## Pipeline

The scripts in `sql/pipeline` run in order. Every script takes the date range as query parameters.

```mermaid
flowchart TD
    S[(events_*: one table per day, nested)] --> A[stg_event: typed columns]
    A --> P[int_purchase: which purchases count]
    A --> R[ref_product_name]
    P --> I[int_session: channel and ordered funnel]
    R --> I
    A --> I
    P --> Q[int_session_product: products per session]
    R --> Q
    A --> Q
    I --> F[Facts and dimensions]
    Q --> F
    F --> X[CSV export] --> B[Power BI]
```

| Script | Result | One row is |
|---|---|---|
| `01_stg_event.sql` | `stg_event`, a table function | An event, with nested parameters as columns |
| `02_ref_product.sql` | `ref_product_alias`, `ref_product_name` | A product name |
| `03_int_purchase.sql` | `int_purchase` | A purchase event with its status |
| `04_int_session.sql` | `int_session` | A session |
| `05_int_product.sql` | `int_session_product` | A session and product |
| `06_dim_product.sql`, `07_dimensions.sql` | Dimensions | A product, day, channel, country |
| `08_facts.sql` | Facts, attribution check, tracking coverage | See below |
| `09_data_quality.sql` | `rpt_data_quality` | A check |

**How double counting is prevented:** nested product lists are expanded only in `int_session_product`. Events, sessions and transactions are counted before that, in tables with one row each.

## Power BI model

```mermaid
erDiagram
    DimDate ||--o{ FactSession : "start date"
    DimChannel ||--o{ FactSession : "session channel"
    DimFirstChannel ||--o{ FactSession : "first-user channel"
    DimCountry ||--o{ FactSession : country
    DimDevice ||--o{ FactSession : device
    DimVisitor ||--o{ FactSession : "new or returning"
    DimDate ||--o{ FactProduct : "start date"
    DimProduct ||--o{ FactProduct : product
    DimChannel ||--o{ FactProduct : "session channel"
    DimDevice ||--o{ FactProduct : device
    DimVisitor ||--o{ FactProduct : "new or returning"
    DimDate ||--o{ FactPurchaseQuality : "purchase date"
    DimDate ||--o{ StageCoverage : "start date"
```

| Table | One row is |
|---|---|
| `FactSession` | A session: events, funnel stage reached, revenue |
| `FactProduct` | A day, product, channel, device and visitor type, with the number of sessions |
| `FactPurchaseQuality` | A day and purchase status |
| `StageCoverage` | A day and page, with and without the matching event |
| `AttributionCheck`, `DataQuality`, `Finding`, `Recommendation` | Separate tables that filters do not change |
| `FunnelStage`, `ScenarioStep`, `ScenarioImprovement` | Helper tables without relationships |

- Every relationship is one-to-many and filters in one direction.
- `FactSession` has numbers for sessions and users that mean nothing outside the build. The original identifiers stay in BigQuery.
- `FactProduct` has no country, so the product page has no continent filter.
- Sessions in `FactProduct` count once per product. They cannot be added up to a number of sessions.
