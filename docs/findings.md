# Executive summary and recommendations

Obfuscated sample data, 1 November 2020 to 31 January 2021. Not verified commercial performance of Google. Funnel figures start on 26 November, when cart tracking is in place.

## In short

Of 360,129 sessions, 4,848 (1.35%) include a purchase, for $340,859 in recorded revenue. The most promising place to work on is between cart and checkout. Before that, the tracking needs repair, because several questions cannot be answered with certainty today.

## BQ-001 Executive performance

| Month | Sessions | Conversion | Revenue | Change | From traffic | From conversion | From revenue per purchasing session |
|---|---:|---:|---:|---:|---:|---:|---:|
| November | 108,401 | 1.49% | $124,895 | | | | |
| December | 133,351 | 1.59% | $159,084 | +$34,189 | +$29,270 | +$8,579 | -$3,660 |
| January | 118,377 | 0.94% | $56,880 | -$102,204 | -$11,836 | -$51,782 | -$38,585 |

- **Growth in December came mostly from traffic**, not from better conversion. Revenue per purchasing session fell slightly.
- **Revenue per purchasing session** is recorded revenue divided by sessions with a purchase. It is not the average order value, which uses only valid transaction IDs.
- **January revenue is understated.** 232 of the 282 purchase events from 26 January have no amount, which also lowers revenue per purchasing session.
- **January conversion did fall**, and it also fell without Google Ads traffic: from 1.89% to 1.21%. The end of the holiday season is a likely reason, but three months of data cannot show it.
- **Returning visitors generate the most value**: 27% of sessions and 67% of revenue, at $2.31 per session against $0.43 for new visitors.

## BQ-002 Marketing acquisition

| Session channel | Sessions | Conversion | 95% interval | Revenue per session |
|---|---:|---:|---:|---:|
| Unknown | 105,147 | 1.26% | 1.19% to 1.32% | $0.89 |
| Organic Search | 84,550 | 1.58% | 1.49% to 1.66% | $1.02 |
| Google Ads | 66,471 | 0.36% | 0.32% to 0.41% | $0.25 |
| Direct | 35,254 | 0.55% | 0.48% to 0.63% | $0.40 |
| Self-referral | 32,092 | 2.27% | 2.11% to 2.44% | $1.85 |
| Referral | 25,825 | 3.91% | 3.68% to 4.15% | $2.68 |
| Display | 9,303 | 0.00% | 0.00% to 0.04% | $0.00 |
| Affiliate | 1,289 | 0.16% | 0.04% to 0.56% | $0.13 |
| Email | 198 | 11.62% | 7.87% to 16.83% | $8.38 |

- **Referral has the highest conversion of the large channels**, but Google hides the name of its largest source.
- **High traffic does not become purchases** for Google Ads, Direct and Display.
- **Email is promising but tiny.** 23 purchasing sessions are too few for a plan.
- **First-user channel says little.** Its conversion rates lie between 1.26% and 1.79%, much closer together than for the session channel.
- **Within a channel, there is insufficient evidence of a meaningful difference between devices.**

### Effect of the attribution rule

Sources that first appear after the landing page are no longer used. This affects 27,187 sessions.

| Channel | Before | After |
|---|---:|---:|
| Referral | 4.17% | 3.91% |
| Self-referral | 2.44% | 2.27% |
| Organic Search | 1.76% | 1.58% |
| Direct | 0.84% | 0.55% |
| Google Ads | 0.41% | 0.36% |
| Unknown | 0.41% | 1.26% |

The first suspicion was that checkout pages add a source. That is **not** the main cause: only 12 sessions got their first source during or after checkout. Most late sources appear in longer visits before checkout, and longer visits convert more often. Accepting them made the unattributed sessions look worse than they are.

## BQ-003 Conversion funnel

| Stage | Sessions | From the stage before | Tracking |
|---|---:|---:|---|
| Sessions | 271,105 | | Complete |
| Product interaction (`view_item`) | 55,498 | 20.5% | Missing on many pages |
| Cart addition | 14,559 | 26.2% | From 26 November, may have gaps |
| Checkout start | 5,179 | 35.6% | Complete from 26 November |
| Purchase | 2,738 | 52.9% | Complete from 26 November |

