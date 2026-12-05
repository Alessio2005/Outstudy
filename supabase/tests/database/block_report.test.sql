-- pgTAP: blokkeren en melden van begin tot eind via de RPC's die de app aanroept (Apple-richtlijn 1.2).
-- Draaien: `supabase test db`. Scenario: Anna, Bram en Cato; Anna blokkeert Bram en meldt hem.
-- Bewijst: blokkeren is direct en wederzijds onzichtbaar, de geblokkeerde merkt niets anders dan "niet gevonden" (404),
-- meldingen komen aan met reden en naam van dat moment, en zijn alleen voor de beheerder zichtbaar.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(34);

create function pg_temp.mk(p_id uuid, p_name text) returns void language sql as $$
  insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
                          raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
  values ('00000000-0000-0000-0000-000000000000', p_id, 'authenticated', 'authenticated',
          p_id || '@users.focusblok.invalid', '', now(),
          jsonb_build_object('provider', 'email', 'username', p_name, 'accepted_privacy_version', 'test',
                             'age_confirmed', true), '{}', now(), now());
$$;
create function pg_temp.as_user(p_id uuid) returns void language sql as $$
  select set_config('role', 'authenticated', true),
         set_config('request.jwt.claims', json_build_object('sub', p_id, 'role', 'authenticated')::text, true),
         set_config('response.status', '', true);
$$;
create function pg_temp.as_admin() returns void language sql as $$
  select set_config('role', 'postgres', true), set_config('request.jwt.claims', '', true);
$$;
create function pg_temp.status() returns text language sql as $$
  select coalesce(nullif(current_setting('response.status', true), ''), '200');
$$;
create function pg_temp.board_names(p_metric text default 'xp') returns text[] language sql as $$
  select coalesce(array_agg(e -> 'user' ->> 'username' order by e -> 'user' ->> 'username'), '{}')
  from jsonb_array_elements(public.get_leaderboard('all', p_metric) -> 'entries') e;
$$;

\set anna '''a1a1a1a1-0000-4000-8000-000000000001'''
\set bram '''b2b2b2b2-0000-4000-8000-000000000002'''
\set cato '''c3c3c3c3-0000-4000-8000-000000000003'''

select pg_temp.mk(:anna, 'br_anna');
select pg_temp.mk(:bram, 'br_bram');
select pg_temp.mk(:cato, 'br_cato');

-- Anna-Bram en Anna-Cato zijn vrienden, iedereen deelt XP.
insert into public.friendships (user_a, user_b) values (least(:anna::uuid, :bram::uuid), greatest(:anna::uuid, :bram::uuid)),
  (least(:anna::uuid, :cato::uuid), greatest(:anna::uuid, :cato::uuid));
update public.account_settings set share_xp = true where user_id in (:anna, :bram, :cato);
insert into public.user_stats (user_id, xp) values (:anna, 10), (:bram, 20), (:cato, 30);
-- Bram heeft ook nog een open verzoek naar Cato.
insert into public.friend_requests (from_user, to_user) values (:bram, :cato);

-- ---------------------------------------------------------------------------------------------
-- Vóór het blokkeren
-- ---------------------------------------------------------------------------------------------
select pg_temp.as_user(:anna);
select is(pg_temp.board_names(), array['br_anna', 'br_bram', 'br_cato'], 'Anna ziet Bram en Cato op het leaderboard');
select pg_temp.as_user(:bram);
select is(pg_temp.board_names(), array['br_anna', 'br_bram'], 'Bram ziet Anna op het leaderboard');

-- ---------------------------------------------------------------------------------------------
-- Anna blokkeert Bram
-- ---------------------------------------------------------------------------------------------
select pg_temp.as_user(:anna);
select lives_ok(format('select public.block_user(%L)', :bram), 'Anna blokkeert Bram');
select lives_ok(format('select public.block_user(%L)', :bram), 'nog een keer blokkeren is geen fout (idempotent)');
select is((public.get_blocks() -> 'blocked' -> 0 ->> 'username'), 'br_bram', 'Bram staat in Anna''s blokkeerlijst');
select is(pg_temp.board_names(), array['br_anna', 'br_cato'], 'Bram is direct van Anna''s leaderboard af');
select is(jsonb_array_length(public.get_friends() -> 'friends'), 1, 'de vriendschap met Bram is verbroken');
select results_eq($$ select username from public.profiles order by username $$,
                  array['br_anna', 'br_cato'], 'Anna kan Brams profiel niet meer lezen');

