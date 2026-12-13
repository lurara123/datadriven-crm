-- =============================================================================
-- Aguja Negra · DataDriven CRM — 02 · LOGIC
-- Paste this whole file into Supabase → SQL Editor → Run.
-- Safe to run again after editing: everything is "create or replace".
--
--   A. Normalisation   – clean values for COMPARISON, never written back to sources
--   B. staged_rows     – the three sources, de-duplicated and normalised, side by side
--   C. run_resolution  – the identity rule: five passes, strongest signal first
--   D. contact_360     – derived attributes (lifecycle, recency, frequency, value, consent)
--   E. Segments        – rules with live counts; consent is enforced HERE, not in the UI
--   F. Data quality    – the six numbers, each with its denominator
--   G. Grading         – compare the rule's result to the generator's answer key
-- =============================================================================


-- =============================================================================
-- A. NORMALISATION — pure functions. If a value is unusable they return NULL.
--    They never guess and never "fix" anything silently.
-- =============================================================================

-- Email: trim + lowercase. Must look like name@domain.tld, otherwise NULL.
-- Decision: we do NOT strip dots or +tags (ana.lopez@ and analopez@ stay different):
-- some providers treat them as different mailboxes, and guessing would merge strangers.
create or replace function norm_email(raw text) returns text
language sql immutable as $$
  select case
    when lower(btrim(raw)) ~ '^[a-z0-9._%+-]+@[a-z0-9-]+(\.[a-z0-9-]+)*\.[a-z]{2,}$'
    then lower(btrim(raw))
  end
$$;

-- Phone: keep digits only; drop a Spanish prefix written as +34 / 0034 / 34;
-- what is left must be 9 digits starting 6-9. Returned as +34XXXXXXXXX, otherwise NULL.
create or replace function norm_phone(raw text) returns text
language plpgsql immutable as $$
declare d text := regexp_replace(coalesce(raw, ''), '[^0-9]', '', 'g');
begin
  if length(d) = 13 and left(d, 4) = '0034' then d := substr(d, 5);
  elsif length(d) = 11 and left(d, 2) = '34' then d := substr(d, 3);
  end if;
  if d ~ '^[6-9][0-9]{8}$' then return '+34' || d; end if;
  return null;
end $$;

-- Name, FOR COMPARISON ONLY (the original is kept for display):
-- trim, collapse spaces, lowercase, remove accents. A "name" containing digits
-- (e.g. a phone typed into the name box) is not a name: NULL.
create or replace function norm_name(raw text) returns text
language sql immutable as $$
  select case
    when raw is null or raw ~ '[0-9]' or btrim(raw) = '' then null
    else translate(lower(btrim(regexp_replace(raw, '\s+', ' ', 'g'))),
                   'áàäâãéèëêíìïîóòöôõúùüûñç', 'aaaaaeeeeiiiiooooouuuunc')
  end
$$;

-- Name for DISPLAY: same words as typed, spaces tidied; ALL-CAPS gets title case.
create or replace function pretty_name(raw text) returns text
language sql immutable as $$
  select case
    when norm_name(raw) is null then null
    when btrim(raw) = upper(btrim(raw)) then initcap(lower(btrim(regexp_replace(raw, '\s+', ' ', 'g'))))
    else btrim(regexp_replace(raw, '\s+', ' ', 'g'))
  end
$$;

-- Dates: accepts dd/mm/yyyy, yyyy-mm-dd, each with an optional hh:mm.
-- Impossible dates (31/02/2025) return NULL instead of being rolled over to March.
create or replace function parse_date_flex(raw text) returns timestamptz
language plpgsql stable as $$
declare v text := btrim(coalesce(raw, '')); m text[];
begin
  m := regexp_match(v, '^(\d{4})-(\d{2})-(\d{2})(?:[ T](\d{2}):(\d{2}))?$');
  if m is not null then
    return make_timestamptz(m[1]::int, m[2]::int, m[3]::int, coalesce(m[4], '12')::int, coalesce(m[5], '0')::int, 0, 'Europe/Madrid');
  end if;
  m := regexp_match(v, '^(\d{2})/(\d{2})/(\d{4})(?: (\d{2}):(\d{2}))?$');
  if m is not null then
    return make_timestamptz(m[3]::int, m[2]::int, m[1]::int, coalesce(m[4], '12')::int, coalesce(m[5], '0')::int, 0, 'Europe/Madrid');
  end if;
  return null;
exception when others then
  return null;   -- e.g. day 31 in February, month 13
end $$;

-- Money: "120.00" or "120,00" -> 120.00, anything else -> NULL
create or replace function parse_amount(raw text) returns numeric
language sql immutable as $$
  select case when btrim(raw) ~ '^-?[0-9]+([.,][0-9]{1,2})?$'
              then replace(btrim(raw), ',', '.')::numeric end
$$;


