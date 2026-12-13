# Data model · Aguja Negra CRM

**A customer is one human being**, prospect or tattooed, in one `contact` table split by a computed lifecycle stage. Each person gets a `contact_id` **minted by the CRM** that never changes. Email and phone only help us *find* someone. They are never the key.

```mermaid
flowchart LR
  B["source_bookings<br/>booking_id · name · email · phone"]
  S["source_shop<br/>order_id · email only"]
  F["source_flash<br/>sheet_id · name · mobile, no email"]
  L["contact_source_link<br/>source_name + source_row_id (unique)<br/>match_method · match_score"]
  C["contact<br/>contact_id PK (minted)<br/>email_norm · phone_norm · name<br/>merged_into → contact"]
  I["interaction<br/>occurred_at · type · amount_eur"]
  E["consent_event<br/>channel · granted · recorded_at"]
  D["contact_identifier<br/>every email / phone seen"]
  B --> L
  S --> L
  F --> L
  L -- "many : 1" --> C
  C -- "1 : many" --> I
  C -- "1 : many" --> E
  C -- "1 : many" --> D
  C -. "merged_into" .-> C
```

| Table | One row is |
|---|---|
| 3 × `source_*` | a row exactly as it arrived (never cleaned in place) |
| `contact_source_link` | source row → person + the rule used. The only path from a source to a person, so every merge can be explained and undone |
| `contact` | one person. A merged ID is kept, with `merged_into` pointing at the survivor |
| `interaction`, `consent_event` | a dated event. The latest consent answer per channel wins |
| `segment` | an audience **rule** (JSON), re-run live each time it is opened |

Lifecycle, recency, frequency and value are **computed** in the view `contact_360`, never typed in.

**Identity rule:** 670 rows arrive. After removing 15 exact duplicates, the 655 distinct rows resolve to **331 people**.

| Pass | Rule | Decision | Count |
|---|---|---|---|
| 1 | same cleaned email | merge automatically | 249 rows |
| 2 | no email, same cleaned phone owned by one person only | merge automatically | 63 rows |
| 3 | same phone, different emails | same first name: merge + flag. Different names: refuse (household) | 12 merged · 2 refused |
| 4 | same name only | **never merge**, send to human review | 28 pairs |
| 5 | nothing matched | its own contact, counted | 148 people |

**Against the answer key (315 real people):** 19 stay split for lack of evidence (8 phones in the name box, 5 with no shared identifier, 4 new phone numbers in review, 2 bookings without email). 3 shared family emails are flagged.
