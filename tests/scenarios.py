"""Small hand-made event sets. Every expected result is worked out by hand, not taken from the pipeline."""
from datetime import datetime, timezone

NONE = object()
SHOP = "shop.googlemerchandisestore.com"


def moment(text):
    """'2021-01-05 10:00:00' to microseconds since 1970, UTC."""
    return int(datetime.strptime(text, "%Y-%m-%d %H:%M:%S").replace(tzinfo=timezone.utc).timestamp() * 1_000_000)


def item(name, quantity=None, price=10.0, category="Apparel", revenue=None, item_id="A1"):
    return {"item_id": item_id, "item_name": name, "item_category": category, "price": price, "quantity": quantity, "item_revenue": revenue}


def event(user, session, when, name, items=(), title=None, source=None, medium=None, gclid=False, dclid=False,
          tx=None, revenue=None, number=1, device="desktop", first=("google", "organic"), country="Norway"):
    params = [("ga_session_id", None, session), ("ga_session_number", None, number)]
    if title: params.append(("page_title", title, None))
    if source: params.append(("source", source, None))
    if medium: params.append(("medium", medium, None))
    if gclid: params.append(("gclid", None, None))
    if dclid: params.append(("dclid", None, None))
    return {
        "event_date": when[:10].replace("-", ""), "event_timestamp": moment(when), "event_name": name, "user_pseudo_id": user,
        "event_params": [{"key": k, "value": {"string_value": s, "int_value": i, "float_value": None, "double_value": None}} for k, s, i in params],
        "device": {"category": device}, "geo": {"country": country, "continent": "Europe"},
        "traffic_source": {"source": first[0], "medium": first[1], "name": None},
        "ecommerce": {"transaction_id": tx, "purchase_revenue": revenue},
        "items": list(items),
    }


D = "2021-01-05 "
LIST = [item("Mug", category="Lifestyle/Drinkware/"), item("Hoodie"), item("Bag", category="Lifestyle/Bags/")]


def buy(name="Hoodie", quantity=1, revenue=50.0):
    return [item(name, quantity, revenue / quantity, revenue=revenue)]


