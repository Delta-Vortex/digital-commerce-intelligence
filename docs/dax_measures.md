# DAX measures

All measures are in the table `_Measures`. Hidden helper measures that only format a card are left out.

## Labels

| Measure | Definition | Expression |
|---|---|---|
| Data Notice | Shown on every page. | `"OBFUSCATED SAMPLE DATA from Google's public GA4 demo dataset, 1 November 2020 to 31 January 2021. Not verified commercial performance of Google."` |

## Traffic

| Measure | Definition | Expression |
|---|---|---|
| Sessions | Identifiable sessions: user ID plus session ID. | `COUNTROWS ( FactSession )` |
| Users | Different users. Cannot be added up over days or channels. | `DISTINCTCOUNT ( FactSession[user_id] )` |
| Events | All events in the sessions. | `SUM ( FactSession[events] )` |
| Share of Sessions | Share of the sessions of all channels, devices and visitor types, with the month and region filters kept. | `DIVIDE ( [Sessions], CALCULATE ( [Sessions], REMOVEFILTERS ( DimChannel ), REMOVEFILTERS ( DimFirstChannel ), REMOVEFILTERS ( DimVisitor ), REMOVEFILTERS ( DimDevice ) ) )` |
| Unknown Channel Share | Sessions without a source on the landing page, or with a source hidden by Google. | `DIVIDE ( CALCULATE ( [Sessions], KEEPFILTERS ( DimChannel[Channel] = "Unknown" ) ), [Sessions] )` |

## Conversion

| Measure | Definition | Expression |
|---|---|---|
| Purchasing Sessions | Sessions with at least one purchase event, also if earlier steps were not recorded. | `CALCULATE ( [Sessions], KEEPFILTERS ( FactSession[purchase_events] > 0 ) )` |
| Session Conversion Rate | Purchasing sessions divided by all identifiable sessions. The headline conversion rate. | `DIVIDE ( [Purchasing Sessions], [Sessions] )` |
| Conversion Low | Lower end of the 95% interval (Wilson). | `VAR n = [Sessions] VAR p = [Session Conversion Rate] + 0 VAR z = 1.959964 VAR middle = p + z * z / ( 2 * n ) VAR spread = z * SQRT ( p * ( 1 - p ) / n + z * z / ( 4 * n * n ) ) RETURN IF ( n > 0, ( middle - spread ) / ( 1 + z * z / n ) )` |
| Conversion High | Upper end of the 95% interval (Wilson). | `VAR n = [Sessions] VAR p = [Session Conversion Rate] + 0 VAR z = 1.959964 VAR middle = p + z * z / ( 2 * n ) VAR spread = z * SQRT ( p * ( 1 - p ) / n + z * z / ( 4 * n * n ) ) RETURN IF ( n > 0, ( middle + spread ) / ( 1 + z * z / n ) )` |
| Conversion 95% Interval | Where the conversion rate can plausibly lie, given the number of sessions. Overlapping intervals are no evidence of a difference. | `IF ( [Sessions] > 0, FORMAT ( [Conversion Low], "0.00%", "en-GB" ) & " to " & FORMAT ( [Conversion High], "0.00%", "en-GB" ) )` |

## Revenue

