"""The scenario against numbers worked out by hand."""
import pandas as pd
import pytest

import reconcile

# 1,000 sessions: 400 interact, 100 add to the cart, 40 start checkout and 20 buy, for 50 dollars each
STEPS = [0] * 600 + [1] * 300 + [2] * 60 + [3] * 20 + [4] * 20
SESSIONS = pd.DataFrame({"funnel_step": STEPS, "tracked": True, "valid_transactions": [int(s == 4) for s in STEPS], "valid_revenue": [50.0 * (s == 4) for s in STEPS]})


@pytest.mark.parametrize("step, points, purchases", [
    (2, 0.05, 400 * 0.05 * 0.4 * 0.5),  # 20 more carts, 40% start checkout, 50% of those buy
    (3, 0.05, 100 * 0.05 * 0.5),        # 5 more checkouts, 50% buy
    (4, 0.05, 40 * 0.05),               # 2 more purchases
    (4, 0.90, 40 * 0.5),                # a rate cannot pass 100%, so at most the 20 that stopped
])
def test_extra_purchases_and_revenue(step, points, purchases):
    result = reconcile.scenario(SESSIONS, step, points)
    assert result["Scenario Extra Completions"] == pytest.approx(purchases)
    assert result["Scenario Potential Revenue"] == pytest.approx(purchases * 50)
    assert result["Scenario Step Rate Then"] <= 1
    assert result["Scenario Funnel Rate"] == pytest.approx((20 + purchases) / 1000)


def test_dates_without_cart_tracking_are_left_out():
    untracked = SESSIONS.assign(tracked=False)
    assert reconcile.funnel(pd.concat([SESSIONS, untracked])) == [1000, 400, 100, 40, 20]


def test_revenue_change_is_split_completely():
    month = lambda label, start, n, buyers, value: pd.DataFrame({
        "month": label, "week": label, "month_start": pd.Timestamp(start), "tracked": True, "channel": "Direct", "continent": "Europe", "user_id": range(n), "events": 1,
        "purchase_events": [int(i < buyers) for i in range(n)], "revenue": [value * (i < buyers) for i in range(n)], "valid_revenue": 0.0, "valid_transactions": 0,
        "product_views": 0, "product_page_views": 0, "cart_additions": 0, "checkout_starts": 0, "funnel_step": 0})
    data = {"session": pd.concat([month("Nov", "2020-11-01", 100, 10, 20.0), month("Dec", "2020-12-01", 200, 10, 30.0)])}
    r = reconcile.session_measures(data, {"month": "Dec"})
    assert r["Revenue Change"] == pytest.approx(100)
    assert r["Change from Traffic"] + r["Change from Conversion"] + r["Change from Revenue per Purchasing Session"] == pytest.approx(100)
    assert r["Change from Traffic"] > 0 > r["Change from Conversion"]
