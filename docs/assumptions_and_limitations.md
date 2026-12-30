# Assumptions and limitations

## The data

- **Obfuscated sample.** Google replaced or removed values, so the figures do not show how the Google Merchandise Store performed. They cannot be compared with the Google Analytics demo account.
- **Three months, one holiday season.** Seasonal effects cannot be separated from other changes.
- **Users are browsers.** One person with two devices counts twice.
- **Consent, ad blockers and automated traffic** are not visible in the data.

## Tracking

| Limitation | Affected | How it is handled |
|---|---|---|
| Cart additions not tracked from 1 to 15 November, partly until 25 November | Cart step, ordered funnel | Comparable period from 26 November |
| `view_item` missing on 42% of product page sessions, from 13% to 54% per week | First two funnel steps | Marked in the report. Changes over time are not interpreted |
| Cart tracking may still have gaps after 26 November. The share of basket sessions with a cart addition fell from 64% to between 42% and 50% | Cart step | Not proof of a gap, because people open the basket without adding anything. Marked as uncertain |
| Order confirmations without a purchase event before 20 November | Purchases in early November | Not corrected. Complete afterwards |
| Transaction IDs missing until 11 November | Average order value | Blank until then |
| 232 of 282 purchases without an amount from 26 January | Revenue, order size | Marked. No amount is estimated |

Checkout start and purchase are recorded on practically every matching page from 26 November. Conclusions therefore rest on these two stages, supported by page views.

## Attribution

- **29% of sessions have an unknown channel**, and 9% have only the shop itself as their source. Channel results describe the remaining sessions, which may differ.
- **Google Ads depends on click IDs.** 89% of its sessions are recognised by the ID alone. A click ID may also stay in the browser from an earlier click.
- **Referral names are partly hidden.** The largest referral source is `<Other>`.
- **A channel's conversion rate is an association.** It does not show what more money for that channel would achieve.
- **First-user source changes** between sessions for 16% of users, which should not happen. The earliest session decides.

## Funnel

- **The funnel is within one session.** Someone who fills the cart today and pays tomorrow is not in the ordered funnel. 179 purchasing sessions show a cart addition in an earlier session.
- **"Not reaching a stage" is an upper limit for abandonment.** It includes missing events.
- **Page views as a cross-check** count sessions per page, not an ordered path.

## Statistics

- Intervals and tests treat sessions as independent. Several sessions of one user are not, so the real uncertainty is somewhat larger.
- The report has many comparisons. Some differences will look notable by chance.

## Scenario

The scenario raises one step by a chosen number of percentage points and keeps later steps and order value the same. In reality, extra visitors who are persuaded to continue may buy less often. It is an illustration of size, not a forecast.
