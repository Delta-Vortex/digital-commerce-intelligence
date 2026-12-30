"""The independent Python rules give the results worked out by hand. Needs no cloud access."""
from collections import Counter, defaultdict

import pytest

import reference
import scenarios


def value(event, key):
    for p in event["event_params"]:
        if p["key"] == key:
            return p["value"]["string_value"] if p["value"]["string_value"] is not None else p["value"]["int_value"]


def has(event, key):
    return any(p["key"] == key for p in event["event_params"])


@pytest.fixture(scope="module")
def sessions():
    found = defaultdict(list)
    for e in scenarios.EVENTS:
        found[f"{e['user_pseudo_id']}-{value(e, 'ga_session_id')}"].append(e)
    return found


def test_sessions_are_identified(sessions):
    assert sessions.keys() == scenarios.SESSIONS.keys()


@pytest.mark.parametrize("key", scenarios.SESSIONS)
def test_step_channel_and_date(sessions, key):
    events = sessions[key]
    step, _, channel, day = scenarios.SESSIONS[key]
    assert reference.funnel_step([(e["event_timestamp"], e["event_name"]) for e in events]) == step
    assert reference.channel([(e["event_timestamp"], value(e, "source"), value(e, "medium"), has(e, "gclid"), has(e, "dclid"), e["event_name"]) for e in events]) == channel
    assert reference.utc_date(min(e["event_timestamp"] for e in events)) == day


def test_purchases_are_counted_once():
    purchases = reference.classify_purchases([
        {"user": e["user_pseudo_id"], "time": e["event_timestamp"], "tx": e["ecommerce"]["transaction_id"], "revenue": e["ecommerce"]["purchase_revenue"]}
        for e in scenarios.EVENTS if e["event_name"] == "purchase"])
    assert Counter(p["status"] for p in purchases) == scenarios.PURCHASES
    assert sum(p["revenue"] or 0 for p in purchases if p["status"] != "Repeated transaction") == scenarios.REVENUE
    assert sum(p["revenue"] for p in purchases if p["status"] == "Valid transaction") == scenarios.VALID_REVENUE


@pytest.mark.parametrize("order, step", [
    (["view_item", "add_to_cart", "begin_checkout", "purchase"], 4),
    (["purchase", "begin_checkout", "add_to_cart", "view_item"], 1),
    (["add_to_cart", "begin_checkout", "purchase"], 0),
    (["view_item", "begin_checkout", "purchase"], 1),
    (["view_item", "purchase", "add_to_cart", "begin_checkout"], 3),
    (["view_item", "view_item", "add_to_cart", "add_to_cart"], 2),
    ([], 0),
])
def test_order_decides_the_step(order, step):
    assert reference.funnel_step(list(enumerate(order))) == step
