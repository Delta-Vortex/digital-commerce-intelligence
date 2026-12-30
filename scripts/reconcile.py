"""Compares every figure exported from Power BI with BigQuery.

The export is the copied result of the DAX query "Reconciliation export". The expected values start from the reporting
tables in BigQuery, and the logic of each measure is written again here in Python. An error in the export, the import,
a relationship or a DAX measure therefore shows up as a difference.

    python scripts/reconcile.py                 reads the tables from BigQuery
    python scripts/reconcile.py --from-files    reads data/export instead
"""
import argparse
import math

import pandas as pd

from warehouse import ROOT

TABLES = ["dim_date", "dim_channel", "dim_first_channel", "dim_country", "dim_product", "fct_session", "fct_product",
          "fct_purchase_quality", "rpt_stage_coverage", "rpt_attribution_check", "rpt_data_quality"]
EXPORT = ROOT / "local" / "powerbi_export.tsv"
STAGES = ["Sessions", "Product interaction (view_item)", "Cart addition", "Checkout start", "Purchase"]
STEPS = {2: "Interaction to cart", 3: "Cart to checkout", 4: "Checkout to purchase"}


def load(from_files):
    if from_files:
        data = {t: pd.read_csv(ROOT / "data" / "export" / f"{t}.csv", keep_default_na=False) for t in TABLES}
    else:
        from pipeline import DATASET
        from warehouse import connect
        client = connect()
        data = {}
        for t in TABLES:
            rows = client.list_rows(f"{client.project}.{DATASET}.{t}")
            columns = [f.name for f in rows.schema]
            data[t] = pd.DataFrame([r.values() for r in rows], columns=columns)
            print(f"  read {t}: {len(data[t]):,} rows")
    d = data["dim_date"]
    d["month_start"], d["week"] = pd.to_datetime(d.month_start), pd.to_datetime(d.week_start).dt.strftime("%Y-%m-%d")
    d["month"], d["tracked"] = d.month_start.dt.strftime("%b %Y"), d.is_cart_tracked.astype(str) == "True"
    dates = d[["date_key", "month_start", "month", "week", "tracked"]]
    s = data["fct_session"].merge(dates, on="date_key").merge(data["dim_channel"][["channel_key", "channel"]], on="channel_key")
    s = s.merge(data["dim_first_channel"], on="first_channel_key").merge(data["dim_country"][["country_key", "continent"]], on="country_key")
    p = data["fct_product"].merge(dates, on="date_key").merge(data["dim_channel"][["channel_key", "channel"]], on="channel_key")
    p = p.merge(data["dim_product"][["product_key", "product_name", "category"]], on="product_key")
    return {"session": s, "product": p, "purchase": data["fct_purchase_quality"].merge(dates, on="date_key"),
            "coverage": data["rpt_stage_coverage"].merge(dates, on="date_key"), "attribution": data["rpt_attribution_check"], "quality": data["rpt_data_quality"]}


def ratio(a, b):
    """Blank when there is nothing to divide, as in DAX."""
    return a / b if a and b else None


def interval(successes, n):
    share, z = successes / n, 1.959964
    middle, spread = share + z * z / (2 * n), z * math.sqrt(share * (1 - share) / n + z * z / (4 * n * n))
    return (middle - spread) / (1 + z * z / n), (middle + spread) / (1 + z * z / n)


def funnel(rows):
    tracked = rows[rows.tracked]
    return [len(tracked)] + [int((tracked.funnel_step >= step).sum()) for step in (1, 2, 3, 4)]


def scenario(rows, step, points):
    reached = funnel(rows)
    rates = {i: ratio(reached[i], reached[i - 1]) for i in (1, 2, 3, 4)}
    tracked = rows[rows.tracked]
    value = ratio(tracked.valid_revenue.sum(), tracked.valid_transactions.sum())
    extra = reached[step - 1] * min(points, 1 - (rates[step] or 0))
    for later in range(step + 1, 5):
        extra *= rates[later] or 0
    return {"Scenario Extra Completions": extra, "Scenario Potential Revenue": extra * (value or 0), "Comparable Order Value": value, "Scenario Step Rate Now": rates[step],
            "Scenario Step Rate Then": None if rates[step] is None else min(1, rates[step] + points),
            "Scenario Funnel Rate": ratio(reached[4] + extra, reached[0])}