- **Ordered funnel rate:** 1.01% from 26 November, and 0.79% over all dates. The second is too low, because the cart step was not tracked at first.
- **The largest drop on paper** is from session to product interaction, 215,607 sessions or 79.5%. It cannot be trusted: `view_item` is recorded on only 58% of the sessions that opened a product page.
- **The largest well-supported loss** is from cart to checkout. In the ordered funnel from 26 November, 64.4% of sessions that reach the cart stage do not reach checkout.
- **Page counts support looking at this stage.** 62% fewer sessions open the checkout page than the basket page. This compares two page totals and does not show how many sessions left their cart.
- **Devices:** there is insufficient evidence of a meaningful difference. This does not show that they perform the same.
- **Over time**, cart to checkout moved between 25% and 41% per week, with the lowest values around New Year. Changes in the first two steps are not interpreted, because their tracking changed at the same time.
- **887 purchasing sessions fall outside the ordered funnel**, mostly because no cart addition was recorded in the session. They count in the session conversion rate.

## BQ-004 Product performance

- **Apparel makes 63% of product revenue.** The best sellers are Google Zip Hoodie F/C ($13,152), Google Crewneck Sweatshirt Navy ($9,878) and Super G Unisex Joggers ($9,163).
- **Much interest, few purchases: Google Dino Game Tee.** 19,607 sessions opened its page and 0.25% bought it, against 2.7% for the average product. 95% of these sessions are first visits.
- **Often in the cart, seldom bought: YouTube Twill Sandwich Cap Black.** 1,851 sessions added it and 59 of them bought it. 1,585 of the additions come from sessions without a known source, mostly within four weeks. **This may be automated traffic** and should be checked before it is treated as lost sales.
- **Apparel has the lowest rates of the categories**, 2.2% from page to purchase and 11.6% from cart to purchase. It is also the largest category, so it offers the most room for improvement.
- **Products without any purchase** may be sold under a name that differs from the displayed one.

## BQ-005 Recommendations

| # | Opportunity | Evidence | Segment | Potential | Limitation | Next action | KPI |
|---|---|---|---|---|---|---|---|
| 1 | Repair the measurement | 29% unknown channel, 10% of revenue without a usable ID, view_item gaps, late January amounts missing. | All reporting | Enables decisions. No direct revenue claimed | The cause is in the tag setup, which is not in the data | Audit the tags, exclude self-referrals, alert on gaps | Tracking coverage, unknown share |
| 2 | Get more carts to checkout | 64.4% of sessions at the cart stage of the ordered funnel do not reach checkout. Page counts support looking here. | 14,559 sessions that reached the cart stage in order | +5 points: 385 completions, $26,524 potential* | Some visitors use the cart as a wish list. One product with odd traffic inflates the carts | Test the basket page: visible shipping cost, clear button, guest checkout | Checkout rate |
| 3 | Help started checkouts finish | 47% of sessions at the checkout stage of the ordered funnel do not purchase. | 5,179 sessions that reached checkout in order | +5 points: 259 completions, $17,847 potential* | The data does not say why they stop | Record form errors and failed payments, then fix them | Purchase step rate |
| 4 | Review Google Ads targeting | Converts at 0.36% (0.32% to 0.41%) against 1.57% for the rest. | 66,471 Google Ads sessions, 95% new visitors | Not calculated: there is no cost data | 89% are identified by click ID only. Ads may serve awareness | Add cost data, then compare campaigns and landing pages | Conversion rate and cost per purchase |
| 5 | Study the Dino Game Tee page | 19,607 sessions opened it. 0.25% bought it, against 2.7% for the average product. | 95% are new visitors | Not calculated: visitors may only be curious | Many may come for the game, not for a shirt | Check which searches lead here, and test links to related products | View-to-purchase rate |
| 6 | Test e-mail to past visitors | Returning visitors convert at 3.10%, new visitors at 0.68%. E-mail: 11.6% (7.87% to 16.83%). | 98,891 returning sessions, 198 from e-mail | Not calculated: the e-mail sample is too small | People who return or subscribe already have an interest | Run a test with a control group that gets no e-mail | Extra purchases against the control group |

*Scenario, not a forecast: 26 November to 31 January, 5 percentage points better at one step, with the later steps unchanged. Nothing in the data shows that a change would reach this improvement. The report lets the reader choose the step and the size.

The scenario counts extra completions of the ordered funnel. **An extra completion is not necessarily an extra sale**, because some customers already buy outside the ordered funnel. The amount in dollars assumes that:

1. every extra completion is a genuinely new purchasing session,
2. each one adds one transaction,
3. the average order value stays the same.

If some of these customers would have bought anyway, the real gain is smaller. See [assumptions and limitations](assumptions_and_limitations.md#scenario).

**No recommendation is made for device or region.** There is insufficient evidence of a meaningful difference in conversion (p = 0.14 and p = 0.68). This does not prove that the groups perform the same.
