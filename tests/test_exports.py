"""Business rules on the exported tables that Power BI reads. Skipped until the pipeline has run."""
from pathlib import Path

import pandas as pd
import pytest

FOLDER = Path(__file__).resolve().parent.parent / "data" / "export"
if not (FOLDER / "rpt_data_quality.csv").exists():
    pytest.skip("No export. Run scripts/pipeline.py first", allow_module_level=True)

TABLES = {p.stem: pd.read_csv(p) for p in FOLDER.glob("*.csv")}
SESSION, PRODUCT, PURCHASE = TABLES["fct_session"], TABLES["fct_product"], TABLES["fct_purchase_quality"]


def test_one_row_per_key():
    for table, key in [("fct_session", "session_id"), ("dim_date", "date_key"), ("dim_channel", "channel_key"), ("dim_country", "country_key"),
                       ("dim_first_channel", "first_channel_key"), ("dim_product", "product_key")]:
        assert TABLES[table][key].is_unique, table


@pytest.mark.parametrize("fact, key, dimension", [
    ("fct_session", "date_key", "dim_date"), ("fct_session", "channel_key", "dim_channel"), ("fct_session", "country_key", "dim_country"),
    ("fct_session", "first_channel_key", "dim_first_channel"), ("fct_product", "date_key", "dim_date"), ("fct_product", "product_key", "dim_product"),
    ("fct_product", "channel_key", "dim_channel"), ("fct_purchase_quality", "date_key", "dim_date")])
def test_every_fact_row_has_its_dimension(fact, key, dimension):
    assert TABLES[fact][key].isin(TABLES[dimension][key]).all()


def test_no_stage_is_larger_than_the_one_before():
    groups = SESSION.merge(TABLES["dim_channel"]).assign(all="all")
    for by in ["all", "channel", "device", "visitor_type", "date_key"]:
        sizes = [groups.groupby(by).size()] + [groups[groups.funnel_step >= step].groupby(by).size() for step in (1, 2, 3, 4)]
        table = pd.concat(sizes, axis=1).fillna(0)
        assert (table.diff(axis=1).iloc[:, 1:] <= 0).all().all(), by


def test_a_step_needs_its_events():
    for step, column in [(1, "product_views"), (2, "cart_additions"), (3, "checkout_starts"), (4, "purchase_events")]:
        assert (SESSION.loc[SESSION.funnel_step >= step, column] > 0).all()


def test_ordered_funnel_is_not_larger_than_all_purchasing_sessions():
    assert 0 < (SESSION.funnel_step == 4).sum() <= (SESSION.purchase_events > 0).sum()


def test_purchases_and_revenue_agree_between_tables():
    counted = PURCHASE[PURCHASE.purchase_status != "Repeated transaction"]
    assert SESSION.purchase_events.sum() == PURCHASE.purchase_events.sum()
    assert SESSION.revenue.sum() == pytest.approx(counted.revenue_sent.sum()) == pytest.approx(PURCHASE.revenue_counted.sum())
    assert PRODUCT.revenue.sum() == pytest.approx(PURCHASE.item_revenue_counted.sum())
    valid = PURCHASE[PURCHASE.purchase_status == "Valid transaction"]
    assert SESSION.valid_transactions.sum() == valid.purchase_events.sum()
    assert SESSION.valid_revenue.sum() == pytest.approx(valid.revenue_sent.sum())


def test_repeated_transactions_add_no_revenue():
    assert PURCHASE.loc[PURCHASE.purchase_status == "Repeated transaction", "revenue_counted"].sum() == 0


def test_product_revenue_is_close_to_order_revenue():
    assert PRODUCT.revenue.sum() == pytest.approx(SESSION.revenue.sum(), rel=0.005)


def test_product_sessions_are_consistent():
    assert (PRODUCT.sessions_viewed_and_bought <= PRODUCT[["sessions_viewed", "sessions_bought"]].min(axis=1)).all()
    assert (PRODUCT.sessions_added_and_bought <= PRODUCT[["sessions_added", "sessions_bought"]].min(axis=1)).all()


def test_attribution_rules_cover_the_same_sessions():
    check = TABLES["rpt_attribution_check"].groupby("attribution_rule")[["sessions", "purchasing_sessions", "revenue"]].sum()
    assert len(check) == 2 and (check.sessions == len(SESSION)).all()
    assert (check.purchasing_sessions == (SESSION.purchase_events > 0).sum()).all()
    assert check.revenue.tolist() == pytest.approx([SESSION.revenue.sum()] * 2)


def test_checkout_and_purchase_tracking_is_complete_in_the_comparable_period():
    """The funnel conclusions rest on these two stages. Fails if a new period has gaps."""
    coverage = TABLES["rpt_stage_coverage"].merge(TABLES["dim_date"])
    coverage = coverage[coverage.is_cart_tracked & (coverage.stage_order >= 4)].groupby("stage")[["sessions_on_page", "sessions_with_event"]].sum()
    assert (coverage.sessions_with_event / coverage.sessions_on_page > 0.995).all()


def test_only_purchasing_sessions_have_revenue():
    assert (SESSION.loc[SESSION.purchase_events == 0, ["revenue", "valid_revenue", "valid_transactions"]] == 0).all().all()


def test_no_source_identifiers_in_the_export():
    for name, table in TABLES.items():
        assert not {"user_pseudo_id", "user_key", "session_key", "transaction_id", "event_timestamp"} & set(table.columns), name