| Measure | Definition | Expression |
|---|---|---|
| Recorded Revenue | Purchase revenue in USD. Repeated events of one transaction count once. Purchases without an ID are included. | `SUM ( FactSession[revenue] )` |
| Revenue per Session | Recorded revenue divided by all sessions. | `DIVIDE ( [Recorded Revenue], [Sessions] )` |
| Revenue per User | Recorded revenue divided by different users (revenue per visitor). | `DIVIDE ( [Recorded Revenue], [Users] )` |
| Valid Transactions | Different transaction IDs that belong to one customer. | `SUM ( FactSession[valid_transactions] )` |
| Valid Transaction Revenue | Revenue of the valid transactions. | `SUM ( FactSession[valid_revenue] )` |
| Average Order Value | Revenue of valid transactions divided by the number of valid transactions. Both use the same purchases. | `DIVIDE ( [Valid Transaction Revenue], [Valid Transactions] )` |
| Share of Revenue | Share of the revenue of all channels, devices and visitor types, with the month and region filters kept. | `DIVIDE ( [Recorded Revenue], CALCULATE ( [Recorded Revenue], REMOVEFILTERS ( DimChannel ), REMOVEFILTERS ( DimFirstChannel ), REMOVEFILTERS ( DimVisitor ), REMOVEFILTERS ( DimDevice ) ) )` |
| Revenue per Purchasing Session | Recorded revenue divided by purchasing sessions. Falls when purchases arrive without an amount. | `DIVIDE ( [Recorded Revenue], [Purchasing Sessions] )` |

## Change from the month before

| Measure | Definition | Expression |
|---|---|---|
| Previous Month Revenue | Recorded revenue of the month before. | `VAR MonthBefore = EDATE ( MAX ( DimDate[month_start] ), -1 ) RETURN IF ( HASONEVALUE ( DimDate[Month] ), CALCULATE ( [Recorded Revenue], REMOVEFILTERS ( DimDate ), DimDate[month_start] = MonthBefore ) )` |
| Previous Month Sessions | Sessions of the month before. | `VAR MonthBefore = EDATE ( MAX ( DimDate[month_start] ), -1 ) RETURN IF ( HASONEVALUE ( DimDate[Month] ), CALCULATE ( [Sessions], REMOVEFILTERS ( DimDate ), DimDate[month_start] = MonthBefore ) )` |
| Previous Month Purchasing Sessions | Purchasing sessions of the month before. | `VAR MonthBefore = EDATE ( MAX ( DimDate[month_start] ), -1 ) RETURN IF ( HASONEVALUE ( DimDate[Month] ), CALCULATE ( [Purchasing Sessions], REMOVEFILTERS ( DimDate ), DimDate[month_start] = MonthBefore ) )` |
| Revenue Change | Recorded revenue minus that of the month before. | `IF ( NOT ISBLANK ( [Previous Month Revenue] ), [Recorded Revenue] - [Previous Month Revenue] )` |
| Change from Traffic | Part of the revenue change that comes from more or fewer sessions. The three parts add up to the revenue change. | `VAR EarlierRevenue = [Previous Month Revenue] VAR CurrentRevenue = [Recorded Revenue] RETURN IF ( EarlierRevenue > 0 && CurrentRevenue > 0, DIVIDE ( CurrentRevenue - EarlierRevenue, LN ( DIVIDE ( CurrentRevenue, EarlierRevenue ) ) ) * LN ( DIVIDE ( [Sessions], [Previous Month Sessions] ) ) )` |
| Change from Conversion | Part of the revenue change that comes from the share of sessions with a purchase. | `VAR EarlierRevenue = [Previous Month Revenue] VAR CurrentRevenue = [Recorded Revenue] RETURN IF ( EarlierRevenue > 0 && CurrentRevenue > 0, DIVIDE ( CurrentRevenue - EarlierRevenue, LN ( DIVIDE ( CurrentRevenue, EarlierRevenue ) ) ) * LN ( DIVIDE ( [Session Conversion Rate], DIVIDE ( [Previous Month Purchasing Sessions], [Previous Month Sessions] ) ) ) )` |
| Change from Revenue per Purchasing Session | Part of the revenue change that comes from revenue per purchasing session. Missing amounts also lower it. Not the average order value. | `VAR EarlierRevenue = [Previous Month Revenue] VAR CurrentRevenue = [Recorded Revenue] RETURN IF ( EarlierRevenue > 0 && CurrentRevenue > 0, DIVIDE ( CurrentRevenue - EarlierRevenue, LN ( DIVIDE ( CurrentRevenue, EarlierRevenue ) ) ) * LN ( DIVIDE ( [Revenue per Purchasing Session], DIVIDE ( EarlierRevenue, [Previous Month Purchasing Sessions] ) ) ) )` |

