-- Securitytests fase 2 (docs/security-test-rapport.md): IDOR/BOLA met meerdere gebruikers, scoremanipulatie,
-- tijdzone, enumeratie en bewaartermijn. Draaien: `supabase test db` (naast rls.test.sql).
-- Rollen: anna en bram zijn vrienden, bram heeft een open verzoek aan cato, mallory is de aanvaller.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(53);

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
         set_config('request.jwt.claims', json_build_object('sub', p_id, 'role', 'authenticated')::text, true);
$$;
create function pg_temp.as_anon() returns void language sql as $$
  select set_config('role', 'anon', true), set_config('request.jwt.claims', '{"role":"anon"}', true);
$$;
create function pg_temp.as_admin() returns void language sql as $$
  select set_config('role', 'postgres', true), set_config('request.jwt.claims', '', true);
$$;
-- Verwacht een API-fout met deze code (private.fail gooit PGRST met JSON in de message).
create function pg_temp.api_code(p_sql text) returns text language plpgsql as $$
begin
  execute p_sql;
  return 'geen fout';
exception when others then
  return coalesce((sqlerrm::jsonb) ->> 'code', sqlstate);
end;
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

-- a = anna, b = bram, c = cato, m = mallory
select pg_temp.mk('a0000000-0000-4000-8000-000000000001', 'sec_anna');
select pg_temp.mk('b0000000-0000-4000-8000-000000000002', 'sec_bram');
select pg_temp.mk('c0000000-0000-4000-8000-000000000003', 'sec_cato');
select pg_temp.mk('e0000000-0000-4000-8000-000000000004', 'sec_mallory');

insert into public.friendships (user_a, user_b)
values ('a0000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-000000000002');
insert into public.friend_requests (id, from_user, to_user)
values ('f0000000-0000-4000-8000-0000000000bc', 'b0000000-0000-4000-8000-000000000002', 'c0000000-0000-4000-8000-000000000003');
update public.account_settings set share_focus_minutes = true, share_xp = true, share_streak = true;
insert into public.user_stats (user_id, total_focus_minutes, xp, streak, updated_at)
values ('a0000000-0000-4000-8000-000000000001', 100, 100, 2, now() - interval '1 hour');
insert into private.invites (user_id, code_hash, expires_at)
values ('a0000000-0000-4000-8000-000000000001', extensions.digest('ANNACODE', 'sha256'), now() + interval '1 day');

-- ---------------------------------------------------------------------------------------------
-- 1. IDOR/BOLA: Mallory probeert bij objecten van anderen te komen
-- ---------------------------------------------------------------------------------------------
select pg_temp.as_user('e0000000-0000-4000-8000-000000000004');

select is((select count(*)::int from public.profiles), 1, 'Mallory ziet alleen haar eigen profiel');
select is((select count(*)::int from public.account_settings), 1, 'Mallory ziet alleen haar eigen instellingen');
select is((select count(*)::int from public.user_stats), 0, 'Mallory ziet geen ruwe cijfers van anderen');
select is((select count(*)::int from public.friendships), 0, 'Mallory ziet geen vriendschappen van anderen');
select is((select count(*)::int from public.friend_requests), 0, 'Mallory ziet geen verzoeken van anderen');

select is(pg_temp.api_code($$ select public.accept_friend_request('f0000000-0000-4000-8000-0000000000bc') $$),
          'not_found', 'Mallory kan het verzoek van Bram aan Cato niet accepteren');
select public.delete_friend_request('f0000000-0000-4000-8000-0000000000bc');
select public.remove_friend('a0000000-0000-4000-8000-000000000001');
delete from public.friendships;
delete from public.friend_requests;
update public.account_settings set share_xp = false where user_id <> 'e0000000-0000-4000-8000-000000000004';
select throws_ok($$ update public.user_stats set xp = 999999 $$, '42501', null, 'user_stats is niet direct schrijfbaar');
select pg_temp.as_admin();
select is((select count(*)::int from public.friend_requests where id = 'f0000000-0000-4000-8000-0000000000bc'), 1,
          'Mallory kan het verzoek van Bram aan Cato niet verwijderen');
select is((select count(*)::int from public.friendships), 1, 'Mallory kan de vriendschap Anna-Bram niet verbreken');
select is((select count(*)::int from public.account_settings where share_xp), 4, 'Mallory kan andermans instellingen niet wijzigen');
select is((select xp from public.user_stats where user_id = 'a0000000-0000-4000-8000-000000000001'), 100,
          'Mallory kan andermans cijfers niet wijzigen');