-- =============================================================================
-- B. STAGED ROWS — the three sources side by side, one row per source ID.
--    Exact duplicate rows (same ID loaded twice) collapse here: first load wins.
-- =============================================================================
create or replace view staged_rows with (security_invoker = true) as
select * from (
  select distinct on (booking_id)
    'bookings'::text                           as source_name,
    booking_id                                 as source_row_id,
    1                                          as source_rank,
    load_seq,
    client_name                                as raw_name,
    email                                      as raw_email,
    phone                                      as raw_phone,
    booked_at                                  as raw_date,
    norm_name(client_name)                     as name_norm,
    norm_email(email)                          as email_norm,
    norm_phone(phone)                          as phone_norm,
    parse_date_flex(booked_at)                 as occurred_at,
    case when status = 'completed' then
           case service when 'session' then 'tattoo_session' when 'touch_up' then 'touch_up'
                        when 'consultation' then 'consultation' end
         when status = 'no_show' then 'no_show'
         when status = 'cancelled' then 'cancelled' end as interaction_type,
    case when status = 'completed' and service = 'session' then coalesce(parse_amount(price_eur), 0) else 0 end as amount_eur,
    'studio'::text                             as channel,
    artist,
    concat_ws(' · ', service, style, body_area, nullif(piece_ref, '')) as detail,
    'email'::text                              as consent_channel,
    case lower(btrim(marketing_opt_in)) when 'yes' then true when 'no' then false end as consent_granted
  from source_bookings where booking_id is not null
  order by booking_id, load_seq
) b
union all
select * from (
  select distinct on (order_id)
    'shop', order_id, 2, load_seq,
    null, customer_email, null, ordered_at,
    null, norm_email(customer_email), null, parse_date_flex(ordered_at),
    'shop_order', coalesce(parse_amount(amount_eur), 0), 'online', null, product,
    'email',
    case lower(btrim(newsletter)) when 'true' then true when 'false' then false end
  from source_shop where order_id is not null
  order by order_id, load_seq
) s
union all
select * from (
  select distinct on (sheet_id)
    'flash', sheet_id, 3, load_seq,
    full_name, null, mobile, flash_date,
    norm_name(full_name), null, norm_phone(mobile), parse_date_flex(flash_date),
    'flash_tattoo', coalesce(parse_amount(price_eur), 0), 'flash_day', artist, 'flash: ' || design,
    'whatsapp',
    case upper(btrim(whatsapp_ok)) when 'Y' then true when 'N' then false end
  from source_flash where sheet_id is not null
  order by sheet_id, load_seq
) f;


-- =============================================================================
-- C. IDENTITY RESOLUTION
--
--   Pass 1  Exact normalised email                     -> merge automatically
--   Pass 2  No email, exact normalised phone           -> merge automatically
--   Pass 3  Same phone, different emails               -> merge AND flag, but only if the
--           first names agree; different first names   -> refuse, send to review (a household)
--   Pass 4  Same name, no email or phone in common     -> do NOT merge, send to review
--   Pass 5  Nothing matched                            -> own contact, counted
--
-- Rules: a source row that already has a link is never reconsidered (so running this
-- twice changes nothing); every resolution writes a contact_source_link row; a merge
-- never deletes the losing ID, it points it at the survivor (merged_into).
-- =============================================================================

-- Current ("live") ID for any ID, following a merge if there was one
create or replace function live_id(p_contact_id bigint) returns bigint
language sql stable as $$
  select coalesce(merged_into, contact_id) from contact where contact_id = p_contact_id
$$;

create or replace function merge_contacts(p_survivor bigint, p_loser bigint, p_rule text, p_evidence text,
                                          p_flagged boolean, p_run bigint) returns void
language plpgsql as $$
begin
  update contact set merged_into = p_survivor, merged_at = now() where contact_id = p_loser;
  update contact set merged_into = p_survivor where merged_into = p_loser;   -- keep chains one hop long
  insert into identity_merge (survivor_id, merged_id, rule, evidence, flagged, run_id)
  values (p_survivor, p_loser, p_rule, p_evidence, p_flagged, p_run);
end $$;

create or replace function run_resolution() returns jsonb
language plpgsql as $$
declare
  v_run   bigint;
  r       record;
  a_id    bigint; b_id bigint;
  ca      contact%rowtype; cb contact%rowtype;
  n_todo int; n_p1 int; n_p2 int; n_new int; n_noid int;
  n_merge int := 0; n_late int := 0; n_refused int := 0; n_p4 int; n_mixed int;
