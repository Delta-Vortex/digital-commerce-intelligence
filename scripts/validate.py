"""Compares the BigQuery pipeline with the independent Python calculation in reference.py."""
import json
from collections import Counter, defaultdict

import reference
from pipeline import DATASET
from warehouse import ROOT, connect

results = []


def check(name, matching, compared, note=""):
    results.append({"check": name, "matching": matching, "compared": compared, "passed": matching == compared and compared > 0, "note": note})
    print(f"  {'OK  ' if results[-1]['passed'] else 'DIFF'} {name}: {matching:,} of {compared:,}")


def rows(client, sql):
    return client.query(sql).result(page_size=20000)


def source(client, name):
    return rows(client, (ROOT / "sql" / "validation" / f"{name}.sql").read_text(encoding="utf-8"))


def main():
    client = connect()
    target = f"{client.project}.{DATASET}"

    print("Ordered funnel, every session with a funnel event")
    raw = defaultdict(list)
    for row in source(client, "funnel_events"):
        for entry in row.events.split(","):
            session, name, time = entry.split(":")
            raw[f"{row.user_key}-{session}"].append((int(time), name))
    built = {r.session_key: r for r in rows(client, f"""
        SELECT session_key, funnel_step, product_views, cart_additions, checkout_starts, purchase_events
        FROM `{target}.int_session` WHERE product_views + cart_additions + checkout_starts + purchase_events > 0""")}
    check("Sessions with a funnel event are the same", len(raw.keys() & built.keys()), len(raw.keys() | built.keys()))
    check("Last step reached in order, per session", sum(key in built and reference.funnel_step(events) == built[key].funnel_step for key, events in raw.items()), len(raw))
    counts = {key: Counter(name for _, name in events) for key, events in raw.items()}
    check("Number of funnel events, per session", sum(
        key in built and (c["view_item"], c["add_to_cart"], c["begin_checkout"], c["purchase"])
        == (built[key].product_views, built[key].cart_additions, built[key].checkout_starts, built[key].purchase_events)
        for key, c in counts.items()), len(counts))

    print("Purchases and money, every purchase event")
    purchases = [{"user": r.user_key, "session": f"{r.user_key}-{r.session_id}", "time": r.event_timestamp, "tx": r.transaction_id, "revenue": r.revenue, "items": r["items"]}
                 for r in source(client, "purchases")]
    reference.classify_purchases(purchases)
    status = {(r.user_key, r.event_timestamp, r.revenue): r.purchase_status for r in rows(client, f"SELECT user_key, event_timestamp, revenue, purchase_status FROM `{target}.int_purchase`")}
    check("Purchase status, per event", sum(status.get((p["user"], p["time"], p["revenue"])) == p["status"] for p in purchases), len(purchases))
    counted = [p for p in purchases if p["status"] != "Repeated transaction"]
    valid = [p for p in purchases if p["status"] == "Valid transaction"]
    total = list(rows(client, f"SELECT SUM(revenue) AS revenue, SUM(valid_revenue) AS valid_revenue, SUM(valid_transactions) AS valid_transactions, SUM(purchase_events) AS purchases, COUNT(*) AS sessions, COUNT(DISTINCT user_id) AS users, SUM(events) AS events FROM `{target}.fct_session`"))[0]
    product = list(rows(client, f"SELECT SUM(units) AS units, SUM(revenue) AS revenue FROM `{target}.fct_product`"))[0]
    split = [tuple(map(float, i.split("|"))) for p in counted for i in p["items"]]
    figures = [
        ("Recorded revenue", sum(p["revenue"] or 0 for p in counted), total.revenue),
        ("Revenue of valid transactions", sum(p["revenue"] for p in valid), total.valid_revenue),
        ("Valid transactions", len(valid), total.valid_transactions),
        ("Purchase events after expanding products", len(purchases), total.purchases),
        ("Units", sum(i[0] for i in split), product.units),
        ("Product revenue", sum(i[1] for i in split), product.revenue),
    ]
    for name, expected, actual in figures:
        check(name, int(abs(float(expected) - float(actual)) < 0.01), 1, f"{float(actual):,.2f}")

    print("Session identification and acquisition, 1 in 20 users")
    sample = defaultdict(list)
    for r in source(client, "user_sample"):
        p = dict(entry.split("=", 1) for entry in r.params)
        sample[f"{r.user_key}-{p['ga_session_id']}"].append((r.event_timestamp, p.get("source") or None, p.get("medium") or None, "gclid" in p, "dclid" in p, r.event_name))
    built = {r.session_key: r for r in rows(client, f"""
        SELECT session_key, FORMAT_DATE('%Y-%m-%d', session_date) AS day, crosses_midnight, events, channel
        FROM `{target}.int_session` WHERE MOD(ABS(FARM_FINGERPRINT(user_key)), 20) = 0""")}
    check("Sessions are the same", len(sample.keys() & built.keys()), len(sample.keys() | built.keys()))
    check("Events per session", sum(k in built and len(e) == built[k].events for k, e in sample.items()), len(sample))
    check("Start date per session", sum(k in built and reference.utc_date(min(x[0] for x in e)) == built[k].day for k, e in sample.items()), len(sample))
    crossing = {k for k, e in sample.items() if reference.utc_date(min(x[0] for x in e)) != reference.utc_date(max(x[0] for x in e))}
    check("Sessions that cross midnight", len(crossing & {k for k, r in built.items() if r.crosses_midnight}), len(crossing | {k for k, r in built.items() if r.crosses_midnight}))
    check("Channel per session", sum(k in built and reference.channel(e) == built[k].channel for k, e in sample.items()), len(sample))

    print("Nothing is lost or counted twice")
    raw_total = list(rows(client, "SELECT COUNT(*) AS events, COUNT(DISTINCT user_pseudo_id) AS users FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*` WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'"))[0]
    check("All source events are in the session table", int(raw_total.events == total.events), 1, f"{total.events:,}")
    check("All users are in the session table", int(raw_total.users == total.users), 1, f"{total.users:,}")

    (ROOT / "validation" / "independent_check.json").write_text(json.dumps(results, indent=1), encoding="utf-8")
    passed = sum(r["passed"] for r in results)
    print(f"{passed} of {len(results)} checks passed")
    print("VALIDATION FINISHED" if passed == len(results) else "VALIDATION FOUND DIFFERENCES")
    raise SystemExit(0 if passed == len(results) else 1)


if __name__ == "__main__":
    main()