## Engagement

| Measure | Definition | Expression |
|---|---|---|
| Product Interactions | view_item events. Many come from category lists, not product pages. | `SUM ( FactSession[product_views] )` |
| Product Detail Page Views | Page views of a product page, recognised by the page title. Counted apart from view_item. | `SUM ( FactSession[product_page_views] )` |
| Cart Additions | add_to_cart events. Not tracked before 16 November and incomplete until 26 November. | `SUM ( FactSession[cart_additions] )` |
| Checkout Starts | begin_checkout events. | `SUM ( FactSession[checkout_starts] )` |

## Ordered funnel

| Measure | Definition | Expression |
|---|---|---|
| Comparable Sessions | Sessions from 26 November, when cart tracking is in place. | `CALCULATE ( [Sessions], KEEPFILTERS ( DimDate[is_cart_tracked] = TRUE () ) )` |
| Reached Interaction | Sessions from 26 November with a view_item event. | `CALCULATE ( [Comparable Sessions], KEEPFILTERS ( FactSession[funnel_step] >= 1 ) )` |
| Reached Cart | Sessions from 26 November with a cart addition at or after the product interaction. | `CALCULATE ( [Comparable Sessions], KEEPFILTERS ( FactSession[funnel_step] >= 2 ) )` |
| Reached Checkout | Sessions from 26 November with a checkout start at or after the cart addition. | `CALCULATE ( [Comparable Sessions], KEEPFILTERS ( FactSession[funnel_step] >= 3 ) )` |
| Completed Funnel | Sessions from 26 November with a purchase at or after the checkout start. | `CALCULATE ( [Comparable Sessions], KEEPFILTERS ( FactSession[funnel_step] >= 4 ) )` |
| Interaction Rate | Sessions with a product interaction divided by all sessions. view_item is missing on many pages. From 26 November. | `DIVIDE ( [Reached Interaction], [Comparable Sessions] )` |
| Cart Rate | Sessions that add to the cart divided by sessions with a product interaction. From 26 November. | `DIVIDE ( [Reached Cart], [Reached Interaction] )` |
| Checkout Rate | Sessions that start checkout divided by sessions that added to the cart. From 26 November. | `DIVIDE ( [Reached Checkout], [Reached Cart] )` |
| Purchase Step Rate | Sessions that buy divided by sessions that started checkout. From 26 November. | `DIVIDE ( [Completed Funnel], [Reached Checkout] )` |
| Ordered Funnel Conversion Rate | Sessions that complete every step in order divided by all sessions, from 26 November. | `DIVIDE ( [Completed Funnel], [Comparable Sessions] )` |
| Ordered Funnel Rate, Full Period | The same rate over all dates. Too low, because the cart step was not tracked at first. | `DIVIDE ( CALCULATE ( [Sessions], KEEPFILTERS ( FactSession[funnel_step] = 4 ) ), [Sessions] )` |
| Funnel Sessions | Sessions that reached the stage in order, from 26 November. | `SWITCH ( SELECTEDVALUE ( FunnelStage[stage_order] ), 0, [Comparable Sessions], 1, [Reached Interaction], 2, [Reached Cart], 3, [Reached Checkout], 4, [Completed Funnel] )` |
| Stage Conversion | Share of the sessions at the stage before that reached this stage. | `SWITCH ( SELECTEDVALUE ( FunnelStage[stage_order] ), 1, [Interaction Rate], 2, [Cart Rate], 3, [Checkout Rate], 4, [Purchase Step Rate] )` |
| Not Reaching Stage | Sessions at the stage before that have no recorded event for this stage. Includes missing tracking, so it is not the same as abandonment. | `SWITCH ( SELECTEDVALUE ( FunnelStage[stage_order] ), 1, [Comparable Sessions] - [Reached Interaction], 2, [Reached Interaction] - [Reached Cart], 3, [Reached Cart] - [Reached Checkout], 4, [Reached Checkout] - [Completed Funnel] )` |
| Not Reaching Stage % | Share of the sessions at the stage before without a recorded event for this stage. | `IF ( NOT ISBLANK ( [Stage Conversion] ), 1 - [Stage Conversion] )` |
| Purchases Outside the Funnel | Purchasing sessions from 26 November that miss a step or have another order. Counted in the session conversion rate. | `CALCULATE ( [Purchasing Sessions], KEEPFILTERS ( DimDate[is_cart_tracked] = TRUE () ) ) - [Completed Funnel]` |