begin
  insert into resolution_run default values returning run_id into v_run;

  drop table if exists todo;
  create temp table todo as
    select s.* from staged_rows s
    where not exists (select 1 from contact_source_link l
                      where l.source_name = s.source_name and l.source_row_id = s.source_row_id);
  select count(*) into n_todo from todo;

  -- ---------- PASS 1 · exact email ---------------------------------------------
  -- New contact for every email never seen before (the row with a name, earliest, creates it)
  insert into contact (display_name, name_norm, email_norm, phone_norm, created_from_source, created_from_row_id)
  select pretty_name(f.raw_name), f.name_norm, f.email_norm, f.phone_norm, f.source_name, f.source_row_id
  from (
    select distinct on (t.email_norm) t.*
    from todo t
    where t.email_norm is not null
      and not exists (select 1 from contact_identifier i where i.kind = 'email' and i.value_norm = t.email_norm)
    order by t.email_norm, (t.name_norm is null), t.occurred_at nulls last, t.source_rank, t.source_row_id
  ) f
  order by f.occurred_at nulls last, f.source_rank, f.source_row_id;

  insert into contact_identifier (contact_id, kind, value_norm, source_name, source_row_id)
  select c.contact_id, 'email', c.email_norm, c.created_from_source, c.created_from_row_id
  from contact c
  where c.email_norm is not null
    and not exists (select 1 from contact_identifier i where i.kind = 'email' and i.value_norm = c.email_norm);

  insert into contact_source_link (contact_id, source_name, source_row_id, match_method, match_score, pass_no, run_id)
  select live_id(i.contact_id), t.source_name, t.source_row_id,
         case when c.created_from_source = t.source_name and c.created_from_row_id = t.source_row_id
              then 'new_contact' else 'email_exact' end,
         case when c.created_from_source = t.source_name and c.created_from_row_id = t.source_row_id
              then null else 1.0 end,
         case when c.created_from_source = t.source_name and c.created_from_row_id = t.source_row_id
              then 5 else 1 end,
         v_run
  from todo t
  join contact_identifier i on i.kind = 'email' and i.value_norm = t.email_norm
  join contact c on c.contact_id = i.contact_id;
  get diagnostics n_p1 = row_count;

  -- remember the phones those rows carried (needed by passes 2 and 3)
  insert into contact_identifier (contact_id, kind, value_norm, source_name, source_row_id)
  select distinct on (l.contact_id, t.phone_norm) l.contact_id, 'phone', t.phone_norm, t.source_name, t.source_row_id
  from todo t join contact_source_link l using (source_name, source_row_id)
  where t.phone_norm is not null
    and not exists (select 1 from contact_identifier i
                    where i.kind = 'phone' and i.value_norm = t.phone_norm and i.contact_id = l.contact_id)
  order by l.contact_id, t.phone_norm, t.occurred_at;

  -- ---------- PASS 2 · no email, exact phone -------------------------------------
  -- Phones that belong to nobody yet get a new contact (earliest row with a name creates it)
  insert into contact (display_name, name_norm, phone_norm, created_from_source, created_from_row_id)
  select pretty_name(f.raw_name), f.name_norm, f.phone_norm, f.source_name, f.source_row_id
  from (
    select distinct on (t.phone_norm) t.*
    from todo t
    where t.email_norm is null and t.phone_norm is not null
      and not exists (select 1 from contact_identifier i where i.kind = 'phone' and i.value_norm = t.phone_norm)
    order by t.phone_norm, (t.name_norm is null), t.occurred_at nulls last, t.source_rank, t.source_row_id
  ) f
  order by f.occurred_at nulls last, f.source_rank, f.source_row_id;

  insert into contact_identifier (contact_id, kind, value_norm, source_name, source_row_id)
  select c.contact_id, 'phone', c.phone_norm, c.created_from_source, c.created_from_row_id
  from contact c join todo t on t.source_name = c.created_from_source and t.source_row_id = c.created_from_row_id
  where t.email_norm is null and c.phone_norm is not null
    and not exists (select 1 from contact_identifier i where i.kind = 'phone' and i.value_norm = c.phone_norm and i.contact_id = c.contact_id);

  -- Attach phone-only rows, but only where the phone belongs to exactly ONE live person
  -- (a phone shared by a household is not evidence of who this row is)
  with owner as (
    select i.value_norm, min(live_id(i.contact_id)) as live
    from contact_identifier i where i.kind = 'phone'
    group by i.value_norm
    having count(distinct live_id(i.contact_id)) = 1
  )
  insert into contact_source_link (contact_id, source_name, source_row_id, match_method, match_score, pass_no, run_id)
  select o.live, t.source_name, t.source_row_id,
         case when c.contact_id is not null then 'new_contact' else 'phone_exact' end,
         case when c.contact_id is not null then null else 0.95 end,
         case when c.contact_id is not null then 5 else 2 end,
         v_run
  from todo t
  join owner o on o.value_norm = t.phone_norm
  left join contact c on c.created_from_source = t.source_name and c.created_from_row_id = t.source_row_id
  where t.email_norm is null and t.phone_norm is not null
    and not exists (select 1 from contact_source_link l where l.source_name = t.source_name and l.source_row_id = t.source_row_id);
  get diagnostics n_p2 = row_count;

  -- ---------- PASS 5 · nothing to match on: its own contact -----------------------
  -- (rows with neither a usable email nor a usable phone, or whose phone is shared by a household)
  insert into contact (display_name, name_norm, phone_norm, created_from_source, created_from_row_id)
  select pretty_name(t.raw_name), t.name_norm, t.phone_norm, t.source_name, t.source_row_id
  from todo t
  where not exists (select 1 from contact_source_link l where l.source_name = t.source_name and l.source_row_id = t.source_row_id)
  order by t.occurred_at nulls last, t.source_rank, t.source_row_id;

  insert into contact_source_link (contact_id, source_name, source_row_id, match_method, match_score, pass_no, run_id)
  select c.contact_id, t.source_name, t.source_row_id, 'new_contact', null, 5, v_run
  from todo t join contact c on c.created_from_source = t.source_name and c.created_from_row_id = t.source_row_id
  where not exists (select 1 from contact_source_link l where l.source_name = t.source_name and l.source_row_id = t.source_row_id);
  get diagnostics n_noid = row_count;

  insert into contact_identifier (contact_id, kind, value_norm, source_name, source_row_id)
  select distinct on (l.contact_id, t.phone_norm) l.contact_id, 'phone', t.phone_norm, t.source_name, t.source_row_id
  from todo t join contact_source_link l using (source_name, source_row_id)
  where t.phone_norm is not null
    and not exists (select 1 from contact_identifier i
                    where i.kind = 'phone' and i.value_norm = t.phone_norm and i.contact_id = l.contact_id)
  order by l.contact_id, t.phone_norm, t.occurred_at;

  -- fill a missing display name / primary phone from any row we now hold for the person
  update contact c set display_name = x.dn, name_norm = x.nn
  from (select distinct on (l.contact_id) l.contact_id, pretty_name(s.raw_name) dn, s.name_norm nn
        from contact_source_link l join staged_rows s using (source_name, source_row_id)
        where s.name_norm is not null
        order by l.contact_id, s.occurred_at nulls last) x
  where c.contact_id = x.contact_id and c.name_norm is null;

  update contact c set phone_norm = x.value_norm
  from (select distinct on (contact_id) contact_id, value_norm from contact_identifier
        where kind = 'phone' order by contact_id, identifier_id) x
  where c.contact_id = x.contact_id and c.phone_norm is null;

  -- ---------- PASS 3 · same phone on two live people --------------------------------
  for r in
    with ids as (
      select live_id(i.contact_id) as live, i.value_norm
      from contact_identifier i where i.kind = 'phone'
    )
    select distinct x.live as a, y.live as b, x.value_norm as phone
    from ids x join ids y on x.value_norm = y.value_norm and x.live < y.live
    order by 1, 2
  loop
    a_id := live_id(r.a); b_id := live_id(r.b);
    if a_id = b_id then continue; end if;
    if a_id > b_id then a_id := live_id(r.b); b_id := live_id(r.a); end if;
    if exists (select 1 from identity_review
               where contact_a = a_id and contact_b = b_id and reason = 'shared_phone_different_names') then
      continue;
    end if;
    select * into ca from contact where contact_id = a_id;
    select * into cb from contact where contact_id = b_id;

    if ca.name_norm is not null and cb.name_norm is not null
       and split_part(ca.name_norm, ' ', 1) <> split_part(cb.name_norm, ' ', 1) then
      -- same phone, different first names: a family or flatmates sharing a number. Refuse.
      insert into identity_review (contact_a, contact_b, reason, evidence, run_id)
      values (a_id, b_id, 'shared_phone_different_names',
              'phone ' || r.phone || ' is used by "' || coalesce(ca.display_name, '?') || '" and "' || coalesce(cb.display_name, '?') || '"',
              v_run)
      on conflict do nothing;
      n_refused := n_refused + 1;
    elsif ca.email_norm is not null and cb.email_norm is not null then
      -- same phone, two different emails, compatible names: one person with two addresses
      perform merge_contacts(a_id, b_id, 'pass3_same_phone_different_email',
              'phone ' || r.phone || '; emails ' || ca.email_norm || ' + ' || cb.email_norm, true, v_run);
      n_merge := n_merge + 1;
    else
      -- one of them had no email at all: this is pass 2 arriving late (e.g. a walk-in who booked later)
      perform merge_contacts(a_id, b_id, 'pass2_phone_late',
              'phone ' || r.phone || '; only one side had an email', false, v_run);
      n_late := n_late + 1;
    end if;
  end loop;

  -- ---------- PASS 4 · same name, nothing else in common: REVIEW, never merge -------
  insert into identity_review (contact_a, contact_b, reason, evidence, run_id)
  select a.contact_id, b.contact_id, 'same_name_only',
         'both called "' || a.display_name || '", no email or phone in common', v_run
  from contact a
  join contact b on b.name_norm = a.name_norm and a.contact_id < b.contact_id
  where a.merged_into is null and b.merged_into is null and a.name_norm is not null
    and not exists (
      select 1 from contact_identifier ia join contact_identifier ib
        on ia.kind = ib.kind and ia.value_norm = ib.value_norm
      where live_id(ia.contact_id) = a.contact_id and live_id(ib.contact_id) = b.contact_id)
  on conflict do nothing;
  get diagnostics n_p4 = row_count;

  -- One contact whose rows carry different first names: probably a shared family email
  insert into identity_review (contact_a, contact_b, reason, evidence, run_id)
  select x.live, null, 'different_first_names_in_one_contact',
         'first names on its source rows: ' || string_agg(distinct x.fn, ', '), v_run
  from (select live_id(l.contact_id) live, split_part(s.name_norm, ' ', 1) fn
        from contact_source_link l join staged_rows s using (source_name, source_row_id)
        where s.name_norm is not null) x
  group by x.live
  having count(distinct x.fn) > 1
  on conflict do nothing;
  get diagnostics n_mixed = row_count;

  -- ---------- Interactions and consent for the rows linked in this run --------------
  insert into interaction (contact_id, occurred_at, type, amount_eur, channel, artist, detail, source_name, source_row_id)
  select l.contact_id, t.occurred_at, t.interaction_type, t.amount_eur, t.channel, t.artist, t.detail, t.source_name, t.source_row_id
  from todo t join contact_source_link l using (source_name, source_row_id)
  where t.occurred_at is not null and t.interaction_type is not null
  on conflict do nothing;

  insert into consent_event (contact_id, channel, granted, recorded_at, source_name, source_row_id)
  select l.contact_id, t.consent_channel, t.consent_granted, t.occurred_at, t.source_name, t.source_row_id
  from todo t join contact_source_link l using (source_name, source_row_id)
  where t.consent_granted is not null and t.occurred_at is not null
  on conflict do nothing;

  select count(*) into n_new from contact_source_link where run_id = v_run and match_method = 'new_contact';

  update resolution_run set finished_at = now(), counts = jsonb_build_object(
    'rows_processed', n_todo,
    'pass1_email_links', (select count(*) from contact_source_link where run_id = v_run and match_method = 'email_exact'),
    'pass2_phone_links', (select count(*) from contact_source_link where run_id = v_run and match_method = 'phone_exact'),
    'pass3_merged_flagged', n_merge,
    'pass3_refused_household', n_refused,
    'pass2_late_phone_merges', n_late,
    'pass4_review_pairs', n_p4,
    'mixed_name_contacts_flagged', n_mixed,
    'new_contacts', n_new)
  where run_id = v_run;

  drop table if exists todo;
  return (select counts from resolution_run where run_id = v_run);