EVENTS = [
    # Day without any cart tracking, then a day where tracking starts, then normal days
    event("u0", 1, "2021-01-03 09:00:00", "page_view", source="google", medium="organic"),
    event("u0", 1, "2021-01-03 09:01:00", "view_item", LIST),
    event("u0", 2, "2021-01-04 09:00:00", "add_to_cart", [item("Mug", 1)], number=2),

    # A: every step in order. The view is a list of 3 products, the cart event names one of them
    event("a", 1, D + "10:00:00", "page_view", source="google", medium="organic"),
    event("a", 1, D + "10:01:00", "view_item", LIST),
    event("a", 1, D + "10:02:00", "page_view", title="Hoodie"),
    event("a", 1, D + "10:02:00", "view_item", title="Hoodie"),
    event("a", 1, D + "10:03:00", "add_to_cart", [item("Mug"), item("Hoodie", 2), item("Bag")]),
    event("a", 1, D + "10:04:00", "begin_checkout", [item("Hoodie", 2)]),
    event("a", 1, D + "10:05:00", "purchase", [item("Hoodie", 2, 50.0, revenue=100.0), item("Mug", 1, 10.0, revenue=10.0)], tx="T1", revenue=110.0),

    # B: the cart addition comes before the only view, so the ordered path stops at the view
    event("b", 1, D + "10:00:00", "add_to_cart", [item("Mug", 1)], medium="(none)", source="(direct)"),
    event("b", 1, D + "10:01:00", "view_item", LIST),
    event("b", 1, D + "10:02:00", "begin_checkout"),
    event("b", 1, D + "10:03:00", "purchase", buy(), tx="T2", revenue=50.0),

    # C: all steps share one timestamp. Equal times count as in order
    event("c", 1, D + "11:00:00", "purchase", buy(), tx="T3", revenue=50.0, device="mobile"),
    event("c", 1, D + "11:00:00", "begin_checkout", device="mobile"),
    event("c", 1, D + "11:00:00", "add_to_cart", [item("Hoodie", 1)], device="mobile"),
    event("c", 1, D + "11:00:00", "view_item", LIST, device="mobile"),

    # D: one session over midnight. It belongs to the day it started
    event("d", 1, D + "23:58:00", "view_item", LIST, gclid=True),
    event("d", 1, "2021-01-06 00:01:00", "add_to_cart", [item("Mug", 1)], source="google", medium="organic"),
    event("d", 1, "2021-01-06 00:02:00", "begin_checkout"),

    # E: the same transaction is sent three times
    event("e", 1, D + "12:00:00", "purchase", buy(), tx="T4", revenue=50.0, dclid=True),
    event("e", 1, D + "12:00:05", "purchase", buy(), tx="T4", revenue=50.0),
    event("e", 1, D + "12:10:00", "purchase", buy(), tx="T4", revenue=50.0),

    # F and G: two customers share one transaction ID, with different amounts
    event("f", 1, D + "13:00:00", "purchase", buy(revenue=20.0), tx="T5", revenue=20.0),
    event("g", 1, D + "13:30:00", "purchase", buy(revenue=30.0), tx="T5", revenue=30.0),

    # H: no usable ID. Two identical events (possible repeat), and one without an amount
    event("h", 1, D + "14:00:00", "purchase", buy(revenue=40.0), tx="(not set)", revenue=40.0),
    event("h", 1, D + "14:00:09", "purchase", buy(revenue=40.0), tx="(not set)", revenue=40.0),
    event("h", 2, D + "18:00:00", "purchase", [item("(not set)")], tx=None, revenue=None, number=2),

    # I: cart addition in the first session, purchase in the second
    event("i", 1, D + "08:00:00", "view_item", LIST, source=SHOP, medium="referral"),
    event("i", 1, D + "08:01:00", "add_to_cart", [item("Bag", 1)], source="newsletter", medium="email"),
    event("i", 2, D + "20:00:00", "page_view", title="Bag", number=2, first=("x", "cpc")),
    event("i", 2, D + "20:00:00", "view_item", title="Bag", number=2, source=SHOP, medium="referral", first=("x", "cpc")),
    event("i", 2, D + "20:01:00", "begin_checkout", number=2),
    event("i", 2, D + "20:02:00", "purchase", buy("Bag", 1, 25.0), tx="T6", revenue=25.0, number=2),

    # J: checkout before the cart, then checkout again after it. The later checkout counts
    event("j", 1, D + "15:00:00", "view_item", title="Hoodie", source="<Other>", medium="<Other>"),
    event("j", 1, D + "15:00:00", "page_view", title="Hoodie"),
    event("j", 1, D + "15:01:00", "begin_checkout"),
    event("j", 1, D + "15:02:00", "add_to_cart", LIST),
    event("j", 1, D + "15:03:00", "begin_checkout"),

    # N: a product page whose view_item event is missing, and a category page that must not count as a product
    event("n", 1, D + "16:00:00", "page_view", title="Mug"),
    event("n", 1, D + "16:01:00", "page_view", title="Lifestyle"),
    event("n", 1, D + "16:01:00", "view_item", title="Lifestyle"),

    # O: the purchase is recorded before the checkout start, so the ordered path stops at the checkout
    event("o", 1, D + "19:00:00", "view_item", LIST),
    event("o", 1, D + "19:01:00", "add_to_cart", [item("Mug", 1)]),
    event("o", 1, D + "19:02:00", "purchase", buy("Mug", 1, 15.0), tx="T8", revenue=15.0),
    event("o", 1, D + "19:03:00", "begin_checkout"),

    # K: a sold name that differs from the displayed name
    event("k", 1, D + "16:00:00", "page_view", title="Google F/C Long Sleeve Tee Ash"),
    event("k", 1, D + "16:00:00", "view_item", title="Google F/C Long Sleeve Tee Ash"),
    event("k", 1, D + "16:01:00", "add_to_cart", [item("Google F/C Long Sleeve Tee Ash", 1)]),
    event("k", 1, D + "16:02:00", "begin_checkout"),
    event("k", 1, D + "16:03:00", "purchase", buy("Google F/C Longsleeve Ash", 1, 26.0), tx="T7", revenue=26.0),

    # L: nothing recorded on the landing page. A source that appears during checkout is not acquisition
    event("l", 1, D + "17:00:00", "page_view"),
    event("l", 1, D + "17:01:00", "page_view"),
    event("l", 1, D + "17:02:00", "begin_checkout", source="accounts.google.com", medium="referral"),

    # M: the source comes with a later event on the landing page, and another one on the second page
    event("m", 1, D + "17:00:00", "page_view"),
    event("m", 1, D + "17:00:30", "user_engagement", source="bing", medium="organic"),
    event("m", 1, D + "17:01:00", "page_view", source="partner.example", medium="referral", gclid=True),
]

