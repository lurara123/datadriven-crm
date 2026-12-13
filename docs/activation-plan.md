# Activation plan · Aguja Negra

All audiences are built live in the CRM (*Segments* screen). Consent and a usable address for the channel are enforced in the database at the bottom of every query, with no switch to turn them off. Counts below are from 13 Dec 2026 and change as the calendar moves.

## Segment 1 · Touch-up window (brief: "product with a known replacement cycle")

- **Rule:** a studio tattoo session 28–90 days ago, and no touch-up since. Channel: email.
- **Rule JSON:** `{"channel":"email","touchup_due":true}`
- **Live count:** 12 people (20 match the rule, 8 removed for no email consent or no usable email).
- **Action:** "Your tattoo has healed, book your free touch-up with [artist]". It uses the artist they already know. It is the easiest booking the studio will ever get, and it protects the work's quality.

## Segment 2 · Consented prospects who never got tattooed (brief: "prospect with consent who never bought")

- **Rule:** lifecycle = prospect (consultation, shop purchase or nothing, but no tattoo). Channel: email.
- **Rule JSON:** `{"channel":"email","lifecycle":["prospect"]}`
- **Live count:** 58 people (95 match, 37 removed for no consent or address).
- **Action:** conversion sequence. This is the only audience where a first-tattoo incentive (for example, the consultation deposit taken off the first session) is justified.

## Also saved

- **Flash walk-ins with no email (WhatsApp):** 27 people. Identity capture: "Get early access to the next flash day: leave us your email."
- **Top 10% by value:** 18 people. No discount: early access to a guest artist's books.
- **First tattoo 30–60 days ago, no second:** 4 people. This is the audience for the journey below.

## Journey trigger · "First tattoo, no second" (onboarding)

| | |
|---|---|
| **Event that starts it** | A first tattoo (studio session or flash) is recorded, i.e. `tattoo_visits` goes from 0 to 1. The person enters on day 30 after that tattoo. |
| **Who enters** | Lifecycle = first_timer, first tattoo 30–60 days ago, **email consent and a usable email** (saved segment "First tattoo 30–60 days ago, no second"). |
| **Who is excluded** | Anyone without current consent (enforced by the CRM). Anyone who books a second session or consultation during the journey (they leave at once). Merged (dead) IDs (enforced). Specified but not built yet: anyone with an open identity review (`open_reviews > 0` in `contact_360`), so we never email a possibly wrong merge. |
| **Sequence** | Day 30: aftercare check and photo request. Day 45: "ideas for your next piece" with their artist's style. Day 60: priority slot in their artist's next opening. |
| **Control group** | 10% hold-out, chosen by `contact_id mod 10 = 0`. This is fixed and reproducible, so the same person is always in the same group. The hold-out gets nothing. |
| **How we know it worked** | Share of people who book a second tattoo within 120 days of the first: treated vs control. Secondary: unsubscribe rate. If treated ≤ control after ~3 months of entries, we stop it. |

We do not send anything: the CRM produces the audience and the CSV (contact ID, first name, channel, address). Spend, history and other addresses are left out of the export on purpose. A campaign does not need them, and every extra column is a leak risk.