end $$;


-- =============================================================================
-- D. DERIVED ATTRIBUTES — computed from the data, never typed in.
--    Everything below is a VIEW: it is recalculated every time it is read.
-- =============================================================================
create or replace view interaction_live with (security_invoker = true) as
select i.*, coalesce(c.merged_into, c.contact_id) as live_id
from interaction i join contact c on c.contact_id = i.contact_id;

create or replace view link_detail with (security_invoker = true) as
select l.*, coalesce(c.merged_into, c.contact_id) as live_id,
       s.raw_name, s.raw_email, s.raw_phone, s.raw_date, s.email_norm, s.phone_norm, s.name_norm
from contact_source_link l
join contact c on c.contact_id = l.contact_id
left join staged_rows s on s.source_name = l.source_name and s.source_row_id = l.source_row_id;

create or replace view contact_360 with (security_invoker = true) as
with agg as (
  select live_id,
    count(*) filter (where type in ('tattoo_session', 'flash_tattoo'))          as tattoo_visits,
    count(*) filter (where type = 'tattoo_session')                             as studio_sessions,
    count(*) filter (where type = 'flash_tattoo')                               as flash_tattoos,
    count(*) filter (where type = 'consultation')                               as consultations,
    count(*) filter (where type = 'no_show')                                    as no_shows,
    count(*) filter (where type = 'shop_order')                                 as shop_orders,
    coalesce(sum(amount_eur), 0)                                                as total_spend_eur,
    min(occurred_at) filter (where type in ('tattoo_session', 'flash_tattoo'))  as first_tattoo_at,
    max(occurred_at) filter (where type in ('tattoo_session', 'flash_tattoo'))  as last_tattoo_at,
    max(occurred_at) filter (where type = 'tattoo_session')                     as last_session_at,
    max(occurred_at) filter (where type = 'touch_up')                           as last_touch_up_at,
    min(occurred_at)                                                            as first_seen_at,
    max(occurred_at)                                                            as last_interaction_at,
    mode() within group (order by artist)
      filter (where type in ('tattoo_session', 'flash_tattoo', 'consultation')) as preferred_artist
  from interaction_live group by live_id
),
links as (
  select live_id, array_agg(distinct source_name order by source_name) as sources, count(*) as source_rows
  from link_detail group by live_id
),
ids as (
  select live_id(contact_id) as live_id,
         array_agg(distinct value_norm) filter (where kind = 'email') as emails,
         array_agg(distinct value_norm) filter (where kind = 'phone') as phones
  from contact_identifier group by 1
),
consent_now as (   -- the most recent explicit statement per channel wins
  select distinct on (coalesce(c.merged_into, c.contact_id), e.channel)
         coalesce(c.merged_into, c.contact_id) as live_id, e.channel, e.granted, e.recorded_at, e.source_name
  from consent_event e join contact c on c.contact_id = e.contact_id
  order by coalesce(c.merged_into, c.contact_id), e.channel, e.recorded_at desc, e.consent_event_id desc
),
base as (
  select c.contact_id, c.display_name, c.name_norm, c.email_norm, c.phone_norm, c.created_at,
         split_part(c.display_name, ' ', 1) as first_name,
         coalesce(i.emails, '{}') as emails, coalesce(i.phones, '{}') as phones,
         coalesce(l.sources, '{}') as sources, coalesce(l.source_rows, 0) as source_rows,
         coalesce(a.tattoo_visits, 0) as tattoo_visits, coalesce(a.studio_sessions, 0) as studio_sessions,
         coalesce(a.flash_tattoos, 0) as flash_tattoos, coalesce(a.consultations, 0) as consultations,
         coalesce(a.no_shows, 0) as no_shows, coalesce(a.shop_orders, 0) as shop_orders,
         coalesce(a.total_spend_eur, 0) as total_spend_eur,
         a.first_tattoo_at, a.last_tattoo_at, a.last_session_at, a.last_touch_up_at,
         a.first_seen_at, a.last_interaction_at, a.preferred_artist,
         (now()::date - a.last_interaction_at::date) as days_since_last_interaction,
         (now()::date - a.first_tattoo_at::date)     as days_since_first_tattoo,
         coalesce(ce.granted, false) as email_consent, ce.recorded_at as email_consent_at, ce.source_name as email_consent_source,
         coalesce(cw.granted, false) as whatsapp_consent, cw.recorded_at as whatsapp_consent_at, cw.source_name as whatsapp_consent_source,
         (select count(*) from contact m where m.merged_into = c.contact_id) as merged_ids,
         (select count(*) from identity_review r
           where r.status = 'pending' and (r.contact_a = c.contact_id or r.contact_b = c.contact_id)) as open_reviews
  from contact c
  left join agg a on a.live_id = c.contact_id
  left join links l on l.live_id = c.contact_id
  left join ids i on i.live_id = c.contact_id
  left join consent_now ce on ce.live_id = c.contact_id and ce.channel = 'email'
  left join consent_now cw on cw.live_id = c.contact_id and cw.channel = 'whatsapp'
  where c.merged_into is null           -- dead IDs never appear in lists
)
select b.*,
  -- LIFECYCLE (tattoo studio words): prospect -> first_timer -> collector, or lapsed
  case when b.tattoo_visits = 0 then 'prospect'
       when b.last_tattoo_at < now() - interval '18 months' then 'lapsed'
       when b.tattoo_visits = 1 then 'first_timer'
       else 'collector' end as lifecycle_stage,
  -- TOUCH-UP WINDOW: a studio session 28-90 days ago with no touch-up since
  (b.last_session_at between now() - interval '90 days' and now() - interval '28 days'
     and (b.last_touch_up_at is null or b.last_touch_up_at < b.last_session_at)) as touchup_due,
  -- VALUE: decile among people who have spent anything (10 = top 10%)
  case when b.total_spend_eur > 0
       then ntile(10) over (partition by (b.total_spend_eur > 0) order by b.total_spend_eur, b.contact_id) end as value_decile,
  -- REACHABILITY: a usable address AND current consent for that channel
  (b.email_norm is not null and b.email_consent)                          as reachable_email,
  (cardinality(b.phones) > 0 and b.whatsapp_consent)                      as reachable_whatsapp