select pg_temp.as_user('e0000000-0000-4000-8000-000000000004');
select throws_ok($$ update public.account_settings set banned_at = null $$, '42501', null, 'banned_at is niet schrijfbaar');
select throws_ok($$ update public.profiles set username = 'overgenomen' $$, '42501', null, 'profiles is niet direct schrijfbaar');
select throws_ok($$ insert into public.friend_requests (from_user, to_user)
                    values ('a0000000-0000-4000-8000-000000000001', 'e0000000-0000-4000-8000-000000000004') $$,
                 '42501', null, 'Mallory kan geen verzoek namens Anna aanmaken');
select throws_ok($$ select * from private.invites $$, '42501', null, 'uitnodigingscodes zijn onleesbaar');
select throws_ok($$ select * from private.rate_limits $$, '42501', null, 'rate-limit-tellers zijn onleesbaar');
select throws_ok($$ select private.ban_user('a0000000-0000-4000-8000-000000000001') $$, '42501', null,
                 'moderatiefuncties zijn niet aan te roepen');
select throws_ok($$ select private.run_retention() $$, '42501', null, 'opschoontaak is niet aan te roepen');
select throws_ok($$ select public.svc_hit_rate_limit('x', 1, 1) $$, '42501', null, 'service-functies niet voor de app');

-- Leaderboard en export bevatten nooit gegevens van niet-vrienden.
select is(jsonb_array_length(public.get_leaderboard('all', 'xp') -> 'entries'), 0,
          'leaderboard van Mallory toont niemand anders');
select is((select count(*)::int from jsonb_array_elements(public.export_my_data() -> 'friends')), 0,
          'export van Mallory bevat geen vrienden van anderen');
select is(public.get_friend_requests(), '{"incoming": [], "outgoing": []}'::jsonb, 'get_friend_requests lekt niets');
select is(public.get_friends(), '{"friends": []}'::jsonb, 'get_friends lekt niets');

-- Blokkeren: Mallory blokkeert Anna; Anna ziet dat niet en kan Mallory niet meer vinden of uitnodigen.
select public.block_user('a0000000-0000-4000-8000-000000000001');
select pg_temp.as_user('a0000000-0000-4000-8000-000000000001');
select is((select count(*)::int from public.blocks), 0, 'Anna ziet niet dat ze geblokkeerd is');
select is(public.lookup_user('sec_mallory') ->> 'code', 'not_found', 'geblokkeerd account is onvindbaar');
select is(public.send_friend_request('sec_mallory') ->> 'code', 'not_found', 'geen verzoek naar wie jou blokkeerde');
select pg_temp.as_user('e0000000-0000-4000-8000-000000000004');
select is(public.send_friend_request(null, 'ANNA-CODE') ->> 'code', 'not_found', 'uitnodiging van geblokkeerde werkt niet');

-- Uitnodigingscode raden: elke mislukte poging telt mee voor de limiet (30 per uur).
select pg_temp.as_user('c0000000-0000-4000-8000-000000000003');
select is((select count(*)::int from generate_series(1, 30) g
           where public.send_friend_request(null, 'GOK' || g) ->> 'code' = 'not_found'), 30, '30 foute codes');
select is(pg_temp.api_code($$ select public.send_friend_request(null, 'ANNACODE') $$), 'rate_limited',
          'daarna is ook de juiste code geblokkeerd (geen brute force)');

-- ---------------------------------------------------------------------------------------------
-- 2. Enumeratie zonder account
-- ---------------------------------------------------------------------------------------------
select pg_temp.as_anon();
select is((select count(*)::int from generate_series(1, 200) g
           where public.resolve_login('niemand_' || g) ~ '^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}@'),
          200, 'nep-inlogadressen zijn niet te onderscheiden van echte (UUID v4)');
select is(public.resolve_login('Niemand_1'), public.resolve_login('niemand_1'), 'nep-adres is stabiel');
select throws_ok($$ select public.lookup_user('sec_anna') $$, '42501', null, 'anon kan niet opzoeken');
select throws_ok($$ select * from public.account_settings $$, '42501', null, 'anon kan geen instellingen lezen');

-- ---------------------------------------------------------------------------------------------
-- 3. Gemanipuleerde scores
-- ---------------------------------------------------------------------------------------------
select pg_temp.as_user('b0000000-0000-4000-8000-000000000002');
select is(pg_temp.api_code($$ select public.upload_stats('Europe/Amsterdam', '[]', 100000000, null, null) $$),
          'validation_failed', 'totaal groter dan sinds de start van de app mogelijk is: geweigerd');
select is(pg_temp.api_code($$ select public.upload_stats('Europe/Amsterdam', '[]', null, null, 5000) $$),
          'validation_failed', 'streak langer dan de app bestaat: geweigerd');
select is(pg_temp.api_code(format($$ select public.upload_stats('Europe/Amsterdam',
            '[{"date": "%s", "focusMinutes": 10}]', 10, null, null) $$,
            ((now() at time zone 'Europe/Amsterdam')::date + 1))), 'validation_failed', 'dag in de toekomst: geweigerd');
