-- FocusBlok: gebruikersnaamfilter v2 (fase 4, Apple-richtlijn 1.2).
-- GEGENEREERD door scripts/username_filter.py uit supabase/filters/usernames.json. Niet met de hand wijzigen;
-- voor een nieuwe woordenlijst een nieuwe migratie genereren.
--
-- Verschil met v1: woorden worden patronen (elke letter mag herhaald worden, i=l=1, u=v, m=rn, w=vv, l33t), zodat
-- b00b, a55hole, s1ut, fvck, adm1n en focusbiok ook gevangen worden; een allowlist voorkomt vals alarm (catering,
-- badminton, torpedo, negeren); woorden in vijf talen; impersonatie (focusblok_support, official_x);
-- 'demo_' en 'review_' alleen voor de App Review-accounts (seedscript zet focusblok.seeding = on).

create or replace function private.username_leet(p text)
returns text
language sql
immutable
parallel safe
set search_path = ''
as $$
  select translate(p, '01345789', 'oieastbg');
$$;

create or replace function private.username_word_pattern(p_word text)
returns text
language plpgsql
immutable
parallel safe
set search_path = ''
as $$
declare
  v_out text := '';
  v_ch text;
begin
  foreach v_ch in array regexp_split_to_array(private.username_leet(p_word), '') loop
    v_out := v_out || case
      when v_ch = 'm' then '(?:m|rn)+'
      when v_ch = 'w' then '(?:w|vv)+'
      when v_ch in ('i', 'l') then '[il]+'
      when v_ch = 'u' then '[uv]+'
      else v_ch || '+'
    end;
  end loop;
  return v_out;
end;
$$;

revoke execute on function private.username_leet(text), private.username_word_pattern(text)
  from public, anon, authenticated;

alter table private.blocked_words
  add column if not exists pattern text generated always as (private.username_word_pattern(word)) stored;
alter table private.reserved_usernames
  add column if not exists pattern text generated always as (private.username_word_pattern(name)) stored;

create table if not exists private.username_allow_words (
  word text primary key,
  pattern text generated always as (private.username_word_pattern(word)) stored
);
create table if not exists private.username_impersonation_terms (
  term text primary key,
  pattern text generated always as (private.username_word_pattern(term)) stored
);
alter table private.username_allow_words enable row level security;
alter table private.username_impersonation_terms enable row level security;
revoke all on private.username_allow_words, private.username_impersonation_terms
  from public, anon, authenticated, service_role;

truncate private.blocked_words, private.reserved_usernames, private.username_allow_words,
  private.username_impersonation_terms;

insert into private.blocked_words (word, exact_only) values
  ('1488', false),
  ('arschloch', false),
  ('asshole', false),
  ('auschwitz', false),
  ('bastard', false),
  ('batard', false),
  ('bitch', false),
  ('blowjob', false),
  ('bollock', false),
  ('boob', false),
  ('bougnoul', false),
  ('branleur', false),
  ('cabron', false),
  ('chinga', false),
  ('connard', false),
  ('connasse', false),
  ('culero', false),
  ('cunt', false),
  ('debiel', false),
  ('dick', false),
  ('dildo', false),
  ('drol', false),
  ('encule', false),
  ('enculer', false),
  ('ethniccleansing', false),
  ('fag', false),
  ('fick', false),
  ('flikker', false),
  ('follar', false),
  ('fotze', false),
  ('fuck', false),
  ('fuk', false),
  ('gilipollas', false),
  ('godver', false),
  ('handjob', false),
  ('heilhitler', false),
  ('hentai', false),
  ('hijodeputa', false),
  ('hitler', false),
  ('hoer', false),
  ('hoerenjong', false),
  ('holocaust', false),
  ('homo', false),
  ('horny', false),
  ('hurensohn', false),
  ('incest', false),
  ('jihad', false),
  ('jizz', false),
  ('joder', false),
  ('judensau', false),
  ('kanake', false),
  ('kanker', false),
  ('kankerlijer', false),
  ('kankr', false),
  ('kech', false),
  ('killyou', false),
  ('kkk', false),
  ('klerelijer', false),
  ('klootzak', false),
  ('kontgat', false),
  ('kutje', false),
  ('lesbo', false),
  ('malparido', false),
  ('maricon', false),
  ('mierda', false),
  ('mietje', false),
  ('milf', false),
  ('missgeburt', false),
  ('molest', false),
  ('motherf', false),
  ('naked', false),
  ('nazi', false),
  ('neger', false),
  ('neuk', false),
  ('nigg', false),
  ('nikker', false),
  ('niquetamere', false),
  ('nude', false),
  ('nutte', false),
  ('onlyfans', false),
  ('pedo', false),
  ('pedophil', false),
  ('pendejo', false),
  ('penis', false),
  ('pijpbek', false),
  ('pijpen', false),
  ('porn', false),
  ('pussy', false),
  ('puta', false),
  ('putain', false),
  ('rapist', false),
  ('retard', false),
  ('salope', false),
  ('scheisse', false),
  ('schlampe', false),
  ('schwuchtel', false),
  ('shit', false),
  ('siegheil', false),
  ('slet', false),
  ('slut', false),
  ('spasti', false),
  ('suicide', false),
  ('sukkel', false),
  ('swastika', false),
  ('tapette', false),
  ('tering', false),
  ('teringlijer', false),
  ('terrorist', false),
  ('twat', false),
  ('tyfus', false),
  ('untermensch', false),
  ('vagina', false),
  ('vergewaltig', false),
  ('verkracht', false),
  ('violador', false),
  ('wank', false),
  ('whitepower', false),
  ('whitepride', false),
  ('whore', false),
  ('wichser', false),
  ('zeik', false),
  ('zorra', false),
  ('anal', true),
  ('ass', true),
  ('cock', true),
  ('cono', true),
  ('culo', true),
  ('cum', true),
  ('fotz', true),
  ('gay', true),
  ('geil', true),
  ('heil', true),
  ('hoe', true),
  ('isis', true),
  ('kut', true),
  ('kys', true),
  ('lul', true),
  ('marica', true),
  ('mongol', true),
  ('mongool', true),
  ('nsfw', true),
  ('pik', true),
  ('pis', true),
  ('poep', true),
  ('polla', true),
  ('prick', true),
  ('pute', true),
  ('puto', true),
  ('rape', true),
  ('reet', true),
  ('sex', true),
  ('tits', true),
  ('trut', true),
  ('verga', true),
  ('wtf', true),
  ('xxx', true);