from base b;


-- =============================================================================
-- E. SEGMENTS — a segment is a rule (JSON). These functions turn the rule into a
--    live list. CONSENT IS APPLIED AT THE BOTTOM OF EVERY QUERY and there is no
--    parameter to turn it off.
--
--    criteria keys (all optional except channel, which defaults to email):
--      channel: "email" | "whatsapp"
--      lifecycle: ["prospect","first_timer","collector","lapsed"]
--      min_days_since_last, max_days_since_last, min_spend, max_spend,
--      min_visits, max_visits, first_tattoo_min_days, first_tattoo_max_days,
--      has_source, lacks_source: "bookings" | "shop" | "flash",
--      preferred_artist, touchup_due: true, top_decile: true, no_email: true,
--      consent_older_than_days
-- =============================================================================
create or replace function segment_match_before_consent(criteria jsonb)
returns setof contact_360 language sql stable as $$
  select v.* from contact_360 v
  where (coalesce(jsonb_array_length(case when jsonb_typeof(criteria->'lifecycle') = 'array' then criteria->'lifecycle' end), 0) = 0
         or v.lifecycle_stage in (select jsonb_array_elements_text(criteria->'lifecycle')))
    and (nullif(criteria->>'min_days_since_last', '') is null or v.days_since_last_interaction >= (criteria->>'min_days_since_last')::int)
    and (nullif(criteria->>'max_days_since_last', '') is null or v.days_since_last_interaction <= (criteria->>'max_days_since_last')::int)
    and (nullif(criteria->>'min_spend', '') is null or v.total_spend_eur >= (criteria->>'min_spend')::numeric)
    and (nullif(criteria->>'max_spend', '') is null or v.total_spend_eur <= (criteria->>'max_spend')::numeric)
    and (nullif(criteria->>'min_visits', '') is null or v.tattoo_visits >= (criteria->>'min_visits')::int)
    and (nullif(criteria->>'max_visits', '') is null or v.tattoo_visits <= (criteria->>'max_visits')::int)
    and (nullif(criteria->>'first_tattoo_min_days', '') is null or v.days_since_first_tattoo >= (criteria->>'first_tattoo_min_days')::int)
    and (nullif(criteria->>'first_tattoo_max_days', '') is null or v.days_since_first_tattoo <= (criteria->>'first_tattoo_max_days')::int)
    and (nullif(criteria->>'has_source', '') is null or (criteria->>'has_source') = any(v.sources))
    and (nullif(criteria->>'lacks_source', '') is null or not ((criteria->>'lacks_source') = any(v.sources)))
    and (nullif(criteria->>'preferred_artist', '') is null or v.preferred_artist = criteria->>'preferred_artist')
    and (coalesce((criteria->>'touchup_due')::boolean, false) = false or v.touchup_due)
    and (coalesce((criteria->>'top_decile')::boolean, false) = false or v.value_decile = 10)
    and (coalesce((criteria->>'no_email')::boolean, false) = false or v.email_norm is null)
    and (nullif(criteria->>'consent_older_than_days', '') is null or
         (case coalesce(criteria->>'channel', 'email') when 'whatsapp' then v.whatsapp_consent_at else v.email_consent_at end)
           < now() - make_interval(days => (criteria->>'consent_older_than_days')::int))
