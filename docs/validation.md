# Validation

## 1. Independent calculation in Python

`scripts/validate.py` reads the source again and applies the rules in plain Python (`scripts/reference.py`). It shares no code with the SQL. The SQL joins tables stage by stage. The Python walks through each session once, event by event.

| Check | Matching |
|---|---:|
| Sessions with a funnel event | 77,317 of 77,317 |
| Last funnel stage reached in order, per session | 77,317 of 77,317 |
| Number of funnel events, per session | 77,317 of 77,317 |
| Purchase status, per event | 5,692 of 5,692 |
| Revenue, valid transactions, units and product revenue | 6 of 6 totals |
| Sessions, events, start date and channel, for 1 in 20 users | 17,999 of 17,999, each |
| Sessions that cross midnight, for 1 in 20 users | 45 of 45 |
| All source events and users are in the session table | 4,295,584 events, 270,154 users |

This shows that both calculations apply the same rules. It does not show that the rules are the only sensible ones. The reasons are in [business rules](business_rules.md).

## 2. Power BI against BigQuery

The DAX query "Reconciliation export" calculates the measures by month, week, channel, device, visitor type, continent, product, category and combinations of these, plus every funnel stage and scenario. `scripts/reconcile.py` reads the reporting tables from BigQuery and writes each measure again in Python.

**9,184 of 9,184 figures match.** The result per group is in [power_bi_reconciliation.csv](../validation/power_bi_reconciliation.csv).

Not compared are text measures, and helper measures that are tested through the measures that use them.

## 3. Report and filters

All six pages were opened in Power BI Desktop without errors in a visual. Six cases were tested in the live report against values calculated separately:

| # | Case | Result |
|---|---|---|
| 1 | No filter, default scenario | 385 extra completions, $26,524 |
| 2 | Checkout to purchase, 10 points | 518 extra completions, $35,694, funnel rate 1.20% |
| 3 | The same, Google Ads only | 27 extra completions, $1,884, funnel rate 0.32% |
| 4 | Google Ads on the funnel and product pages | 61,777 sessions, 174 completed funnels, product revenue $16,808. The filter carries over between pages |
| 5 | December, returning visitors | 35,396 sessions, 3.87% conversion, $112,377, order value $71.58 |
| 6 | November, returning visitors | Funnel uses only 5,655 sessions from 26 November. Rate 3.29%, against 0.69% over all dates |

## 4. Differences and chance

| Question | p-value | Conclusion |
|---|---:|---|
| Session conversion by device | 0.14 | Insufficient evidence of a meaningful difference |
| Session conversion by continent | 0.68 | Insufficient evidence of a meaningful difference |
| Ordered funnel by device | 0.29 | Insufficient evidence of a meaningful difference |

A high p-value does not prove that the groups perform the same. Similar rates also do not prove that these fields were scrambled.

## 5. Automated tests

73 tests.

| Area | Covers |
|---|---|
| Business rules | 19 hand-made sessions with results worked out by hand: order and equal times, midnight, repeated and shared transaction IDs, missing IDs and amounts, late sources, self-referrals, product lists, differing product names |
| Pipeline in BigQuery | The real SQL on the same sessions: channels, funnel, purchase status, products, date range, and that expanding products does not raise event, transaction or revenue totals |
| Exported tables | Unique keys, complete relationships, no stage larger than the one before, revenue agrees between tables, checkout and purchase tracking complete in the comparable period |
| Scenario and measures | Hand-calculated scenarios, the 100% limit, and a revenue change that is split completely |
| Statistics | Table values of the chi-square distribution |
| Repository | No credentials, user identifiers, e-mail addresses, personal folders or event-level files |

To check that the tests can fail, eight errors were planted in the SQL, one at a time: equal times refused, order ignored, repeats counted, shared IDs treated as repeats, sources from any page accepted, sessions dated on their last day, every listed product counted as added, and differing names not matched. The first run missed one of them, because no session had a purchase before its checkout start. That session was added, and all eight are now caught.

## Problems found and fixed

| Problem | Fix |
|---|---|
| Product page views came from `view_item`. The best-selling product had 22 | Product pages are recognised by the title of the page view: 3,698 |
| The category page "Lifestyle" counted as a product | Left out, with a test |
| Any source during the visit decided the channel | Landing page only |
| A variable had the name of a DAX function, so one table showed an error | Renamed |
| The product rankings listed products below their own threshold | Filtered |

## Known issue

The first refresh after opening the report sometimes stops with "A cyclic reference was encountered during evaluation". The table named in the message changes, and a second refresh works. Users of Power BI Desktop report the same behaviour with simple reports that have no such reference. An earlier change to the text tables did not prevent it. The figures are not affected.