## Products

| Measure | Definition | Expression |
|---|---|---|
| Product Page Sessions | Sessions that opened the product page. Counted once per product. | `SUM ( FactProduct[sessions_viewed] )` |
| Product Cart Sessions | Sessions that added the product to the cart, from 26 November. Cart events that do not name the product are left out. | `CALCULATE ( SUM ( FactProduct[sessions_added] ), KEEPFILTERS ( DimDate[is_cart_tracked] = TRUE () ) )` |
| Product Purchase Sessions | Sessions that bought the product. | `SUM ( FactProduct[sessions_bought] )` |
| Units Purchased | Units in counted purchases. | `SUM ( FactProduct[units] )` |
| Product Revenue | Revenue of the product lines in counted purchases. Close to recorded revenue, because amounts are rounded. | `SUM ( FactProduct[revenue] )` |
| View-to-Purchase Rate | Of the sessions that opened the product page, the share that bought the product in the same session. | `DIVIDE ( SUM ( FactProduct[sessions_viewed_and_bought] ), [Product Page Sessions] )` |
| Cart-to-Purchase Rate | Of the sessions that added the product to the cart, the share that bought it in the same session. From 26 November. | `DIVIDE ( CALCULATE ( SUM ( FactProduct[sessions_added_and_bought] ), KEEPFILTERS ( DimDate[is_cart_tracked] = TRUE () ) ), [Product Cart Sessions] )` |
| Purchases Below Average | Extra purchases if the product page converted like the average product. Used for ranking, not as a forecast. | `VAR AverageRate = CALCULATE ( [View-to-Purchase Rate], REMOVEFILTERS ( DimProduct ) ) VAR Gap = [Product Page Sessions] * AverageRate - SUM ( FactProduct[sessions_viewed_and_bought] ) RETURN IF ( [Product Page Sessions] >= 300 && Gap > 0, Gap )` |
| Cart Purchases Below Average | Extra purchases if carts with this product converted like the average cart. Used for ranking, not as a forecast. | `VAR AverageRate = CALCULATE ( [Cart-to-Purchase Rate], REMOVEFILTERS ( DimProduct ) ) VAR Gap = [Product Cart Sessions] * AverageRate - CALCULATE ( SUM ( FactProduct[sessions_added_and_bought] ), KEEPFILTERS ( DimDate[is_cart_tracked] = TRUE () ) ) RETURN IF ( [Product Cart Sessions] >= 100 && Gap > 0, Gap )` |

## Scenario