$$;

-- The audience: the rule above, THEN consent + a usable address for the channel. Always.
create or replace function segment_members(criteria jsonb, p_limit int default null)
returns setof contact_360 language sql stable as $$
  select v.* from segment_match_before_consent(criteria) v
  where case coalesce(nullif(criteria->>'channel', ''), 'email')
          when 'email'    then v.reachable_email
          when 'whatsapp' then v.reachable_whatsapp
          else false end
  order by v.contact_id
  limit p_limit
$$;

create or replace function segment_count(criteria jsonb)
returns jsonb language sql stable as $$
  select jsonb_build_object(
    'audience',            (select count(*) from segment_members(criteria)),
    'match_before_consent',(select count(*) from segment_match_before_consent(criteria)),
    'live_contacts',       (select count(*) from contact_360))
$$;

-- Contact search for the list screen
create or replace function search_contacts(q text default null, p_stage text default null,
                                           p_limit int default 25, p_offset int default 0)
returns table (contact_id bigint, display_name text, email_norm text, phones text[], lifecycle_stage text,
               tattoo_visits bigint, total_spend_eur numeric, last_interaction_at timestamptz,
               email_consent boolean, whatsapp_consent boolean, sources text[], open_reviews bigint, total_count bigint)
language sql stable as $$
  select v.contact_id, v.display_name, v.email_norm, v.phones, v.lifecycle_stage, v.tattoo_visits,
         v.total_spend_eur, v.last_interaction_at, v.email_consent, v.whatsapp_consent, v.sources,
         v.open_reviews, count(*) over ()
  from contact_360 v
  where (coalesce(btrim(q), '') = ''
         or v.contact_id::text = btrim(q)
         or v.name_norm like '%' || coalesce(norm_name(q), '§') || '%'
         or exists (select 1 from unnest(v.emails) e where e like '%' || lower(btrim(q)) || '%')
         or (length(regexp_replace(q, '[^0-9]', '', 'g')) >= 3
             and exists (select 1 from unnest(v.phones) p where p like '%' || regexp_replace(q, '[^0-9]', '', 'g') || '%')))
    and (coalesce(p_stage, '') = '' or v.lifecycle_stage = p_stage)
  order by v.contact_id
  limit p_limit offset p_offset
