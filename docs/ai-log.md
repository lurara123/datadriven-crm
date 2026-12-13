# AI log

> ✏️ **Lucía: this is a draft of what actually happened. Rewrite it in your own words, and write the last section yourself.**

**Tool used:** Claude (Anthropic), in one long working session. It wrote all of the code: the SQL, the data generator and the Next.js screens. It also wrote first drafts of these documents. I chose the business and checked the decisions and numbers, *[edit: say what you checked]*, and I did the accounts, the deployment and the video.

## What I asked for and got straight away
- The three messy CSV files, with a written list of the defects injected (the answer key in `data/_truth/defects.md`).
- Normalisation functions that return NULL instead of guessing, with 23 unit tests (`supabase/tests/normalisation_tests.sql`). All pass.
- The resolution routine. It is idempotent: the second run processed 0 rows and created 0 contacts.

## What it got confidently wrong, and how it was caught
1. **The guide's own pass 3 would merge families.** Following the technical guide literally ("same phone, different emails: merge and flag"), the two households in our data (parent and child sharing a phone, different names, different emails) would have become one person, mixing their consent. This was spotted while designing the rule against the list of injected defects, before any code ran, and the answer key later confirmed that both households stay separate. Fix: pass 3 only merges if the first names agree, and otherwise sends the pair to review. Pass 2 also only attaches a phone-only row if that phone belongs to exactly one person.
2. **An audience of zero that looked like a working feature.** The first version of the fake data had almost no activity in the last three months. The "first tattoo 30–60 days ago" segment ran without errors but returned **0 people**, and the screen would have shown "0" as if that were a finding. Caught by reading every segment count before building the screens. Fix: the generator now adds a cohort of 24 recent first-timers.
3. **A wrong assumption about my computer.** The setup instructions said to install GitHub Desktop. The download didn't run on my Mac, because it is an Intel Mac and the default download is for Apple-chip Macs. *[edit: what you did instead]*
4. **The segment builder would have lost my typing.** The first draft remounted the form on every change, which would have reset a number field after each keystroke. Caught on review, before it was deployed.

## What was written or fixed by hand
- *[edit: e.g. the business paragraph on the home page, rewritten in my words; anything you changed]*

## The gap between the rule and the answer key
The CRM says 331 people; the answer key says 315. Rather than accept the number, we listed every real person the rule split (19) and every contact that mixes two people (3). Each one falls into a category we can explain (see `docs/data-model.md`). None of them is a bug.

## One thing I now understand that I did not before
*[Lucía: write this yourself, in two or three sentences.]*
