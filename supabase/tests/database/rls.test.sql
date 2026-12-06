-- pgTAP-tests voor Row Level Security en rechten. Draaien: `supabase test db`.
-- Bewijst dat een gebruiker niet bij andermans gegevens kan, ook niet via de ruwe tabellen.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(48);

-- ---------------------------------------------------------------------------------------------
-- Structuur: RLS overal aan, geen definer-functies in public voor app-rollen, FK's met index
-- ---------------------------------------------------------------------------------------------

select is(
  (select count(*)::int from pg_class c join pg_namespace n on n.oid = c.relnamespace
   where n.nspname in ('public', 'private') and c.relkind = 'r' and not c.relrowsecurity),
  0, 'RLS staat aan op elke tabel in public en private');

select is(
  (select count(*)::int from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.prosecdef
     and (has_function_privilege('anon', p.oid, 'execute') or has_function_privilege('authenticated', p.oid, 'execute'))),
  0, 'geen SECURITY DEFINER-functie in public die anon/authenticated mag uitvoeren');

select is(
  (select count(*)::int from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname in ('public', 'private') and p.prosecdef
     and not exists (select 1 from unnest(coalesce(p.proconfig, '{}')) c where c like 'search_path=%')),
  0, 'elke SECURITY DEFINER-functie heeft een vaste search_path');

select is(
  (select count(*)::int
   from pg_constraint fk
   join pg_namespace n on n.oid = fk.connamespace
   where fk.contype = 'f' and n.nspname in ('public', 'private')
     and not exists (
       select 1 from pg_index i
       where i.indrelid = fk.conrelid
         and (i.indkey::int2[])[0:array_length(fk.conkey, 1) - 1] = fk.conkey)),
  0, 'elke foreign key heeft een index');

select ok(not has_table_privilege('anon', 'public.profiles', 'select'), 'anon kan profiles niet lezen');
select ok(not has_table_privilege('authenticated', 'public.user_stats', 'insert'), 'app kan user_stats niet direct schrijven');
select ok(not has_table_privilege('authenticated', 'public.daily_focus', 'insert'), 'app kan daily_focus niet direct schrijven');
select ok(not has_table_privilege('authenticated', 'public.friendships', 'insert'), 'app kan geen vriendschap direct aanmaken');
select ok(not has_table_privilege('authenticated', 'public.friend_requests', 'insert'), 'app kan geen verzoek direct aanmaken');
select ok(not has_table_privilege('authenticated', 'public.blocks', 'insert'), 'app kan geen blokkade direct aanmaken');
select ok(not has_column_privilege('authenticated', 'public.account_settings', 'banned_at', 'update'), 'app kan banned_at niet wijzigen');
select ok(not has_table_privilege('authenticated', 'private.reports', 'select'), 'app kan meldingen niet lezen');
select ok(not has_table_privilege('authenticated', 'private.invites', 'select'), 'app kan uitnodigingen niet lezen');

-- ---------------------------------------------------------------------------------------------
-- Testgebruikers (zoals de register-functie ze aanmaakt)
-- ---------------------------------------------------------------------------------------------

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

select pg_temp.mk('aaaaaaaa-0000-0000-0000-000000000001', 'test_anna');
select pg_temp.mk('bbbbbbbb-0000-0000-0000-000000000002', 'test_bram');
select pg_temp.mk('cccccccc-0000-0000-0000-000000000003', 'test_cato');

select is((select count(*)::int from public.profiles where username like 'test\_%'), 3, 'trigger maakt profielen aan');

-- Directe signup zonder register-gegevens wordt geweigerd bij commit.
select throws_ok($$
  insert into auth.users (instance_id, id, aud, role, email, encrypted_password, raw_app_meta_data, created_at, updated_at)
  values ('00000000-0000-0000-0000-000000000000', 'dddddddd-0000-0000-0000-000000000004', 'authenticated',
          'authenticated', 'x@example.com', '', '{"provider":"email"}', now(), now());
  set constraints all immediate;
$$, '42501', null, 'account zonder register-gegevens wordt geweigerd');

-- Ongepaste naam wordt geweigerd, ook via de trigger.
select throws_ok($$ select pg_temp.mk('eeeeeeee-0000-0000-0000-000000000005', 'k4nker_x') $$,
                 '22023', null, 'woordfilter in de trigger');

