"""Runs the real pipeline SQL in BigQuery on the hand-made events. Skipped without a Google sign-in."""
from collections import defaultdict
from datetime import date

import pytest

import scenarios

START, END = date(2021, 1, 3), date(2021, 1, 6)


@pytest.fixture(scope="module")
def cloud():
    bigquery = pytest.importorskip("google.cloud.bigquery")
    import pipeline
    import warehouse
    try:
        client = warehouse.connect()
    except BaseException as error:
        pytest.skip(f"No BigQuery connection: {error}")
    target = f"{client.project}.digital_commerce_test"
    client.create_dataset(bigquery.Dataset(target), exists_ok=True)

    F = bigquery.SchemaField
    text = lambda *names: [F(n, "STRING") for n in names]
    schema = text("event_date", "event_name", "user_pseudo_id") + [
        F("event_timestamp", "INT64"),
        F("event_params", "RECORD", "REPEATED", fields=[F("key", "STRING"), F("value", "RECORD", fields=[F("string_value", "STRING"), F("int_value", "INT64"), F("float_value", "FLOAT64"), F("double_value", "FLOAT64")])]),
        F("device", "RECORD", fields=text("category")),
        F("geo", "RECORD", fields=text("country", "continent")),
        F("traffic_source", "RECORD", fields=text("source", "medium", "name")),
        F("ecommerce", "RECORD", fields=[F("transaction_id", "STRING"), F("purchase_revenue", "FLOAT64")]),
        F("items", "RECORD", "REPEATED", fields=text("item_id", "item_name", "item_category") + [F("price", "FLOAT64"), F("quantity", "INT64"), F("item_revenue", "FLOAT64")]),
    ]
    days = defaultdict(list)
    for e in scenarios.EVENTS:
        days[e["event_date"]].append(e)
    config = bigquery.LoadJobConfig(schema=schema, write_disposition="WRITE_TRUNCATE")
    for day, events in days.items():
        client.load_table_from_json(events, f"{target}.events_{day}", job_config=config).result()

    def build(start, end):
        pipeline.build(client, target, target, start, end, log=lambda _: None)

    build(START, END)
    query = lambda sql: [dict(r) for r in client.query(sql.replace("{t}", target)).result()]
    yield build, query
    client.delete_dataset(target, delete_contents=True)


@pytest.fixture(scope="module")
def query(cloud):
    return cloud[1]


def test_sessions_funnel_and_channel(query):
    found = {r["session_key"]: (r["funnel_step"], r["purchase_path"], r["channel"], r["session_date"].isoformat())
             for r in query("SELECT * FROM `{t}.int_session`")}
    assert found == scenarios.SESSIONS


def test_sources_after_the_landing_page_are_not_used(query):
    rows = {r["session_key"]: r for r in query("SELECT session_key, channel, channel_any_time, source_timing FROM `{t}.int_session`")}
    assert {k: r["channel_any_time"] for k, r in rows.items() if r["channel_any_time"] != r["channel"]} == scenarios.CHANNEL_ANY_TIME
    assert {k: rows[k]["source_timing"] for k in scenarios.SOURCE_TIMING} == scenarios.SOURCE_TIMING


def test_expanding_items_does_not_inflate_totals(query):
    r = query("SELECT COUNT(*) AS sessions, COUNT(DISTINCT user_id) AS users, SUM(events) AS events, SUM(purchase_events) AS purchases, SUM(revenue) AS revenue, SUM(valid_revenue) AS valid_revenue, SUM(valid_transactions) AS valid_transactions FROM `{t}.fct_session`")[0]
    assert r == {"sessions": len(scenarios.SESSIONS), "users": scenarios.USERS, "events": len(scenarios.EVENTS), "purchases": sum(scenarios.PURCHASES.values()),
                 "revenue": scenarios.REVENUE, "valid_revenue": scenarios.VALID_REVENUE, "valid_transactions": scenarios.VALID_TRANSACTIONS}


def test_purchase_status(query):
    assert {r["purchase_status"]: r["n"] for r in query("SELECT purchase_status, COUNT(*) AS n FROM `{t}.int_purchase` GROUP BY 1")} == scenarios.PURCHASES
    assert query("SELECT SUM(without_revenue) AS a, SUM(possible_repeats) AS b FROM `{t}.fct_purchase_quality`")[0] == {"a": 1, "b": 1}


def test_products(query):
    found = {r["product_name"]: tuple(r[k] for k in ("viewed", "added", "bought", "viewed_and_bought", "units", "revenue")) for r in query("""
        SELECT product_name, SUM(sessions_viewed) AS viewed, SUM(sessions_added) AS added, SUM(sessions_bought) AS bought,
          SUM(sessions_viewed_and_bought) AS viewed_and_bought, SUM(f.units) AS units, SUM(f.revenue) AS revenue
        FROM `{t}.fct_product` AS f JOIN `{t}.dim_product` USING (product_key) GROUP BY 1""")}
    assert found == scenarios.PRODUCTS


def test_dates_limit_the_build(cloud):
    build, query = cloud
    build(date(2021, 1, 3), date(2021, 1, 4))
    try:
        assert {r["session_key"] for r in query("SELECT session_key FROM `{t}.int_session`")} == {"u0-1", "u0-2"}
        assert query("SELECT COUNT(*) AS n FROM `{t}.dim_date`")[0]["n"] == 2
    finally:
        build(START, END)


def test_product_pages_are_recognised_by_title(query):
    """Five sessions open a product page. The category page Lifestyle is not one of them."""
    assert query("SELECT SUM(sessions_on_page) AS n FROM `{t}.rpt_stage_coverage` WHERE stage_order = 2")[0]["n"] == 5