$$;


-- =============================================================================
-- F. DATA QUALITY — six numbers, each with its denominator
-- =============================================================================
create or replace function data_quality()
returns table (sort int, metric text, value bigint, denominator bigint, denominator_label text, why text)
language sql stable as $$
  with v as (select * from contact_360),
       tot as (select count(*) n from v),
       rows_ as (select count(*) n from staged_rows)
  select 1, 'Contacts with a usable email',
         (select count(*) from v where email_norm is not null), (select n from tot), 'live contacts',
         'Caps every email audience we will ever build.'
  union all
  select 2, 'Contacts with email consent (and a usable email)',
         (select count(*) from v where reachable_email), (select n from tot), 'live contacts',
         'The legal ceiling for any email campaign.'
  union all
  select 3, 'Duplicate records found and merged',
         (select n from rows_) - (select n from tot), (select n from rows_), 'distinct source rows',
         'Source rows that turned out to be someone we already had: what the CRM bought us on day one.'
  union all
  select 4, 'Source rows that could not be matched (no usable email or phone)',
         (select count(*) from staged_rows where email_norm is null and phone_norm is null), (select n from rows_), 'distinct source rows',
         'People we hold but cannot match or reach: each one is its own island.'
  union all
  select 5, 'Contacts with no interaction in 24 months',
         (select count(*) from v where last_interaction_at is null or last_interaction_at < now() - interval '24 months'),
         (select n from tot), 'live contacts', 'The stale base.'
  union all
  select 6, 'Contacts reachable on no channel',
         (select count(*) from v where not reachable_email and not reachable_whatsapp), (select n from tot), 'live contacts',
         'People we pay to store but cannot legally contact.'
  order by 1