insert into private.reserved_usernames (name) values
  ('admin'),
  ('administrator'),
  ('anonymous'),
  ('api'),
  ('apple'),
  ('appreview'),
  ('beheer'),
  ('beheerder'),
  ('deleted'),
  ('demo'),
  ('everyone'),
  ('focus'),
  ('focusblok'),
  ('gebruiker'),
  ('help'),
  ('iedereen'),
  ('info'),
  ('me'),
  ('mod'),
  ('moderator'),
  ('noreply'),
  ('null'),
  ('official'),
  ('onbekend'),
  ('owner'),
  ('privacy'),
  ('review'),
  ('reviewer'),
  ('root'),
  ('security'),
  ('service'),
  ('staff'),
  ('supabase'),
  ('support'),
  ('system'),
  ('system32'),
  ('team'),
  ('test'),
  ('tester'),
  ('undefined'),
  ('unknown'),
  ('user'),
  ('verwijderd'),
  ('www');

insert into private.username_allow_words (word) values
  ('scunthorpe'),
  ('supporters'),
  ('badminton'),
  ('bettering'),
  ('dickinson'),
  ('festering'),
  ('homeopath'),
  ('lettering'),
  ('pedologie'),
  ('pedometer'),
  ('pedoscoop'),
  ('supporter'),
  ('therapist'),
  ('benedick'),
  ('catering'),
  ('entering'),
  ('homogeen'),
  ('homologe'),
  ('homoloog'),
  ('shiitake'),
  ('steering'),
  ('tapetten'),
  ('watering'),
  ('analist'),
  ('analyse'),
  ('computa'),
  ('dickens'),
  ('dickson'),
  ('disputa'),
  ('negeren'),
  ('shitake'),
  ('sniggle'),
  ('torpedo'),
  ('analys'),
  ('fickle'),
  ('hoeras'),
  ('imputa'),
  ('negeer'),
  ('nudeln'),
  ('reputa'),
  ('speedo'),
  ('wankel'),
  ('fagot'),
  ('fagus'),
  ('hoera'),
  ('nudel');

insert into private.username_impersonation_terms (term) values
  ('admin'),
  ('appleid'),
  ('applereview'),
  ('applestaff'),
  ('applesupport'),
  ('appreview'),
  ('beheerder'),
  ('customerservice'),
  ('focusapp'),
  ('focusblok'),
  ('focusteam'),
  ('helpdesk'),
  ('klantenservice'),
  ('moderatie'),
  ('moderation'),
  ('moderator'),
  ('official'),
  ('officieel'),
  ('officiel'),
  ('offiziell'),
  ('oficial'),
  ('staffmember'),
  ('supabase'),
  ('support'),
  ('teamfocus');

-- Geeft null als de naam mag, anders 'validation_failed' of 'username_not_allowed'.
create or replace function private.username_problem(p_username text)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_s text;
  v_allow record;
begin
  if p_username is null
     or p_username !~ '^[a-z0-9][a-z0-9_.]{1,18}[a-z0-9_]$'
     or position('..' in p_username) > 0 then
    return 'validation_failed';
  end if;
  if p_username ~ '^(demo|review)[._]' and coalesce(current_setting('focusblok.seeding', true), '') <> 'on' then
    return 'username_not_allowed';
  end if;
  v_s := private.username_leet(replace(replace(p_username, '_', ''), '.', ''));
  for v_allow in
    select a.pattern from private.username_allow_words a order by char_length(a.word) desc, a.word
  loop
    v_s := regexp_replace(v_s, v_allow.pattern, '#', 'g');
  end loop;
  if exists (select 1 from private.reserved_usernames r where v_s ~ ('^' || r.pattern || '$'))
     or exists (
       select 1 from private.blocked_words w
       where (w.exact_only and v_s ~ ('^' || w.pattern || '$')) or (not w.exact_only and v_s ~ w.pattern))
     or exists (select 1 from private.username_impersonation_terms t where v_s ~ t.pattern) then
    return 'username_not_allowed';
  end if;
  return null;
end;
$$;

revoke execute on function private.username_problem(text) from public, anon, authenticated;