| Measure | Definition | Expression |
|---|---|---|
| Scenario Points | Chosen improvement in percentage points. 5 points if nothing is chosen. | `SELECTEDVALUE ( ScenarioImprovement[Improvement], 0.05 )` |
| Scenario Extra Completions | SCENARIO, not a forecast. Extra sessions that complete the ordered funnel from 26 November to 31 January if the chosen step converted better and later steps stayed the same. Not necessarily extra sales, because some customers already buy outside the ordered funnel. | `VAR Points = [Scenario Points] RETURN SWITCH ( SELECTEDVALUE ( ScenarioStep[step_order], 3 ), 2, [Reached Interaction] * MIN ( Points, 1 - [Cart Rate] ) * [Checkout Rate] * [Purchase Step Rate], 3, [Reached Cart] * MIN ( Points, 1 - [Checkout Rate] ) * [Purchase Step Rate], 4, [Reached Checkout] * MIN ( Points, 1 - [Purchase Step Rate] ) * 1 )` |
| Comparable Order Value | Average order value from 26 November. | `CALCULATE ( [Average Order Value], KEEPFILTERS ( DimDate[is_cart_tracked] = TRUE () ) )` |
| Scenario Potential Revenue | SCENARIO, not a forecast. Extra completions times the average order value. Assumes that every extra completion is a new purchasing session, that each adds one transaction, and that the average order value stays the same. | `[Scenario Extra Completions] * [Comparable Order Value]` |
| Scenario Step Rate Now | Current conversion of the chosen step. | `SWITCH ( SELECTEDVALUE ( ScenarioStep[step_order], 3 ), 2, [Cart Rate], 3, [Checkout Rate], 4, [Purchase Step Rate] )` |
| Scenario Step Rate Then | Conversion of the chosen step in the scenario. Never above 100%. | `IF ( NOT ISBLANK ( [Scenario Step Rate Now] ), MIN ( 1, [Scenario Step Rate Now] + [Scenario Points] ) )` |
| Scenario Funnel Rate | Ordered funnel conversion rate in the scenario. | `DIVIDE ( [Completed Funnel] + [Scenario Extra Completions], [Comparable Sessions] )` |
| Scenario Label | States which scenario is shown. | `"SCENARIO, NOT A FORECAST: """ & SELECTEDVALUE ( ScenarioStep[Step], "Cart to checkout" ) & """ improves by " & FORMAT ( [Scenario Points] * 100, "0" ) & " percentage points, 26 November to 31 January. Assumes that every extra completion is a new sale with one transaction and an unchanged average order value."` |

## Data quality

| Measure | Definition | Expression |
|---|---|---|
| Purchase Events | Purchase events as received. | `SUM ( FactPurchaseQuality[purchase_events] )` |
| Revenue Received | Revenue of all purchase events, repeats included. | `SUM ( FactPurchaseQuality[revenue_sent] )` |
| Revenue Counted | Revenue after removing repeated transactions. | `SUM ( FactPurchaseQuality[revenue_counted] )` |
| Purchases without an Amount | Purchase events without revenue. No amount is estimated. | `SUM ( FactPurchaseQuality[without_revenue] )` |
| Purchases without an Amount % | Share of purchase events without revenue. | `DIVIDE ( [Purchases without an Amount], [Purchase Events] )` |
| Revenue without a Usable ID % | Share of recorded revenue from purchases whose transaction ID is missing, unusable or shared by several customers. | `DIVIDE ( CALCULATE ( [Revenue Counted], KEEPFILTERS ( FactPurchaseQuality[Purchase status] IN { "No usable transaction ID", "ID shared by several customers" } ) ), [Revenue Counted] )` |
| Sessions on the Page | Sessions that opened the page. | `SUM ( StageCoverage[sessions_on_page] )` |
| Tracking Coverage | Share of the sessions on a page that also have the matching event. For the basket, a low share is normal: people open it without adding anything. | `DIVIDE ( SUM ( StageCoverage[sessions_with_event] ), [Sessions on the Page] )` |
| Attribution Sessions | Sessions under the chosen attribution rule. | `SUM ( AttributionCheck[sessions] )` |
| Attribution Conversion Rate | Session conversion rate under the chosen attribution rule. | `DIVIDE ( SUM ( AttributionCheck[purchasing_sessions] ), [Attribution Sessions] )` |
| Affected | Rows affected by the check. | `SUM ( DataQuality[affected] )` |
| Checked | Rows checked. | `SUM ( DataQuality[total] )` |
| Affected % | Share of the checked rows that are affected. | `DIVIDE ( [Affected], [Checked] )` |