select pg_temp.as_user(:bram);
select is(pg_temp.board_names(), array['br_bram'], 'Anna is ook van Brams leaderboard af');
select is((select count(*)::int from public.blocks), 0, 'Bram ziet niet dat hij geblokkeerd is');
select is((select count(*)::int from public.profiles where id = :anna), 0, 'Bram kan Anna''s profiel niet lezen');

-- 404 in plaats van "geblokkeerd": Bram kan niet afleiden dat Anna hem blokkeerde.
select is(public.lookup_user('br_anna') ->> 'code', 'not_found', 'Bram zoekt Anna: niet gevonden');
select is(pg_temp.status(), '404', 'met HTTP-status 404');
select pg_temp.as_user(:bram);
select is(public.lookup_user('br_bestaat_niet') ->> 'code', 'not_found', 'zelfde antwoord als voor een onbekende naam');
select is(public.send_friend_request('br_anna') ->> 'code', 'not_found', 'Bram kan Anna geen nieuw verzoek sturen (404)');

-- Andersom: Anna zoekt Bram ook niet meer (blokkade werkt beide kanten op).
select pg_temp.as_user(:anna);
select is(public.lookup_user('br_bram') ->> 'code', 'not_found', 'Anna vindt Bram niet zolang de blokkade staat');

-- Een uitnodigingscode van Anna werkt niet voor Bram.
select pg_temp.as_user(:anna);
select public.create_invite() ->> 'code' as anna_code \gset
select pg_temp.as_user(:bram);
select is(public.send_friend_request(null, :'anna_code') ->> 'code', 'not_found',
          'Bram kan Anna ook niet via haar uitnodigingscode toevoegen');
select pg_temp.as_admin();

-- Brams verzoek aan Cato blijft gewoon bestaan: blokkeren raakt alleen Anna en Bram.
select is((select count(*)::int from public.friend_requests where from_user = :bram and to_user = :cato), 1,
          'andere relaties van Bram blijven intact');

-- ---------------------------------------------------------------------------------------------
-- Anna meldt Bram
-- ---------------------------------------------------------------------------------------------
select pg_temp.as_user(:anna);
select is(public.report_user(:bram, 'username', '  ongepaste naam  ') ->> 'status', 'accepted', 'melden lukt, ook na blokkeren');
select is(pg_temp.status(), '202', 'met HTTP-status 202');
select throws_like(format('select public.report_user(%L, %L)', :bram, 'boos'), '%validation_failed%',
                   'onbekende reden wordt geweigerd');
select throws_like(format('select public.report_user(%L, %L, %L)', :bram, 'other', repeat('x', 501)),
                   '%validation_failed%', 'toelichting langer dan 500 tekens wordt geweigerd');
select pg_temp.as_user(:anna);
select is(public.report_user(:anna, 'other') ->> 'code', 'not_found', 'jezelf melden kan niet');
select pg_temp.as_user(:anna);
select is(public.report_user('00000000-0000-4000-8000-00000000dead', 'other') ->> 'code', 'not_found',
          'onbekend account melden geeft 404');
select throws_ok($$ select * from private.reports $$, '42501', null, 'de app kan meldingen niet lezen');

-- Bram (geblokkeerd) kan Anna nog steeds melden: melden staat los van blokkades.
select pg_temp.as_user(:bram);
select is(public.report_user(:anna, 'harassment') ->> 'status', 'accepted', 'geblokkeerde kan zelf ook melden');

-- ---------------------------------------------------------------------------------------------
-- Beheerder: melding komt aan en wordt afgehandeld
-- ---------------------------------------------------------------------------------------------
select pg_temp.as_admin();
select is((select count(*)::int from private.open_reports() where reported_id = :bram), 1, 'melding over Bram staat open');
select is((select details from private.open_reports() where reported_id = :bram), 'ongepaste naam',
          'toelichting is bijgesneden opgeslagen');
select is((select reported_username from private.open_reports() where reported_id = :bram), 'br_bram',
          'naam van het moment van melden blijft bewaard, ook als Bram later hernoemt');
select lives_ok(format($$ select private.force_rename(%L) $$, :bram), 'beheerder hernoemt Bram');
select lives_ok($$ select private.resolve_report(id, 'naam vervangen') from private.open_reports() $$,
                'beheerder sluit de meldingen');
select is((select count(*)::int from private.open_reports()), 0, 'geen open meldingen meer');

select pg_temp.as_user(:anna);
select lives_ok(format('select public.unblock_user(%L)', :bram), 'Anna deblokkeert Bram');
select is(jsonb_array_length(public.get_friends() -> 'friends'), 1, 'deblokkeren maakt geen vriendschap terug');

select * from finish();
rollback;