$$;

-- Identity resolution in numbers (always recomputed from the tables, not from memory)
create or replace function resolution_summary() returns jsonb
language sql stable as $$
  select jsonb_build_object(
    'raw_rows',            (select count(*) from source_bookings) + (select count(*) from source_shop) + (select count(*) from source_flash),
    'distinct_rows',       (select count(*) from staged_rows),
    'exact_duplicates',    (select count(*) from source_bookings) + (select count(*) from source_shop) + (select count(*) from source_flash)
                             - (select count(*) from staged_rows),
    'linked_rows',         (select count(*) from contact_source_link),
    'pass1_email',         (select count(*) from contact_source_link where match_method = 'email_exact'),
    'pass2_phone',         (select count(*) from contact_source_link where match_method = 'phone_exact'),
    'new_contact_rows',    (select count(*) from contact_source_link where match_method = 'new_contact'),
    'pass3_merged',        (select count(*) from identity_merge where rule = 'pass3_same_phone_different_email'),
    'pass2_late_merged',   (select count(*) from identity_merge where rule = 'pass2_phone_late'),
    'pass3_refused',       (select count(*) from identity_review where reason = 'shared_phone_different_names'),
    'pass4_review',        (select count(*) from identity_review where reason = 'same_name_only'),
    'mixed_names_flagged', (select count(*) from identity_review where reason = 'different_first_names_in_one_contact'),
    'review_pending',      (select count(*) from identity_review where status = 'pending'),
    'contacts_minted',     (select count(*) from contact),
    'contacts_dead',       (select count(*) from contact where merged_into is not null),
    'live_contacts',       (select count(*) from contact where merged_into is null),
    'pass5_singletons',    (select count(*) from contact_360 where source_rows = 1),
    'unidentifiable_rows', (select count(*) from staged_rows where email_norm is null and phone_norm is null),
    'rows_bad_date',       (select count(*) from staged_rows where occurred_at is null),
    'runs',                (select count(*) from resolution_run),
    'last_run_at',         (select max(finished_at) from resolution_run))
$$;


-- =============================================================================
-- G. GRADING THE RULE against the generator's answer key (qa_truth)
--    Pair of source rows | same real person? | same contact in the CRM?
-- =============================================================================
create or replace function truth_check() returns jsonb
language sql stable as $$
  with r as (
    select t.source_name || ':' || t.source_row_id as k, t.true_person, live_id(l.contact_id) as live
    from qa_truth t join contact_source_link l using (source_name, source_row_id)
  ),
  pairs as (
    select (a.true_person = b.true_person) as same_truth, (a.live = b.live) as same_crm
    from r a join r b on a.k < b.k and (a.true_person = b.true_person or a.live = b.live)
  )
  select jsonb_build_object(
    'true_people',           (select count(distinct true_person) from r),
    'crm_contacts',          (select count(distinct live) from r),
    'correct_pairs',         (select count(*) from pairs where same_truth and same_crm),
    'false_merge_pairs',     (select count(*) from pairs where not same_truth and same_crm),
    'missed_pairs',          (select count(*) from pairs where same_truth and not same_crm),
    'people_split',          (select count(*) from (select true_person from r group by 1 having count(distinct live) > 1) x),
    'contacts_mixing_people',(select count(*) from (select live from r group by 1 having count(distinct true_person) > 1) x))
$$;


-- =============================================================================
-- Security: only server code (secret key = service_role) may use any of this.
-- =============================================================================
do $$
begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke all on all tables in schema public from anon, authenticated;
    revoke all on all sequences in schema public from anon, authenticated;
    revoke execute on all functions in schema public from public, anon, authenticated;
    grant execute on all functions in schema public to service_role;
    grant all on all tables in schema public to service_role;
    grant all on all sequences in schema public to service_role;
  end if;
end $$;