# session: (step reached in order, purchase path, channel, start date)
SESSIONS = {
    "u0-1": (1, None, "Organic Search", "2021-01-03"),
    "u0-2": (0, None, "Unknown", "2021-01-04"),
    "a-1": (4, "Every step in order", "Organic Search", "2021-01-05"),
    "b-1": (1, "Steps recorded in another order", "Direct", "2021-01-05"),
    "c-1": (4, "Every step in order", "Unknown", "2021-01-05"),
    "d-1": (3, None, "Google Ads", "2021-01-05"),
    "e-1": (0, "No product view recorded", "Display", "2021-01-05"),
    "f-1": (0, "No product view recorded", "Unknown", "2021-01-05"),
    "g-1": (0, "No product view recorded", "Unknown", "2021-01-05"),
    "h-1": (0, "No product view recorded", "Unknown", "2021-01-05"),
    "h-2": (0, "No product view recorded", "Unknown", "2021-01-05"),
    "i-1": (2, None, "Email", "2021-01-05"),
    "i-2": (1, "Cart addition in an earlier session", "Self-referral", "2021-01-05"),
    "j-1": (3, None, "Unknown", "2021-01-05"),
    "l-1": (0, None, "Unknown", "2021-01-05"),
    "m-1": (0, None, "Organic Search", "2021-01-05"),
    "n-1": (1, None, "Unknown", "2021-01-05"),
    "o-1": (3, "Steps recorded in another order", "Unknown", "2021-01-05"),
    "k-1": (4, "Every step in order", "Unknown", "2021-01-05"),
}
USERS = 16
PURCHASES = {"Valid transaction": 7, "Repeated transaction": 2, "ID shared by several customers": 2, "No usable transaction ID": 3}
REVENUE = 110 + 50 + 50 + 50 + 20 + 30 + 40 + 40 + 25 + 26 + 15        # T4 once, both customers of T5, both purchases without an ID
VALID_REVENUE = 110 + 50 + 50 + 50 + 25 + 26 + 15                      # T1, T2, T3, T4, T6, T7, T8
VALID_TRANSACTIONS = 7
# product: (sessions with product page view, sessions with cart addition, sessions with purchase, viewed and bought, units, revenue)
PRODUCTS = {
    "Hoodie": (2, 2, 7, 1, 9, 100 + 50 + 50 + 50 + 20 + 30 + 80),
    "Mug": (1, 4, 2, 0, 2, 25),
    "Bag": (1, 1, 1, 1, 1, 25),
    "Google F/C Long Sleeve Tee Ash": (1, 1, 1, 1, 1, 26),
    "Unknown product": (0, 0, 1, 0, 0, 0),
}
# session: channel if a source from any moment were accepted, where that differs from the landing page rule
CHANNEL_ANY_TIME = {"l-1": "Referral", "m-1": "Google Ads"}
SOURCE_TIMING = {"l-1": "During or after checkout", "m-1": "On the landing page", "f-1": "No source in the session"}
