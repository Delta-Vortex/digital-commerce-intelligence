# Business rules

## Users and sessions

| Item | Rule |
|---|---|
| User | `user_pseudo_id`. It identifies a browser or device, not a person |
| Session | `user_pseudo_id` plus the event parameter `ga_session_id`. The session number alone is not unique |
| Session date | The day of the first event, in UTC. A session that continues after midnight stays one session |
| Device, country | One value per session in this data |
| New visitor | `ga_session_number` is 1. Every later session is returning |

Every event has a user and a session. Events without them would be left out of sessions and shown on the data quality page.

## Acquisition

Two views that answer different questions:

| | Session channel | First-user channel |
|---|---|---|
| Question | How did this visit start? | How did the visitor first find the shop? |
| Source | Event parameters `source`, `medium`, `gclid` and `dclid` | The `traffic_source` record |
| Rule | Only what is recorded **before the second page view** | The value in the earliest session of the user in the data |

Rules for the session channel, in this order:

1. A Google Ads click ID (`gclid`) on the landing page: **Google Ads**. The value is removed in this dataset, but the parameter is present.
2. A Display & Video 360 click ID (`dclid`): **Display**.
3. The first source on the landing page that is not the shop itself: Organic Search, Direct, Google Ads (`cpc`), Referral, Affiliate, Email, or Display for Google's ad servers.
4. Only the shop itself as the source: **Self-referral**. This is usually a visit that continues after a break, or a tracking fault.
5. No source, or one that Google replaced by `<Other>` or `(data deleted)`: **Unknown**.

A source that first appears later in the visit is not used. 15,454 sessions have both an organic source and a Google Ads click ID. They count as Google Ads, as in Google Analytics.

**CAC, ROAS and profitability are not calculated**, because the data has no advertising costs.

## Ordered funnel

Session > Product interaction (`view_item`) > Cart addition > Checkout start > Purchase

- A stage is reached by an event **at or after** the moment the stage before it was reached, in the same session.
- **Equal times count as in order.** Events are often sent together and share one timestamp.
- **Out-of-order events** do not count, but a later event of the same kind does. View, checkout, cart, checkout reaches the checkout stage.
- **A missing stage stops the path.** The session counts up to the last stage it reached in order.
- A stage can therefore never be larger than the one before it.

`view_item` also fires on category lists, so the stage is called **product interaction**, not product view.

### Comparable period

| Dates | Cart tracking |
|---|---|
| 1 to 15 November | None, apart from a few events in sessions that started on 1 November |
| 16 to 25 November | On some days |
| From 26 November | Every day |

The comparable period starts on the first full day after the last day without cart events. The pipeline finds this date from the data. **A missing event is not treated as a customer who left.**

## Conversion rates

| Rate | Definition |
|---|---|
| Session conversion rate (headline) | Sessions with a purchase event ÷ all identifiable sessions |
| Ordered funnel conversion rate | Sessions that complete every stage in order ÷ all identifiable sessions |

A purchasing session stays in the headline rate even if earlier steps were not recorded.

## Purchases and revenue

| Status | Rule | Recorded revenue | Average order value |
|---|---|---|---|
| Valid transaction | First event of a transaction ID that belongs to one customer | Yes | Yes |
| Repeated transaction | A later event with the same ID and customer | **No** | No |
| ID shared by several customers | The same ID with different customers and amounts, so it does not identify one order | Yes | No |
| No usable transaction ID | Missing or `(not set)` | Yes | No |

- Average order value uses the same purchases for the revenue and the number of orders.
- 10.0% of recorded revenue has a missing or unusable ID.
- 20 purchases without an ID look like repeats: same session, products and amount. They cannot be proven, so they stay in revenue ($560) and are reported.
- 450 purchases have no amount. The session counts as purchasing. No amount is estimated.
- Amounts are in USD. The data has no refund events, so refunds cannot be deducted.

## Products

- **The product name is the key.** One product has several IDs, and the IDs on shop pages and orders differ.
- **Product page view:** a page view whose title is a product name. `view_item` is not used, because it is missing on many product pages and also fires on lists.
- **Cart addition of a product:** cart events repeat the products listed on the page. Only the product with a quantity was added. 36% of cart events name no product and are left out of product figures.
- **Rates** compare within one session: of the sessions that opened the page or added the product, the share that bought it.
- **Categories:** the most frequent product type. Sale, New, Shop by Brand and Campus Collection describe a promotion, not a product.

### Matching product names

Some names differ between product pages, lists and orders. The list is in `sql/pipeline/02_ref_product.sql`.

| Name on orders | Displayed name | Evidence |
|---|---|---|
| Google F/C Longsleeve Charcoal | Google F/C Long Sleeve Tee Charcoal | Most frequent cart product in the same sessions |
| Google F/C Longsleeve Ash | Google F/C Long Sleeve Tee Ash | Most frequent cart product in the same sessions |
| Womens Google Striped LS | Google Women's Striped L/S | Most frequent cart product in the same sessions |
| Unisex Google Jumbo Print Tee White | Google Jumbo Print Tee White | In the cart in both sessions that bought it |
| Google Unisex Eco Tee Black | Google Eco Tee Black | Most frequent cart product, same full price |
| Unisex Google Pocket Tee Grey | Google Pocket Tee Grey | Name and same full price. Carts are not conclusive |
| Youth Jumbo Print Tee White | Google Youth Jumbo Print Tee White | Name and same price. Carts are not conclusive |

The other pairs are page titles and spellings, such as "Android Iconic Sock" and "Android Iconic Socks". Google Summer19 Crew Grey and Google Crew Grey are **not** matched, because the evidence is too weak.