-- Anna en Bram worden vrienden; Cato staat erbuiten. Bram en Cato delen cijfers.
insert into public.friendships (user_a, user_b)
values ('aaaaaaaa-0000-0000-0000-000000000001', 'bbbbbbbb-0000-0000-0000-000000000002');
update public.account_settings set share_focus_minutes = true, share_xp = true
where user_id in ('bbbbbbbb-0000-0000-0000-000000000002', 'cccccccc-0000-0000-0000-000000000003');
insert into public.user_stats (user_id, total_focus_minutes, xp) values
  ('bbbbbbbb-0000-0000-0000-000000000002', 300, 50),
  ('cccccccc-0000-0000-0000-000000000003', 900, 70);
insert into public.daily_focus (user_id, day, focus_minutes) values
  ('bbbbbbbb-0000-0000-0000-000000000002', current_date, 60),
  ('cccccccc-0000-0000-0000-000000000003', current_date, 90);
insert into public.blocks (blocker, blocked)
values ('cccccccc-0000-0000-0000-000000000003', 'aaaaaaaa-0000-0000-0000-000000000001');
insert into private.reports (reporter_id, reported_id, reported_username, reason)
values ('cccccccc-0000-0000-0000-000000000003', 'aaaaaaaa-0000-0000-0000-000000000001', 'test_anna', 'other');

-- ---------------------------------------------------------------------------------------------
-- Als Anna
-- ---------------------------------------------------------------------------------------------
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-000000000001');

select results_eq($$ select username from public.profiles order by username $$,
                  array['test_anna', 'test_bram'], 'Anna ziet alleen zichzelf en vriend Bram');
select is((select count(*)::int from public.account_settings), 1, 'Anna ziet alleen haar eigen instellingen');
select is((select count(*)::int from public.user_stats), 0, 'Anna ziet de ruwe cijfers van Bram niet');
select is((select count(*)::int from public.daily_focus), 0, 'Anna ziet geen dagcijfers van anderen');
select is((select count(*)::int from public.blocks), 0, 'Anna ziet niet dat Cato haar blokkeerde');
select is((select count(*)::int from public.friendships), 1, 'Anna ziet alleen haar eigen vriendschap');

select throws_ok($$ select * from private.reports $$, '42501', null, 'Anna kan private.reports niet lezen');
select throws_ok($$ insert into public.user_stats (user_id, xp) values ('aaaaaaaa-0000-0000-0000-000000000001', 1) $$,
                 '42501', null, 'Anna kan niet zelf cijfers in de tabel schrijven');
select throws_ok($$ insert into public.friendships (user_a, user_b)
                    values ('aaaaaaaa-0000-0000-0000-000000000001', 'cccccccc-0000-0000-0000-000000000003') $$,
                 '42501', null, 'Anna kan geen vriendschap afdwingen');

update public.account_settings set share_xp = true where user_id = 'bbbbbbbb-0000-0000-0000-000000000002';
update public.account_settings set share_xp = false where user_id = 'cccccccc-0000-0000-0000-000000000003';
select pg_temp.as_admin();
select is((select share_xp from public.account_settings where user_id = 'cccccccc-0000-0000-0000-000000000003'),
          true, 'Anna kan de instellingen van Cato niet wijzigen');
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-000000000001');

delete from public.friend_requests;
delete from public.blocks;
select pg_temp.as_admin();
select is((select count(*)::int from public.blocks where blocker = 'cccccccc-0000-0000-0000-000000000003'), 1, 'Anna kan de blokkade van Cato niet verwijderen');
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-000000000001');

-- Leaderboard: jij + vrienden die delen. Cato (geen vriend) nooit.
select is(
  (select jsonb_path_query_array(public.get_leaderboard('all', 'focusMinutes'), '$.entries[*].user.username')),
  '["test_bram"]'::jsonb, 'leaderboard toont alleen delende vrienden');
select is(
  (select jsonb_path_query_array(public.get_leaderboard('week', 'focusMinutes'), '$.entries[*].value')),
  '[60]'::jsonb, 'weekwaarde komt uit de dagcijfers');

-- Opzoeken: Cato heeft Anna geblokkeerd, dus voor Anna bestaat Cato niet.
select is(public.lookup_user('test_cato') ->> 'code', 'not_found', 'geblokkeerd ziet eruit als onbekend');
select is(public.lookup_user('test_bram') ->> 'username', 'test_bram', 'lookup vindt een bestaande naam');

