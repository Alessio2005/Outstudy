-- pgTAP: Samen (studiegroepjes, groepsdoel, "nu aan het studeren"). Draaien: `supabase test db`.
-- Scenario: Anna maakt een groepje en nodigt vrienden uit. Bewijst: alleen vrienden, max 4 plekken, accepteren is
-- nodig, alleen gedeelde focusminuten tellen, presence alleen voor groepjes die het mogen zien, blokkeren werkt door,
-- eigenaarschap gaat over, de app kan de tabellen niet rechtstreeks lezen, en de export bevat de groepjes.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(47);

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
create function pg_temp.as_anon() returns void language sql as $$
  select set_config('role', 'anon', true), set_config('request.jwt.claims', '{"role":"anon"}', true);
$$;
create function pg_temp.as_admin() returns void language sql as $$
  select set_config('role', 'postgres', true), set_config('request.jwt.claims', '', true);
$$;
create function pg_temp.api_code(p_sql text) returns text language plpgsql as $$
declare
  v_state text;
  v_msg text;
begin
  execute p_sql;
  return 'geen fout';
exception when others then
  v_state := sqlstate;
  v_msg := sqlerrm;
  begin
    return coalesce((v_msg::jsonb) ->> 'code', v_state);
  exception when others then
    return v_state;   -- geen API-fout maar bijv. 42501 (geen rechten)
  end;
end;
$$;
create function pg_temp.group_id() returns uuid language sql as $$
  select (public.get_samen() -> 'groups' -> 0 ->> 'id')::uuid;
$$;
create function pg_temp.member(p_name text) returns jsonb language sql as $$
  select m from jsonb_array_elements(public.get_samen() -> 'groups' -> 0 -> 'members') m
  where m -> 'user' ->> 'username' = p_name;
$$;
create function pg_temp.member_names() returns text[] language sql as $$
  select coalesce(array_agg(m -> 'user' ->> 'username' order by m -> 'user' ->> 'username'), '{}')
  from jsonb_array_elements(public.get_samen() -> 'groups' -> 0 -> 'members') m;
$$;
grant execute on all functions in schema pg_temp to anon, authenticated;

\set anna '''a5a5a5a5-0000-4000-8000-000000000001'''
\set bram '''b5b5b5b5-0000-4000-8000-000000000002'''
\set cato '''c5c5c5c5-0000-4000-8000-000000000003'''
\set dirk '''d5d5d5d5-0000-4000-8000-000000000004'''
\set eva  '''e5e5e5e5-0000-4000-8000-000000000005'''
\set mal  '''f5f5f5f5-0000-4000-8000-000000000006'''

select pg_temp.mk(:anna, 'sa_anna');
select pg_temp.mk(:bram, 'sa_bram');
select pg_temp.mk(:cato, 'sa_cato');
select pg_temp.mk(:dirk, 'sa_dirk');
select pg_temp.mk(:eva, 'sa_eva');
select pg_temp.mk(:mal, 'sa_mallory');

-- Anna is bevriend met Bram, Cato, Dirk en Eva. Mallory kent niemand.
insert into public.friendships (user_a, user_b)
select least(:anna::uuid, x), greatest(:anna::uuid, x) from unnest(array[:bram, :cato, :dirk, :eva]::uuid[]) x;
-- Anna deelt focustijd (40 min vandaag), Bram niet (maar heeft wel oude cijfers die niet mogen meetellen).
update public.account_settings set share_focus_minutes = true where user_id = :anna;
insert into public.user_stats (user_id, total_focus_minutes) values (:anna, 40);
insert into public.daily_focus (user_id, day, focus_minutes)
values (:anna, (now() at time zone 'Europe/Amsterdam')::date, 40),
       (:bram, (now() at time zone 'Europe/Amsterdam')::date, 999);

-- ---------------------------------------------------------------------------------------------
-- Aanmaken
-- ---------------------------------------------------------------------------------------------
select pg_temp.as_user(:anna);
select is(pg_temp.api_code($$ select public.create_study_group('Tering lijers') $$), 'name_not_allowed',
          'groepsnaam gaat door het woordfilter');
