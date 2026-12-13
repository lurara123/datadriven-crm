-- Unit tests for the normalisation functions in 02_logic.sql.
-- Run in the SQL Editor after 02_logic.sql. Every row must say PASS.
select case when got is not distinct from expected then 'PASS' else 'FAIL' end as result, test, got, expected
from (values
  -- email: trim + lowercase, junk -> null
  ('email: caps and spaces',      norm_email('  Ana.Lopez@Example.COM '),  'ana.lopez@example.com'),
  ('email: keeps +tag and dots',  norm_email('ana.lopez+tattoo@example.com'), 'ana.lopez+tattoo@example.com'),
  ('email: "n/a" is not an email', norm_email('n/a'),                       null),
  ('email: no domain ending',     norm_email('laura.gomez@example'),       null),
  ('email: empty',                norm_email(''),                          null),
  -- phone: one form, +34XXXXXXXXX
  ('phone: spaces',               norm_phone('612 345 678'),               '+34612345678'),
  ('phone: +34 grouped',          norm_phone('+34 612 34 56 78'),          '+34612345678'),
  ('phone: 0034 prefix',          norm_phone('0034612345678'),             '+34612345678'),
  ('phone: brackets and dashes',  norm_phone('(612) 345-678'),             '+34612345678'),
  ('phone: too short',            norm_phone('6123456'),                   null),
  ('phone: landline-like 5',      norm_phone('512345678'),                 null),
  -- name: comparison form only
  ('name: accents + caps',        norm_name('MARÍA  LÓPEZ'),               'maria lopez'),
  ('name: same person unaccented', norm_name('Maria Lopez'),               'maria lopez'),
  ('name: phone in name box',     norm_name('612 345 678'),                null),
  ('name: blank',                 norm_name('   '),                        null),
  ('display: all caps tidied',    pretty_name('JIMENA  MORALES'),          'Jimena Morales'),
  -- dates: both formats, impossible ones -> null
  ('date: iso with time',         to_char(parse_date_flex('2025-03-14 17:30') at time zone 'Europe/Madrid', 'YYYY-MM-DD HH24:MI'), '2025-03-14 17:30'),
  ('date: dd/mm/yyyy',            to_char(parse_date_flex('14/03/2025') at time zone 'Europe/Madrid', 'YYYY-MM-DD'), '2025-03-14'),
  ('date: 31 February',           parse_date_flex('31/02/2025')::text,     null),
  ('date: day zero',              parse_date_flex('00/10/2024')::text,     null),
  ('date: month 13',              parse_date_flex('2024-13-26')::text,     null),
  -- money
  ('amount: comma decimal',       parse_amount('120,50')::text,            '120.50'),
  ('amount: text',                parse_amount('free')::text,              null)
) as t(test, got, expected);
