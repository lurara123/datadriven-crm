-- =============================================================================
-- Aguja Negra · DataDriven CRM — 01 · TABLES
-- Paste this whole file into Supabase → SQL Editor → Run.  (Run it once.)
--
-- Three kinds of table, as in the brief:
--   1. RAW SOURCES, untouched, exactly as they arrived (every column is text)
--   2. THE PERSON (contact) — one row per human, ID minted here, never by a source
--   3. THINGS THAT HAPPEN (interaction, consent_event) — many rows per person
-- plus the LINK table that records which source row became which person and why.
-- =============================================================================

-- ---------- 1. Raw sources ----------------------------------------------------
-- load_seq is only "the order the row was loaded in". The source's own ID
-- (booking_id, order_id, sheet_id) is NOT unique here on purpose: we keep exact
-- duplicate rows exactly as they arrived and deal with them on the way in.

create table if not exists source_bookings (      -- the studio's booking app
  load_seq          bigserial primary key,
  booking_id        text,
  client_name       text,
  email             text,
  phone             text,
  artist            text,
  service           text,      -- consultation | session | touch_up
  style             text,
  body_area         text,
  piece_ref         text,      -- groups the sessions of one multi-session tattoo
  booked_at         text,      -- yyyy-mm-dd hh:mm
  status            text,      -- completed | no_show | cancelled
  deposit_eur       text,
  price_eur         text,
  marketing_opt_in  text,      -- yes | no | (blank)
  loaded_at         timestamptz not null default now()
);

create table if not exists source_shop (           -- online aftercare & merch shop
  load_seq        bigserial primary key,
  order_id        text,
  customer_email  text,        -- the ONLY identifier this source has
  ordered_at      text,        -- dd/mm/yyyy
  product         text,
  qty             text,
  amount_eur      text,
  newsletter      text,        -- true | false | (blank)
  loaded_at       timestamptz not null default now()
);

create table if not exists source_flash (          -- paper sign-up sheets from flash days, typed up
  load_seq     bigserial primary key,
  sheet_id     text,
  full_name    text,
  mobile       text,           -- NO email on paper
  design       text,
  artist       text,
  flash_date   text,           -- dd/mm/yyyy
  price_eur    text,
  whatsapp_ok  text,           -- Y | N | (blank)
  loaded_at    timestamptz not null default now()
);

-- ---------- 2. The person -----------------------------------------------------
create table if not exists contact (
  contact_id            bigserial primary key,          -- minted by the CRM, never changes
  display_name          text,                           -- as written by the customer (for display)
  name_norm             text,                           -- lowercase, no accents (for comparison only)
  email_norm            text unique,                    -- primary email, normalised. An attribute, NOT the key
  phone_norm            text,                           -- primary phone in +34XXXXXXXXX form
  created_from_source   text,                           -- which source row first created this person
  created_from_row_id   text,
  merged_into           bigint references contact(contact_id),  -- set when this ID "dies" in a merge
  merged_at             timestamptz,
  created_at            timestamptz not null default now()
);
-- NOTE: lifecycle stage, recency, frequency, value and consent are NOT columns
-- here. They are computed from the data in the view contact_360 (02_logic.sql),
-- so nobody can type them in by hand and they are always current.

-- Every email / phone we have ever seen for a person (a person can have several).
create table if not exists contact_identifier (
  identifier_id  bigserial primary key,
  contact_id     bigint not null references contact(contact_id),
  kind           text not null check (kind in ('email', 'phone')),
  value_norm     text not null,
  source_name    text not null,
  source_row_id  text not null,
  created_at     timestamptz not null default now()
);
create unique index if not exists contact_identifier_uniq on contact_identifier (kind, value_norm, contact_id);
create unique index if not exists contact_identifier_one_email on contact_identifier (value_norm) where kind = 'email';

-- ---------- The link table: which source row became which person, and by which rule
create table if not exists contact_source_link (
  link_id        bigserial primary key,
  contact_id     bigint not null references contact(contact_id),
  source_name    text not null check (source_name in ('bookings', 'shop', 'flash')),
  source_row_id  text not null,
  match_method   text not null,   -- new_contact | email_exact | phone_exact
  match_score    numeric,         -- 1.0 email, 0.95 phone, null = nothing to match on
  pass_no        int not null,
  run_id         bigint,
  linked_at      timestamptz not null default now(),
  unique (source_name, source_row_id)   -- a source row resolves to at most ONE contact
);

-- ---------- 3. Things that happen ---------------------------------------------
create table if not exists interaction (
  interaction_id  bigserial primary key,
  contact_id      bigint not null references contact(contact_id),
  occurred_at     timestamptz not null,
  type            text not null,  -- consultation | tattoo_session | touch_up | no_show | cancelled | shop_order | flash_tattoo
  amount_eur      numeric not null default 0,
  channel         text,           -- studio | online | flash_day
  artist          text,
  detail          text,
  source_name     text not null,
  source_row_id   text not null,
  unique (source_name, source_row_id)
);

create table if not exists consent_event (
  consent_event_id  bigserial primary key,
  contact_id        bigint not null references contact(contact_id),
  channel           text not null check (channel in ('email', 'whatsapp')),
  granted           boolean not null,
  recorded_at       timestamptz not null,
  source_name       text not null,
  source_row_id     text not null,
  unique (source_name, source_row_id, channel)
);

-- ---------- Identity resolution bookkeeping -----------------------------------
create table if not exists resolution_run (
  run_id       bigserial primary key,
  started_at   timestamptz not null default now(),
  finished_at  timestamptz,
  counts       jsonb
);

create table if not exists identity_merge (       -- pass 3: two contacts found to be one person
  merge_id     bigserial primary key,
  survivor_id  bigint not null references contact(contact_id),
  merged_id    bigint not null unique references contact(contact_id),
  rule         text not null,
  evidence     text,
  flagged      boolean not null default true,
  run_id       bigint,
  merged_at    timestamptz not null default now()
);

create table if not exists identity_review (      -- pass 4 (and refused pass 3): a human decides
  review_id   bigserial primary key,
  contact_a   bigint not null references contact(contact_id),
  contact_b   bigint references contact(contact_id),
  reason      text not null,
  evidence    text,
  status      text not null default 'pending',
  run_id      bigint,
  created_at  timestamptz not null default now()
);
create unique index if not exists identity_review_uniq on identity_review (contact_a, coalesce(contact_b, 0), reason);

-- ---------- Segments: the RULE is saved, never the list of people --------------
create table if not exists segment (
  segment_id      bigserial primary key,
  name            text not null,
  description     text,
  criteria        jsonb not null,
  activation_idea text,
  created_at      timestamptz not null default now()
);

-- ---------- Answer key from the data generator (used only to grade the rule) ---
create table if not exists qa_truth (
  source_name    text not null,
  source_row_id  text not null,
  true_person    text not null,
  primary key (source_name, source_row_id)
);

-- ---------- Security -----------------------------------------------------------
-- The app reads and writes ONLY from server code with the secret key.
-- Row Level Security is ON with no policies, so the public "anon" key can read nothing.
alter table source_bookings      enable row level security;
alter table source_shop          enable row level security;
alter table source_flash         enable row level security;
alter table contact              enable row level security;
alter table contact_identifier   enable row level security;
alter table contact_source_link  enable row level security;
alter table interaction          enable row level security;
alter table consent_event        enable row level security;
alter table resolution_run       enable row level security;
alter table identity_merge       enable row level security;
alter table identity_review      enable row level security;
alter table segment              enable row level security;
alter table qa_truth             enable row level security;
