-- pgTAP-tests voor inloggen met Apple of Google: koppeltabel, signInMethod en rechten.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(8);

create function pg_temp.mk(p_id uuid, p_name text) returns void language sql as $$
  insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
                          raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
  values ('00000000-0000-0000-0000-000000000000', p_id, 'authenticated', 'authenticated',
          p_id || '@users.focusblok.invalid', '', now(),
          jsonb_build_object('provider', 'email', 'username', p_name, 'accepted_privacy_version', 'test',
                             'age_confirmed', true), '{}', now(), now());
$$;
select pg_temp.mk('d1000000-0000-0000-0000-000000000001', 'so_apple');
select pg_temp.mk('d1000000-0000-0000-0000-000000000002', 'so_wacht');
set constraints all immediate;

select is(private.me_json('d1000000-0000-0000-0000-000000000002') ->> 'signInMethod', 'password',
          'zonder koppeling is de inlogmethode wachtwoord');

select public.svc_social_link('apple', 'apple-sub-1', 'd1000000-0000-0000-0000-000000000001', 'rt-1');
select is(private.me_json('d1000000-0000-0000-0000-000000000001') ->> 'signInMethod', 'apple',
          'na koppelen is de inlogmethode apple');
select is(public.svc_social_user('apple', 'apple-sub-1'), 'd1000000-0000-0000-0000-000000000001'::uuid,
          'de aanbieder-ID vindt het account');
select is(public.svc_social_user('google', 'apple-sub-1'), null, 'dezelfde ID bij een andere aanbieder is een ander account');
select is(public.svc_social_get('d1000000-0000-0000-0000-000000000001') ->> 'appleRefreshToken', 'rt-1',
          'het Apple-token is opvraagbaar voor het intrekken');
select throws_ok($$ select public.svc_social_link('google', 'g-1', 'd1000000-0000-0000-0000-000000000001', null) $$,
                 '23505', null, 'een account kan maar één Apple- of Google-koppeling hebben');

select set_config('role', 'authenticated', true);
select throws_ok($$ select * from private.social_identities $$, '42501', null, 'koppelingen zijn onleesbaar voor de app');
select throws_ok($$ select public.svc_social_get('d1000000-0000-0000-0000-000000000001') $$, '42501', null,
                 'service-functies niet voor de app');

select * from finish();
rollback;
