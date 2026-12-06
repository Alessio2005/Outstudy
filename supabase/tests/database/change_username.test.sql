-- pgTAP-tests voor change_username: bezette naam als soft_error en de limiet van 10 per uur.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(4);

create function pg_temp.mk(p_id uuid, p_name text) returns void language sql as $$
  insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
                          raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
  values ('00000000-0000-0000-0000-000000000000', p_id, 'authenticated', 'authenticated',
          p_id || '@users.focusblok.invalid', '', now(),
          jsonb_build_object('provider', 'email', 'username', p_name, 'accepted_privacy_version', 'test',
                             'age_confirmed', true), '{}', now(), now());
$$;
select pg_temp.mk('c1000000-0000-0000-0000-000000000001', 'cu_eerste');
select pg_temp.mk('c1000000-0000-0000-0000-000000000002', 'cu_tweede');
set constraints all immediate;

select set_config('role', 'authenticated', true),
       set_config('request.jwt.claims', '{"sub":"c1000000-0000-0000-0000-000000000001","role":"authenticated"}', true);

select is(public.change_username('cu_tweede') ->> 'code', 'username_taken', 'bezette naam komt terug als username_taken');
select is(current_setting('response.status', true), '409', 'met status 409');

do $$
begin
  for i in 2..10 loop
    perform public.change_username('cu_tweede');
  end loop;
end;
$$;
select throws_matching($$select public.change_username('cu_tweede')$$, 'rate_limited', 'elfde poging binnen een uur geeft rate_limited');

select set_config('role', 'postgres', true), set_config('request.jwt.claims', '', true);
select is((select username from public.profiles where id = 'c1000000-0000-0000-0000-000000000001'), 'cu_eerste',
          'eigen naam is niet veranderd');

select * from finish();
rollback;