-- Export bevat geen gegevens van anderen.
select is(public.export_my_data() -> 'profile' ->> 'username', 'test_anna', 'export is van Anna zelf');
select is(jsonb_array_length(public.export_my_data() -> 'reportsYouMade'), 0, 'export toont geen meldingen óver Anna');

-- Gebruikersnaam wijzigen: bezet en ongepast.
select is(public.change_username('test_bram') ->> 'code', 'username_taken', 'bezette naam wordt geweigerd (soft_error 409)');
select throws_ok($$ select public.change_username('admin') $$, 'PGRST', null, 'gereserveerde naam wordt geweigerd');
select is(public.change_username('anna_nieuw') ->> 'username', 'anna_nieuw', 'naam wijzigen werkt');
select throws_ok($$ select public.change_username('anna_weer') $$, 'PGRST', null, 'maar maximaal één keer per 30 dagen');

-- ---------------------------------------------------------------------------------------------
-- Als Bram: delen uitzetten wist cijfers
-- ---------------------------------------------------------------------------------------------
select pg_temp.as_user('bbbbbbbb-0000-0000-0000-000000000002');
update public.account_settings set share_focus_minutes = false where user_id = 'bbbbbbbb-0000-0000-0000-000000000002';
select is((select count(*)::int from public.daily_focus), 0, 'delen uitzetten wist dagcijfers');
select is((select total_focus_minutes from public.user_stats), null, 'delen uitzetten wist het totaal');
select is((select xp from public.user_stats), 50, 'xp (nog gedeeld) blijft staan');

-- Upload van niet-gedeelde cijfers wordt genegeerd.
select public.upload_stats(null, jsonb_build_array(jsonb_build_object('date', current_date, 'focusMinutes', 30)), 30, 60, 3);
select is((select count(*)::int from public.daily_focus), 0, 'niet-gedeelde dagcijfers worden niet opgeslagen');
select is((select streak from public.user_stats), null, 'niet-gedeelde streak wordt niet opgeslagen');
select is((select xp from public.user_stats), 60, 'gedeelde xp wordt bijgewerkt');

-- ---------------------------------------------------------------------------------------------
-- Anoniem
-- ---------------------------------------------------------------------------------------------
select pg_temp.as_anon();
select throws_ok($$ select * from public.profiles $$, '42501', null, 'anon kan geen profielen lezen');
select throws_ok($$ select public.get_leaderboard() $$, '42501', null, 'anon kan het leaderboard niet opvragen');
select matches(public.resolve_login('bestaat_niet'), '^[0-9a-f-]{36}@users\.focusblok\.invalid$', 'resolve_login geeft altijd een adres');

-- ---------------------------------------------------------------------------------------------
-- Account verwijderen wist alles (cascade)
-- ---------------------------------------------------------------------------------------------
select pg_temp.as_admin();
delete from auth.users where id = 'aaaaaaaa-0000-0000-0000-000000000001';
select is(
  (select count(*)::int from public.profiles where id = 'aaaaaaaa-0000-0000-0000-000000000001')
  + (select count(*)::int from public.account_settings where user_id = 'aaaaaaaa-0000-0000-0000-000000000001')
  + (select count(*)::int from public.friendships where 'aaaaaaaa-0000-0000-0000-000000000001' in (user_a, user_b))
  + (select count(*)::int from public.blocks where 'aaaaaaaa-0000-0000-0000-000000000001' in (blocker, blocked))
  + (select count(*)::int from private.reports where reported_id = 'aaaaaaaa-0000-0000-0000-000000000001'),
  0, 'na verwijderen is niets van Anna over');
insert into private.reports (reporter_id, reported_id, reported_username, reason)
values ('bbbbbbbb-0000-0000-0000-000000000002', 'cccccccc-0000-0000-0000-000000000003', 'test_cato', 'cheating');
delete from auth.users where id = 'bbbbbbbb-0000-0000-0000-000000000002';
select is((select count(*)::int from private.reports where reported_id = 'cccccccc-0000-0000-0000-000000000003' and reporter_id is null),
          1, 'melding van een verwijderd account blijft, maar geanonimiseerd');

select * from finish();
rollback;
