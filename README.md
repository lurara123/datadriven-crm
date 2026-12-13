# Aguja Negra · DataDriven CRM

**Live CRM:** _paste your vercel.app link here_ · **Author:** Lucía Rodriguez · All data is invented.

## The business and its problem

Aguja Negra is an invented tattoo studio in Madrid with four resident artists. Its customers come back: a first small piece, a bigger one a year later, a touch-up, a walk-in at a flash day. Each visit lands in a different place. The **booking app** knows people by email and phone. The **online aftercare shop** knows them only by email. The **paper flash-day sheets** have just a name and a mobile number. So the studio cannot answer simple questions: who is due a touch-up, who came to a flash day and never booked, and how many of its "customers" it is legally allowed to email. It counts the same person two or three times and remembers none of them.

This CRM gives every person **one ID, minted by the CRM**. Everything they did, from every source, hangs off that ID.

## The model in one picture

```mermaid
erDiagram
  CONTACT ||--o{ CONTACT_SOURCE_LINK : "resolved from"
  CONTACT ||--o{ INTERACTION : "did"
  CONTACT ||--o{ CONSENT_EVENT : "said yes/no"
  CONTACT ||--o{ CONTACT_IDENTIFIER : "is found by"
  CONTACT |o--o{ CONTACT : "merged_into"
  CONTACT_SOURCE_LINK }o--|| SOURCE_BOOKINGS : "row"
  CONTACT_SOURCE_LINK }o--|| SOURCE_SHOP : "row"
  CONTACT_SOURCE_LINK }o--|| SOURCE_FLASH : "row"
```

Details are in [docs/data-model.md](docs/data-model.md).

## The identity rule in five lines

1. **Same email** (after trimming and lower-casing): same person, merged automatically.
2. **No email, same phone** (written as +34XXXXXXXXX): same person, but only if that phone belongs to exactly one person.
3. **Same phone, different emails**: merged and flagged *if the first names agree*. If the names differ, it is refused, because that is a family sharing a phone.
4. **Same name only**: **never merged**. The pair goes to a review queue for a human.
5. **Nothing matched**: the row becomes its own person, and we count it.

**Result:** 670 rows arrived, of which 15 were exact duplicates. Of the 655 distinct rows, 343 created a person, 249 attached on email and 63 on phone. Then 12 people were merged on a shared phone (flagged), 2 shared phones were refused as households, and 28 same-name pairs wait for review. **That leaves 331 real people.** Checked against the generator's answer key (315 real people), every difference is explained in the data model page.

## The six quality numbers (live on the *Data quality* screen)

| Number | Value | Share |
|---|---|---|
| Contacts with a usable email | 248 of 331 | 74.9% |
| Contacts with email consent (and a usable email) | 160 of 331 | 48.3% |
| Duplicate records found and merged | 324 of 655 rows | 49.5% |
| Source rows that could not be matched (no usable email or phone) | 8 of 655 rows | 1.2% |
| Contacts with no interaction in 24 months | 121 of 331 | 36.6% |
| Contacts reachable on no channel | 141 of 331 | 42.6% |

Figures were taken on 13 Dec 2026. Numbers 5 and 6 and the lifecycle stages move with the calendar, because they are computed live.

**What the studio should do about it:** 42.6% of the people we hold cannot be contacted on any channel. The flash days are the main leak, since paper sheets have no email field. Adding an email box and a clear consent tick to the flash-day sheet is the cheapest fix in the whole business.

## Activation

Five segments are saved as rules (not lists). The two required ones are **Touch-up window** and **Consented prospects who never got tattooed**. The journey trigger is "first tattoo, no second". See [docs/activation-plan.md](docs/activation-plan.md).

## What I would build next

- A screen where staff accept or reject review-queue pairs, with an "undo merge" button. The link table already makes that possible.
- An email box and consent tick on the flash-day sheet, plus a QR code that opens a sign-up form.
- A nightly re-run of the identity rule as new bookings arrive.

## How it is built

Next.js on Vercel, with a Supabase (Postgres) database. All the business logic is SQL in [`supabase/`](supabase), run in this order: `01_schema.sql` → `02_logic.sql` → `03_seed.sql` → `04_run.sql`. The fake data comes from [`scripts/generate_data.py`](scripts/generate_data.py), and the answer key is in [`data/_truth`](data/_truth). AI use is declared in [docs/ai-log.md](docs/ai-log.md).
