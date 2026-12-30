"""Second calculation of the main rules, written in plain Python and without using the SQL pipeline."""
from collections import defaultdict
from datetime import datetime, timedelta, timezone

STAGES = {"view_item": 1, "add_to_cart": 2, "begin_checkout": 3, "purchase": 4}
SHOP = "googlemerchandisestore.com"
UNUSABLE = {None, "", "(not set)", "<Other>", "(data deleted)"}
EPOCH = datetime(1970, 1, 1, tzinfo=timezone.utc)


def utc_date(microseconds):
    return (EPOCH + timedelta(microseconds=microseconds)).date().isoformat()


def funnel_step(events):
    """Walks through (time, event name) once, in order of time, and moves on when the next stage appears."""
    reached = 0
    for _, name in sorted(events, key=lambda e: (e[0], STAGES.get(e[1], 0))):
        if STAGES.get(name) == reached + 1:
            reached += 1
    return reached


def landing(events):
    """Keeps what happens before the second page view. Each event starts with its time and ends with its name."""
    pages = sorted({e[0] for e in events if e[-1] == "page_view"})
    return [e for e in events if len(pages) < 2 or e[0] < pages[1]]


def channel(events):
    """events: (time, source, medium, has gclid, has dclid, event name) of one session. Uses the landing page only."""
    events = landing(events)
    if any(e[3] for e in events):
        return "Google Ads"
    if any(e[4] for e in events):
        return "Display"
    own = False
    for _, source, medium, *_ in sorted(events, key=lambda e: (e[0], e[1] is not None, e[1] or "", e[2] is not None, e[2] or "")):
        if not source and not medium:
            continue
        if (source or "").endswith(SHOP):
            own = True
            continue
        if medium == "referral" and any(part in (source or "") for part in ("doubleclick.net", "googlesyndication.com", "2mdn.net")):
            return "Display"
        return {"cpc": "Google Ads", "organic": "Organic Search", "(none)": "Direct", "affiliate": "Affiliate",
                "email": "Email", "referral": "Referral"}.get(medium, "Unknown")
    return "Self-referral" if own else "Unknown"


def classify_purchases(purchases):
    """purchases: dicts with user, session, time, tx, revenue. Adds a status to each."""
    customers = defaultdict(set)
    for p in purchases:
        if p["tx"] not in UNUSABLE:
            customers[p["tx"]].add(p["user"])
    seen = set()
    for p in sorted(purchases, key=lambda p: p["time"]):
        if p["tx"] in UNUSABLE:
            p["status"] = "No usable transaction ID"
        elif len(customers[p["tx"]]) > 1:
            p["status"] = "ID shared by several customers"
        elif p["tx"] in seen:
            p["status"] = "Repeated transaction"
        else:
            p["status"] = "Valid transaction"
            seen.add(p["tx"])
    return purchases