select is(pg_temp.api_code($$ select public.create_study_group('k u t') $$), 'name_not_allowed',
          'losse letters worden aan elkaar geplakt');
select is(pg_temp.api_code($$ select public.create_study_group('   ') $$), 'validation_failed', 'lege naam mag niet');
select is(pg_temp.api_code($$ select public.create_study_group('Sushi thursday') $$), 'geen fout',
          'geen vals alarm over woordgrenzen heen');
select lives_ok($$ select public.remove_from_study_group(pg_temp.group_id()) $$, 'Anna verlaat het testgroepje');
select is(jsonb_array_length(public.get_samen() -> 'groups'), 0, 'laatste lid weg = groepje weg');

select is(public.create_study_group('Bieb-crew', 2400, true) ->> 'name', 'Bieb-crew', 'Anna maakt Bieb-crew');
select is(current_setting('response.status', true), '201', 'aanmaken geeft 201');
select is((public.get_samen() -> 'groups' -> 0 ->> 'weeklyGoalMinutes')::int, 2400, 'groepsdoel standaard 40 uur');
select is(pg_temp.member('sa_anna') ->> 'role', 'owner', 'Anna is eigenaar');

-- ---------------------------------------------------------------------------------------------
-- Uitnodigen: alleen vrienden, max 4 plekken
-- ---------------------------------------------------------------------------------------------
select is(pg_temp.api_code(format('select public.invite_to_study_group(%L, %L)', pg_temp.group_id(), :mal)),
          'not_found', 'geen vriend = niet gevonden');
select lives_ok(format('select public.invite_to_study_group(%L, %L)', pg_temp.group_id(), :bram), 'Bram uitgenodigd');
select lives_ok(format('select public.invite_to_study_group(%L, %L)', pg_temp.group_id(), :cato), 'Cato uitgenodigd');
select lives_ok(format('select public.invite_to_study_group(%L, %L)', pg_temp.group_id(), :dirk), 'Dirk uitgenodigd');
select is(pg_temp.api_code(format('select public.invite_to_study_group(%L, %L)', pg_temp.group_id(), :eva)),
          'group_full', 'vijfde plek bestaat niet');
select is(pg_temp.api_code(format('select public.invite_to_study_group(%L, %L)', pg_temp.group_id(), :bram)),
          'already_member', 'dubbel uitnodigen kan niet');

select pg_temp.as_user(:mal);
select is(jsonb_array_length(public.get_samen() -> 'invites'), 0, 'Mallory ziet niets');
select is(pg_temp.api_code($$ select public.respond_study_group_invite(
            (select id from public.study_groups limit 1), true) $$), '42501',
          'Mallory kan de tabel niet lezen om een id te raden');

select pg_temp.as_user(:bram);
select is(jsonb_array_length(public.get_samen() -> 'groups'), 0, 'Bram zit er nog niet in voor hij accepteert');
select is(public.get_samen() -> 'invites' -> 0 -> 'invitedBy' ->> 'username', 'sa_anna', 'Bram ziet wie hem uitnodigde');
select is(public.respond_study_group_invite((public.get_samen() -> 'invites' -> 0 -> 'group' ->> 'id')::uuid, true, true)
          ->> 'status', 'joined', 'Bram accepteert, met "nu aan het studeren" aan');

select pg_temp.as_user(:cato);
select is(public.respond_study_group_invite((public.get_samen() -> 'invites' -> 0 -> 'group' ->> 'id')::uuid, false)
          ->> 'status', 'declined', 'Cato slaat af');

-- ---------------------------------------------------------------------------------------------
-- Groepsdoel: alleen gedeelde focusminuten
-- ---------------------------------------------------------------------------------------------
select pg_temp.as_user(:anna);
select is(pg_temp.member_names(), array['sa_anna', 'sa_bram', 'sa_dirk'], 'Anna ziet Bram (lid) en Dirk (uitgenodigd)');
select is(pg_temp.member('sa_dirk') ->> 'status', 'invited', 'Dirk staat als uitgenodigd');
select is((pg_temp.member('sa_anna') ->> 'weekMinutes')::int, 40, 'Anna telt 40 minuten');
select ok(pg_temp.member('sa_bram') -> 'weekMinutes' = 'null'::jsonb, 'Bram deelt geen focustijd: geen getal');
select is((public.get_samen() -> 'groups' -> 0 ->> 'weekMinutes')::int, 40, 'groepstotaal telt alleen gedeelde minuten');