def session_measures(data, filters):
    s = data["session"]

    def select(chosen):
        rows = s
        for column, value in chosen.items():
            rows = rows[rows[column] == value]
        return rows

    rows = select(filters)
    if not len(rows):
        return {}
    whole = select({k: v for k, v in filters.items() if k in ("month", "week", "continent")})
    n, buying, revenue = len(rows), int((rows.purchase_events > 0).sum()), float(rows.revenue.sum())
    users = rows.user_id.nunique()
    valid, valid_revenue = int(rows.valid_transactions.sum()), float(rows.valid_revenue.sum())
    low, high = interval(buying, n)
    reached = funnel(rows)
    out = {
        "Sessions": n, "Users": users, "Events": int(rows.events.sum()), "Share of Sessions": n / len(whole),
        "Unknown Channel Share": ratio(int((rows.channel == "Unknown").sum()), n),
        "Purchasing Sessions": buying, "Session Conversion Rate": ratio(buying, n), "Conversion Low": low, "Conversion High": high,
        "Recorded Revenue": revenue, "Revenue per Session": revenue / n, "Revenue per User": revenue / users, "Valid Transactions": valid,
        "Valid Transaction Revenue": valid_revenue, "Average Order Value": ratio(valid_revenue, valid), "Share of Revenue": ratio(revenue, float(whole.revenue.sum())),
        "Revenue per Purchasing Session": ratio(revenue, buying),
        "Product Interactions": int(rows.product_views.sum()), "Product Detail Page Views": int(rows.product_page_views.sum()),
        "Cart Additions": int(rows.cart_additions.sum()), "Checkout Starts": int(rows.checkout_starts.sum()),
        "Comparable Sessions": reached[0], "Reached Interaction": reached[1], "Reached Cart": reached[2], "Reached Checkout": reached[3], "Completed Funnel": reached[4],
        "Interaction Rate": ratio(reached[1], reached[0]), "Cart Rate": ratio(reached[2], reached[1]), "Checkout Rate": ratio(reached[3], reached[2]),
        "Purchase Step Rate": ratio(reached[4], reached[3]), "Ordered Funnel Conversion Rate": ratio(reached[4], reached[0]),
        "Ordered Funnel Rate, Full Period": ratio(int((rows.funnel_step == 4).sum()), n),
        "Purchases Outside the Funnel": int(((rows.purchase_events > 0) & rows.tracked).sum()) - reached[4],
        **scenario(rows, 3, 0.05),
    }
    months = {k: v for k, v in filters.items() if k in ("month", "week")}
    context = data["session"]
    for column, value in months.items():
        context = context[context[column] == value]
    month_starts = context.month_start.unique()
    if len(month_starts) == 1:  # Month over month needs exactly one month in the selection
        before = select({k: v for k, v in filters.items() if k not in months})
        before = before[before.month_start == pd.Timestamp(month_starts[0]) - pd.DateOffset(months=1)]
        earlier, earlier_buying = float(before.revenue.sum()), int((before.purchase_events > 0).sum())
        if len(before):
            out["Revenue Change"] = revenue - earlier
        if earlier > 0 and revenue > 0 and revenue != earlier:
            weight = (revenue - earlier) / math.log(revenue / earlier)
            out["Change from Traffic"] = weight * math.log(n / len(before))
            out["Change from Conversion"] = weight * math.log((buying / n) / (earlier_buying / len(before)))
            out["Change from Revenue per Purchasing Session"] = weight * math.log((revenue / buying) / (earlier / earlier_buying))
    return out


def product_measures(rows, all_products):
    def rate(r, part, whole):
        return ratio(float(r[part].sum()), float(r[whole].sum()))

    tracked, all_tracked = rows[rows.tracked], all_products[all_products.tracked]
    viewed, added = float(rows.sessions_viewed.sum()), float(tracked.sessions_added.sum())
    gap = viewed * (rate(all_products, "sessions_viewed_and_bought", "sessions_viewed") or 0) - float(rows.sessions_viewed_and_bought.sum())
    cart_gap = added * (rate(all_tracked, "sessions_added_and_bought", "sessions_added") or 0) - float(tracked.sessions_added_and_bought.sum())
    return {
        "Product Page Sessions": viewed, "Product Cart Sessions": added, "Product Purchase Sessions": float(rows.sessions_bought.sum()),
        "Units Purchased": float(rows.units.sum()), "Product Revenue": float(rows.revenue.sum()),
        "View-to-Purchase Rate": rate(rows, "sessions_viewed_and_bought", "sessions_viewed"), "Cart-to-Purchase Rate": rate(tracked, "sessions_added_and_bought", "sessions_added"),
        "Purchases Below Average": gap if viewed >= 300 and gap > 0 else None, "Cart Purchases Below Average": cart_gap if added >= 100 and cart_gap > 0 else None,
    }


def purchase_measures(rows):
    counted = float(rows.revenue_counted.sum())
    unusable = rows[rows.purchase_status.isin(["No usable transaction ID", "ID shared by several customers"])]
    events, missing = int(rows.purchase_events.sum()), int(rows.without_revenue.sum())
    return {"Purchase Events": events, "Revenue Received": float(rows.revenue_sent.sum()), "Revenue Counted": counted, "Purchases without an Amount": missing,
            "Purchases without an Amount %": ratio(missing, events), "Revenue without a Usable ID %": ratio(float(unusable.revenue_counted.sum()), counted)}