select is(pg_temp.api_code(format($$ select public.upload_stats('Pacific/Kiritimati',
            '[{"date": "%s", "focusMinutes": 1440}]', 1440, null, null) $$,
            ((now() at time zone 'Pacific/Kiritimati')::date))), 'implausible_stats',
          'meer minuten vandaag dan er voorbij zijn: geweigerd');
select is(pg_temp.api_code($$ select public.upload_stats('Europe/Amsterdam', '[]', 50, 60, null) $$),
          'implausible_stats', 'XP hoger dan focusminuten: geweigerd');
-- Eerste upload (geen vorige waarde) mag binnen de absolute grenzen; daarna begrenst de tijd de groei.
select lives_ok($$ select public.upload_stats('Europe/Amsterdam', '[]', 600, 600, 3) $$, 'eerste upload mag');
select is(pg_temp.api_code($$ select public.upload_stats('Europe/Amsterdam', '[]', 5000, null, null) $$),
          'implausible_stats', 'totaal +4400 minuten binnen een paar seconden: geweigerd');
select is(pg_temp.api_code($$ select public.upload_stats('Europe/Amsterdam', '[]', null, 5000, null) $$),
          'implausible_stats', 'XP +4400 binnen een paar seconden: geweigerd');
select is(pg_temp.api_code($$ select public.upload_stats('Europe/Amsterdam', '[]', null, null, 30) $$),
          'implausible_stats', 'streak +27 op één dag: geweigerd');
select lives_ok($$ select public.upload_stats('Europe/Amsterdam', '[]', 605, 605, 4) $$, 'normale groei mag');
select lives_ok($$ select public.upload_stats('Europe/Amsterdam', '[]', 300, 300, 0) $$, 'dalen mag (herinstallatie)');
select pg_temp.as_admin();
update public.user_stats set updated_at = now() - interval '2 hours' where user_id = 'b0000000-0000-4000-8000-000000000002';
select pg_temp.as_user('b0000000-0000-4000-8000-000000000002');
select lives_ok($$ select public.upload_stats('Europe/Amsterdam', '[]', 400, 400, 1) $$, '+100 minuten na 2 uur mag');
select is((select xp from public.user_stats), 400, 'en wordt opgeslagen');

-- ---------------------------------------------------------------------------------------------
-- 4. Tijdzone alleen als er iets gedeeld wordt
-- ---------------------------------------------------------------------------------------------
select pg_temp.as_user('c0000000-0000-4000-8000-000000000003');
update public.account_settings set time_zone = 'Asia/Tokyo';
select is((select time_zone from public.account_settings), 'Asia/Tokyo', 'met delen aan mag de tijdzone gezet worden');
update public.account_settings set share_focus_minutes = false, share_xp = false, share_streak = false;
select is((select time_zone from public.account_settings), 'Europe/Amsterdam', 'alles uit zet de tijdzone terug');
select public.upload_stats('America/New_York', '[]', null, null, null);
select is((select time_zone from public.account_settings), 'Europe/Amsterdam', 'upload zonder delen slaat geen tijdzone op');
update public.account_settings set time_zone = 'Asia/Tokyo';
select is((select time_zone from public.account_settings), 'Europe/Amsterdam', 'ook direct zetten kan niet zonder delen');

-- ---------------------------------------------------------------------------------------------
-- 5. Bewaartermijn: wie alleen tokens ververst, is actief
-- ---------------------------------------------------------------------------------------------
select pg_temp.as_admin();
update auth.users set created_at = now() - interval '3 years', last_sign_in_at = now() - interval '3 years'
where id in ('a0000000-0000-4000-8000-000000000001', 'e0000000-0000-4000-8000-000000000004');
delete from public.user_stats where user_id = 'a0000000-0000-4000-8000-000000000001';
insert into auth.sessions (id, user_id, created_at, updated_at, refreshed_at)
values (gen_random_uuid(), 'a0000000-0000-4000-8000-000000000001', now() - interval '3 years', now() - interval '1 day',
        (now() - interval '1 day')::timestamp);
select private.run_retention();
select is((select count(*)::int from auth.users where id = 'a0000000-0000-4000-8000-000000000001'), 1,
          'actieve gebruiker (token gisteren ververst) blijft bestaan');
select is((select count(*)::int from auth.users where id = 'e0000000-0000-4000-8000-000000000004'), 0,
          'echt inactieve gebruiker wordt verwijderd');
select is((select count(*)::int from public.blocks where blocker = 'e0000000-0000-4000-8000-000000000004'), 0,
          'en zijn blokkades zijn mee verwijderd');

select * from finish();
rollback;
