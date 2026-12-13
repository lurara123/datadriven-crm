# AI log

**Tool used:** Claude (Anthropic), Pro plan, in one long working session. Claude wrote all of the code: the SQL, the data generator and the Next.js screens. It also wrote first drafts of these documents. I chose the business from several options the AI proposed, because the tattoo studio interested me most personally. I did the accounts, the deployment steps, the video and its script. I checked the result on the live site:
- I opened contact #43 and compared how his name, email and phone were typed in each source row. I agreed the rows are one person.
- I opened the "Touch-up window" segment and downloaded its CSV. The row count matched the count on screen, and the file opened correctly.

## What I asked for and got straight away
- The three messy CSV files, with a written list of the defects injected (the answer key in `data/_truth/defects.md`).
- Normalisation functions that return NULL instead of guessing, with 23 unit tests (`supabase/tests/normalisation_tests.sql`). All pass.
- The resolution routine. It is idempotent: the second run processed 0 rows and created 0 contacts.

## What it got confidently wrong, and how it was caught
1. **The guide's own pass 3 would merge families.** Following the technical guide literally ("same phone, different emails: merge and flag"), the two households in the data (parent and child sharing a phone, with different names and emails) would have become one person, mixing their consent. This was spotted while designing the rule against the list of injected defects, before any code ran. The answer key later confirmed that both households stay separate. Fix: pass 3 only merges if the first names agree, and otherwise sends the pair to review. Pass 2 also only attaches a phone-only row if that phone belongs to exactly one person.
2. **An audience of zero that looked like a working feature.** The first version of the fake data had almost no activity in the last three months. The "first tattoo 30–60 days ago" segment ran without errors but returned **0 people**, and the screen would have shown "0" as if that were a finding. Caught by reading every segment count before building the screens. Fix: the generator now adds a cohort of 24 recent first-timers.
3. **A wrong assumption about my computer.** The setup instructions said to install GitHub Desktop. The download didn't run on my Mac, because it is an Intel Mac and the default download is for Apple-chip Macs. Fix: I downloaded the Intel build instead.
4. **The segment builder would have lost my typing.** The first draft remounted the form on every change, which would have reset a number field after each keystroke. Caught on review, before it was deployed.

## What I did by hand
- I wrote the opening paragraph on the home page (why a tattoo studio needs a CRM) in my own words.
- I created the GitHub, Vercel and Supabase accounts and connected them.
- I published the repository from GitHub Desktop and made my own commits there (the README, the docs, and my changes to this log).
- I decided to make the repository public, as the brief requires, after checking it contains no real data and no keys.
- I pasted the secret database key into Vercel myself. My first attempt used the wrong key (the public "publishable" one), and this was caught before deploying.
- I wrote the last section of this log.

## The gap between the rule and the answer key
The CRM says 331 people, but the answer key says 315. Rather than accept the number, we listed every real person the rule split (19) and every contact that mixes two people (3). Each one falls into a category we can explain (see `docs/data-model.md`). None of them is a bug.

## One thing I now understand that I did not before
How complicated and time-consuming a CRM is. Handling data sounds easy nowadays, especially with AI tools, but it is really confusing and hard to understand. This project has helped me appreciate everything that happens behind customer data.