def expected(data):
    out = {}

    def add(context, keys, values):
        key1, key2 = [*keys, "-", "-"][:2]
        for item, value in values.items():
            if value is not None:
                out[context, str(key1), str(key2), item] = float(value)

    s = data["session"]
    contexts = [("All", []), ("Month", ["month"]), ("Week", ["week"]), ("Channel", ["channel"]), ("Device", ["device"]), ("Visitor type", ["visitor_type"]), ("Continent", ["continent"]),
                ("First-user channel", ["first_user_channel"]), ("Month and channel", ["month", "channel"]), ("Month and device", ["month", "device"]), ("Channel and device", ["channel", "device"]),
                ("Channel and visitor type", ["channel", "visitor_type"]), ("Visitor type and device", ["visitor_type", "device"])]
    for name, columns in contexts:
        for keys in (s[columns].drop_duplicates().itertuples(index=False) if columns else [()]):
            add(name, keys, session_measures(data, dict(zip(columns, keys))))

    p = data["product"]
    for name, columns, kept in [("Products: all", [], []), ("Products: month", ["month"], ["month"]), ("Products: category", ["category"], []), ("Products: product", ["product_name"], []),
                                ("Products: category and channel", ["category", "channel"], ["channel"]), ("Products: month and device", ["month", "device"], ["month", "device"])]:
        same = dict(tuple(p.groupby(kept if len(kept) > 1 else kept[0]))) if kept else {}
        for keys, rows in (p.groupby(columns) if columns else [((), p)]):
            chosen = tuple(dict(zip(columns, keys))[k] for k in kept)
            every = same[chosen if len(kept) > 1 else chosen[0]] if kept else p
            add(name, keys, product_measures(rows, every))

    q = data["purchase"]
    add("Purchases: all", (), purchase_measures(q))
    for keys, rows in q.groupby("month"):
        add("Purchases: month", (keys,), purchase_measures(rows))
    for keys, rows in q.groupby("purchase_status"):
        add("Purchases: status", (keys,), purchase_measures(rows))

    def stage_values(rows):
        reached = funnel(rows)
        for i, stage in enumerate(STAGES):
            rate = ratio(reached[i], reached[i - 1]) if i else None
            yield stage, {"Funnel Sessions": reached[i], "Stage Conversion": rate}, {"Not Reaching Stage": reached[i - 1] - reached[i] if i else None, "Not Reaching Stage %": None if rate is None else 1 - rate}

    for stage, main_values, other in stage_values(s):
        add("Funnel stage", (stage,), {**main_values, **other})
    for channel, rows in s.groupby("channel"):
        for stage, main_values, _ in stage_values(rows):
            add("Funnel stage and channel", (stage, channel), main_values)
    for step, label in STEPS.items():
        for points in range(1, 11):
            values = scenario(s, step, points / 100)
            add("Scenario", (label, f"{points / 100:.2f}"), {k: values[k] for k in ("Scenario Extra Completions", "Scenario Potential Revenue", "Scenario Step Rate Then", "Scenario Funnel Rate")})
    for keys, rows in data["coverage"].groupby(["stage", "week"]):
        pages = int(rows.sessions_on_page.sum())
        add("Coverage", keys, {"Sessions on the Page": pages, "Tracking Coverage": ratio(int(rows.sessions_with_event.sum()), pages)})
    for r in data["attribution"].itertuples():
        add("Attribution", (r.attribution_rule, r.channel), {"Attribution Sessions": r.sessions, "Attribution Conversion Rate": ratio(r.purchasing_sessions, r.sessions)})
    for r in data["quality"].itertuples():
        add("Quality check", (r.check_name,), {"Affected": r.affected, "Checked": r.total, "Affected %": ratio(r.affected, r.total)})
    return out


def compare(wanted, actual):
    rows, shown = [], 0
    for key in sorted(wanted.keys() | actual.keys()):
        a, b = wanted.get(key) or 0, actual.get(key) or 0  # A blank and a zero are the same result
        same = abs(a - b) <= max(1e-6, abs(a) * 1e-9)
        rows.append((key[0], same))
        if not same and shown < 25:
            print("different:", key, "expected", a, "Power BI", b)
            shown += 1
    return pd.DataFrame(rows, columns=["context", "matching"]).groupby("context", sort=False).matching.agg(figures="size", matching="sum").reset_index()


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--from-files", action="store_true")
    args = parser.parse_args()
    if not EXPORT.exists():
        raise SystemExit(f"No Power BI result in {EXPORT}. See docs/refresh_guide.md")
    table = pd.read_csv(EXPORT, sep="\t", dtype=str, keep_default_na=False, encoding="utf-8-sig", quoting=0)
    table.columns = [c.strip().strip("[]") for c in table.columns]
    actual = {(r.Context, r.Key1, r.Key2, r.Item): float(r.Value) for r in table.itertuples() if r.Value}
    summary = compare(expected(load(args.from_files)), actual)
    summary.to_csv(ROOT / "validation" / "power_bi_reconciliation.csv", index=False, lineterminator="\n")
    print(summary.to_string(index=False))
    print(f"Total: {summary.matching.sum():,} of {summary.figures.sum():,} figures match")
    if summary.matching.sum() != summary.figures.sum():
        raise SystemExit("DIFFERENCES FOUND")
    print("ALL FIGURES MATCH")


if __name__ == "__main__":
    main()