-- ---------------------------------------------------------------------------------------------
-- Nu aan het studeren
-- ---------------------------------------------------------------------------------------------
select pg_temp.as_user(:bram);
select lives_ok($$ select public.set_studying(25) $$, 'Bram start een blok');
select pg_temp.as_user(:anna);
select ok(pg_temp.member('sa_bram') ->> 'studyingUntil' is not null, 'Anna ziet dat Bram studeert');
select pg_temp.as_user(:cato);
select is(pg_temp.api_code($$ select public.set_studying(25) $$), 'geen fout', 'Cato (geen groepje) mag het aanroepen');
select pg_temp.as_admin();
select is((select count(*)::int from public.study_presence where user_id = :cato), 0,
          'zonder groepje dat het mag zien wordt niets bewaard');
select pg_temp.as_user(:bram);
select lives_ok(format('select public.set_study_group_live(%L, false)', pg_temp.group_id()), 'Bram zet het uit');
select pg_temp.as_user(:anna);
select ok(pg_temp.member('sa_bram') ->> 'studyingUntil' is null, 'daarna ziet Anna het niet meer');
select pg_temp.as_user(:bram);
select lives_ok($$ select public.stop_studying() $$, 'Bram stopt');

-- ---------------------------------------------------------------------------------------------
-- Rechten
-- ---------------------------------------------------------------------------------------------
select is(pg_temp.api_code(format('select public.update_study_group(%L, %L)', pg_temp.group_id(), 'Overgenomen')),
          'not_found', 'alleen de eigenaar past naam en doel aan');
select is(pg_temp.api_code(format('select public.remove_from_study_group(%L, %L)', pg_temp.group_id(), :anna)),
          'not_found', 'een lid kan de eigenaar niet verwijderen');
select is(pg_temp.api_code($$ select count(*) from public.study_group_members $$), '42501', 'geen directe tabeltoegang');
select is(pg_temp.api_code($$ select count(*) from public.study_presence $$), '42501', 'presence-tabel ook niet');
select pg_temp.as_anon();
select is(pg_temp.api_code($$ select public.get_samen() $$), '42501', 'zonder account geen Samen');

-- ---------------------------------------------------------------------------------------------
-- Blokkeren werkt door
-- ---------------------------------------------------------------------------------------------
select pg_temp.as_user(:dirk);
select lives_ok(format('select public.block_user(%L)', :anna), 'Dirk blokkeert Anna');
select is(jsonb_array_length(public.get_samen() -> 'invites'), 0, 'Anna''s uitnodiging aan Dirk is weg');
select pg_temp.as_user(:bram);
select lives_ok(format('select public.block_user(%L)', :anna), 'Bram blokkeert Anna');
select is(pg_temp.member_names(), array['sa_bram'], 'Bram ziet Anna niet meer in het groepje');
select pg_temp.as_user(:anna);
select is((public.get_samen() -> 'groups' -> 0 ->> 'hiddenMembers')::int, 1, 'Anna ziet alleen dat er 1 lid verborgen is');

-- ---------------------------------------------------------------------------------------------
-- Eigenaar gaat weg, export
-- ---------------------------------------------------------------------------------------------
select pg_temp.as_user(:bram);
select is(jsonb_array_length(public.export_my_data() -> 'studyGroups'), 1, 'export bevat het groepje');
select pg_temp.as_user(:anna);
select lives_ok($$ select public.remove_from_study_group(pg_temp.group_id()) $$, 'Anna (eigenaar) gaat weg');
select pg_temp.as_admin();
select is((select role from public.study_group_members where user_id = :bram), 'owner', 'Bram is nu eigenaar');

select * from finish();
rollback;
