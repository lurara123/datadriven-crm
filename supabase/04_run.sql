-- =============================================================================
-- Aguja Negra · DataDriven CRM — 04 · RUN THE IDENTITY RULE + SAVE THE SEGMENTS
-- Paste into Supabase → SQL Editor → Run.
-- Running it again is safe: rows already resolved are never reconsidered,
-- and the starter segments are only inserted if they are not there yet.
-- =============================================================================

select run_resolution();

-- Starter segments, picked from the brief's activation menu. Only the RULE is saved.
insert into segment (name, description, criteria, activation_idea)
select * from (values
  ('Touch-up window',
   'Had a studio session 28–90 days ago and no touch-up since. Email, consented only.',
   '{"channel":"email","touchup_due":true}'::jsonb,
   'Replacement cycle: a healed tattoo needs its free touch-up. Invite them to book it with the same artist.'),
  ('Consented prospects who never got tattooed',
   'Never had a tattoo with us (consultation or shop only), and we may email them.',
   '{"channel":"email","lifecycle":["prospect"]}'::jsonb,
   'Conversion sequence: the only audience where a first-tattoo offer is justified.'),
  ('Flash walk-ins with no email (WhatsApp)',
   'Only known from a paper flash-day sheet: no email on file, but WhatsApp consent.',
   '{"channel":"whatsapp","has_source":"flash","no_email":true}'::jsonb,
   'Identity capture: offer early access to the next flash day in exchange for an email address.'),
  ('Top 10% by value',
   'Top value decile, email consented.',
   '{"channel":"email","top_decile":true}'::jsonb,
   'No discount: early access to a guest artist''s books. Costs nothing, protects margin.'),
  ('First tattoo 30–60 days ago, no second',
   'Exactly one tattoo, done 30 to 60 days ago. Email, consented only.',
   '{"channel":"email","max_visits":1,"first_tattoo_min_days":30,"first_tattoo_max_days":60}'::jsonb,
   'Journey trigger audience: onboarding — the second tattoo is where the relationship starts.')
) as s(name, description, criteria, activation_idea)
where not exists (select 1 from segment x where x.name = s.name);

-- What happened (also visible in the app)
select resolution_summary();
select truth_check();
select * from data_quality();
