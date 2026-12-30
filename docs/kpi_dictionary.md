# KPI dictionary

"Grain" is the level at which the figure is calculated before it is added up. Every KPI follows the filters on its page.

| KPI | Definition | Grain | Missing values |
|---|---|---|---|
| **Traffic** | | | |
| Users | Different `user_pseudo_id` | User. Cannot be added up over days or channels | None in this data. Would be left out |
| Sessions | Different user and session ID | Session | None in this data. Would be left out |
| Events | All events | Event | |
| **Conversion** | | | |
| Purchasing sessions | Sessions with at least one purchase event | Session | Purchases without a session would be counted apart. There are none |
| Session conversion rate | Purchasing sessions ÷ sessions | Session | |
| 95% interval | Wilson interval of the session conversion rate | Session | Blank without sessions |
| **Revenue** | | | |
| Recorded revenue | Purchase revenue in USD, each repeated transaction once | Purchase | A missing amount adds nothing |
| Average order value | Revenue of valid transactions ÷ valid transactions | Transaction | Purchases without a usable ID are left out of both. Blank before 11 November |
| Revenue per session | Recorded revenue ÷ sessions | Session | |
| Revenue per user | Recorded revenue ÷ users | User | |
| Revenue change by cause | Change against the month before, split into traffic, conversion and revenue per purchasing session (logarithmic mean method). The parts add up exactly. Revenue per purchasing session is recorded revenue ÷ purchasing sessions, not the average order value | Month | Blank for the first month |
| **Acquisition** | | | |
| Sessions, conversion and revenue by channel | The KPIs above by session channel or first-user channel | Session, user | Sessions without a source are Unknown |
| **Engagement** | | | |
| Product interactions | `view_item` events, lists included | Event | Missing on many product pages |
| Product detail page views | Page views with a product name as the title | Event | |
| Cart additions | `add_to_cart` events | Event | Not tracked before 16 November |
| Checkout starts | `begin_checkout` events | Event | |
| **Funnel** | | | |
| Stage conversion | Sessions at a stage ÷ sessions at the stage before, in order | Session | From 26 November only |
| Not reaching the stage | Sessions at the stage before without a recorded event for this stage. An upper limit for abandonment | Session | Includes missing tracking |
| Ordered funnel conversion rate | Sessions that complete every stage in order ÷ sessions | Session | From 26 November. The full-period rate is shown apart |
| **Scenario (not a forecast)** | | | |
| Extra completions | Extra sessions that complete the ordered funnel if one step improves and later steps stay the same | Session | From 26 November only. Not necessarily extra sales |
| Potential revenue | Extra completions × average order value from 26 November. Assumes that every completion is a new purchasing session, that each adds one transaction, and that the average order value stays the same | Session | From 26 November only |
| **Products** | | | |
| Units purchased, product revenue | Product lines of counted purchases | Product line | Lines without a name are "Unknown product" |
| View-to-purchase rate | Sessions that opened the page and bought the product ÷ sessions that opened the page | Session and product | Blank without page views |
| Cart-to-purchase rate | Sessions that added and bought the product ÷ sessions that added it | Session and product | From 26 November. Cart events without a product name are left out |
| **Data quality** | | | |
| Missing identifiers | Events without user, session or transaction ID | Event | |
| Repeated transactions | Later purchase events with the same transaction ID and customer | Event | |
| Unknown acquisition sources | Sessions without a usable source on the landing page | Session | |
| Inconsistent events | Sessions with a later step but not the one before it | Session | |
| Tracking coverage | Sessions with a page and its event ÷ sessions with the page | Session | For the basket, a low share is normal: people open it without adding anything |

The definition of each measure in DAX is in [DAX measures](dax_measures.md).
