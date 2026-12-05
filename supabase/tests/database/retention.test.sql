-- pgTAP-tests voor de bewaartermijnen (private.run_retention) en de export van sessies.
-- Draaien: `supabase test db`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(16);

create function pg_temp.mk(p_id uuid, p_name text, p_age interval) returns void language sql as $$
  insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
                          raw_app_meta_data, raw_user_meta_data, created_at, updated_at, last_sign_in_at)
  values ('00000000-0000-0000-0000-000000000000', p_id, 'authenticated', 'authenticated',
          p_id || '@users.focusblok.invalid', '', now(),
          jsonb_build_object('provider', 'email', 'username', p_name, 'accepted_privacy_version', 'test',
                             'age_confirmed', true), '{}', now() - p_age, now() - p_age, now() - p_age);
$$;
create function pg_temp.session(p_user uuid, p_age interval) returns uuid language sql as $$
  insert into auth.sessions (id, user_id, created_at, updated_at, refreshed_at, ip, user_agent)
  values (gen_random_uuid(), p_user, now() - p_age, now() - p_age, (now() - p_age) at time zone 'UTC',
          '192.0.2.10', 'FocusBlok/1.0 test')
  returning id;
$$;

-- Actief: laatste inlog 25 maanden terug, maar de sessie is gisteren ververst.
select pg_temp.mk('a1000000-0000-0000-0000-000000000001', 'ret_actief', '25 months');
select pg_temp.session('a1000000-0000-0000-0000-000000000001', '1 day');
-- Inactief: alles ouder dan 24 maanden, met een vriend, cijfers en een oude sessie.
select pg_temp.mk('a1000000-0000-0000-0000-000000000002', 'ret_weg', '25 months');
select pg_temp.session('a1000000-0000-0000-0000-000000000002', '25 months');
-- Beschermd demo-account, ook oud.
select pg_temp.mk('a1000000-0000-0000-0000-000000000003', 'ret_demo', '25 months');
insert into private.protected_usernames (username) values ('ret_demo') on conflict do nothing;
-- Sessies op de grens van 180 dagen.
select pg_temp.mk('a1000000-0000-0000-0000-000000000004', 'ret_sessies', '1 day');
select pg_temp.session('a1000000-0000-0000-0000-000000000004', '181 days');
select pg_temp.session('a1000000-0000-0000-0000-000000000004', '179 days');
set constraints all immediate;

insert into public.friendships (user_a, user_b)
values ('a1000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000002');
insert into public.user_stats (user_id, total_focus_minutes, updated_at)
values ('a1000000-0000-0000-0000-000000000002', 100, now() - interval '25 months');
insert into public.friend_requests (from_user, to_user, created_at) values
  ('a1000000-0000-0000-0000-000000000004', 'a1000000-0000-0000-0000-000000000001', now() - interval '31 days'),
  ('a1000000-0000-0000-0000-000000000004', 'a1000000-0000-0000-0000-000000000003', now() - interval '29 days');

do $$
begin
  if to_regclass('auth.audit_log_entries') is not null then
    insert into auth.audit_log_entries (id, payload, created_at, ip_address) values
      (gen_random_uuid(), '{}', now() - interval '31 days', '192.0.2.10'),
      (gen_random_uuid(), '{}', now() - interval '1 day', '192.0.2.10');
  end if;
end;
$$;

-- Export vóór het opruimen: eigen sessies met IP en user agent, geen sessies van anderen.
select set_config('role', 'authenticated', true),
       set_config('request.jwt.claims', '{"sub":"a1000000-0000-0000-0000-000000000004","role":"authenticated"}', true);
select is(jsonb_array_length(public.export_my_data() -> 'sessions'), 2, 'export bevat de eigen sessies');
select is(public.export_my_data() -> 'sessions' -> 0 ->> 'ipAddress', '192.0.2.10', 'export toont het IP-adres van de sessie');
select ok(public.export_my_data() -> 'account' ? 'lastActiveAt', 'export bevat lastActiveAt');
select set_config('role', 'postgres', true), set_config('request.jwt.claims', '', true);

select ok((private.run_retention() ->> 'inactiveAccounts')::int >= 1, 'opruimen draait en wist een inactief account');

select ok(exists (select 1 from auth.users where id = 'a1000000-0000-0000-0000-000000000001'),
          'account met oude inlog maar recent ververste sessie blijft bestaan');
select ok((select last_active_at > now() - interval '2 days' from public.account_settings
           where user_id = 'a1000000-0000-0000-0000-000000000001'), 'last_active_at komt uit de sessie');
select ok(not exists (select 1 from auth.users where id = 'a1000000-0000-0000-0000-000000000002'),
          'account dat 24 maanden niet gebruikt is, is weg');
select is((select count(*)::int from public.profiles where id = 'a1000000-0000-0000-0000-000000000002'), 0,
          'profiel van het gewiste account is weg');
select is((select count(*)::int from public.friendships where 'a1000000-0000-0000-0000-000000000002' in (user_a, user_b)), 0,
          'vriendschap van het gewiste account is weg');
select is((select count(*)::int from public.user_stats where user_id = 'a1000000-0000-0000-0000-000000000002'), 0,
          'cijfers van het gewiste account zijn weg');
select ok(exists (select 1 from auth.users where id = 'a1000000-0000-0000-0000-000000000003'),
          'beschermd demo-account blijft');
select is((select count(*)::int from auth.sessions where user_id = 'a1000000-0000-0000-0000-000000000004'), 1,
          'sessie van 181 dagen weg, van 179 dagen blijft');
select is((select count(*)::int from public.friend_requests where from_user = 'a1000000-0000-0000-0000-000000000004'), 1,
          'vriendverzoek van 31 dagen weg, van 29 dagen blijft');
select is((select count(*)::int from auth.audit_log_entries where created_at < now() - interval '30 days'), 0,
          'auditlog ouder dan 30 dagen is weg');
select ok(exists (select 1 from auth.audit_log_entries where created_at > now() - interval '2 days'),
          'recente auditlog blijft');
select ok(not has_column_privilege('authenticated', 'public.account_settings', 'last_active_at', 'update'),
          'app kan last_active_at niet zelf wijzigen');

select * from finish();
rollback;
