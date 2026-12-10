-- Outstudy: Samen (fase 5) — studiegroepjes, groepsdoel van de week en "nu aan het studeren".
-- Ontwerp: docs/samen-ontwerp.md. Contract: docs/supabase-contract.md › Samen.
--
-- Uitgangspunten
-- * Een groepje heeft hooguit 4 plekken (leden + openstaande uitnodigingen). Je zit in hooguit 3 groepjes.
-- * Je nodigt alleen vrienden uit; zij moeten zelf accepteren. Vrienden worden blijft via de bestaande
--   uitnodigingscode/-link (create_invite / send_friend_request): daar verandert niets.
-- * Gedeeld binnen een groepje: gebruikersnaam, focusminuten van deze week (alleen als je focustijd deelt) en,
--   als je dat per groepje aanzet, of je nu een blok doet en tot wanneer. Nooit gezondheidsdata, Schermtijd-gegevens,
--   taken of vakken. De presence-tabel heeft daar ook geen kolommen voor.
-- * Blokkeren werkt door: wie elkaar geblokkeerd heeft, ziet elkaar niet in een gedeeld groepje (ook niet in het
--   groepstotaal) en kan elkaar niet uitnodigen. Openstaande uitnodigingen tussen hen verdwijnen.
-- * Groepsnamen gaan door hetzelfde woordfilter als gebruikersnamen. Melden gaat via report_user (reden 'other',
--   toelichting "Groepsnaam: ..."); de beheerder hernoemt met private.force_rename_group.
-- * Zelfde patroon als de rest: public.<rpc> is een dunne SECURITY INVOKER-wrapper, private.<rpc> doet het werk.
--   De tabellen hebben RLS aan zonder grants voor de app: alles loopt via de RPC's.

-- ---------------------------------------------------------------------------------------------
-- Tabellen
-- ---------------------------------------------------------------------------------------------

create table public.study_groups (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 1 and 30),
  weekly_goal_minutes integer not null default 2400 check (weekly_goal_minutes between 60 and 6720),
  created_by uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index study_groups_created_by_idx on public.study_groups (created_by);
comment on table public.study_groups is
  'Studiegroepje (max 4 plekken). Alleen zichtbaar voor leden en genodigden, via get_samen.';

create table public.study_group_members (
  group_id uuid not null references public.study_groups (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  role text not null default 'member' check (role in ('owner', 'member')),
  status text not null default 'invited' check (status in ('invited', 'active')),
  invited_by uuid references public.profiles (id) on delete set null,
  share_live boolean not null default false,
  created_at timestamptz not null default now(),
  joined_at timestamptz,
  primary key (group_id, user_id),
  constraint owner_is_active check (role = 'member' or status = 'active')
);
create index study_group_members_user_idx on public.study_group_members (user_id);
create index study_group_members_invited_by_idx on public.study_group_members (invited_by);
comment on table public.study_group_members is
  'Leden en openstaande uitnodigingen. share_live = dit groepje mag zien dat je nu een blok doet.';
comment on column public.study_group_members.share_live is
  'Per groepje, standaard uit; de app vraagt het bij accepteren of aanmaken.';

-- "Nu aan het studeren": alleen begin en verwachte eindtijd van het lopende blok. Geen taak, vak of apps.
create table public.study_presence (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  started_at timestamptz not null default now(),
  ends_at timestamptz not null,
  constraint presence_window check (ends_at > started_at and ends_at <= started_at + interval '4 hours')
);
comment on table public.study_presence is
  'Lopend blok (alleen tijden). Weg bij stoppen, en uiterlijk een uur na ends_at door de opruimtaak.';

alter table public.study_groups enable row level security;
alter table public.study_group_members enable row level security;
alter table public.study_presence enable row level security;

-- Geen directe toegang voor de app; alles via de RPC's hieronder.
revoke all on public.study_groups, public.study_group_members, public.study_presence from anon, authenticated;
grant select, insert, update, delete on public.study_groups, public.study_group_members, public.study_presence
  to service_role;

-- Expliciet "niets" voor authenticated (zelfde stijl als 20261205185319_private_deny_policies.sql).
create policy "Geen directe toegang" on public.study_groups for all to authenticated using (false) with check (false);
create policy "Geen directe toegang" on public.study_group_members for all to authenticated using (false) with check (false);
create policy "Geen directe toegang" on public.study_presence for all to authenticated using (false) with check (false);

-- ---------------------------------------------------------------------------------------------
-- Hulpfuncties
-- ---------------------------------------------------------------------------------------------

-- Opschonen en controleren van een groepsnaam. Geeft de schone naam terug of faalt met 400/422.
-- Zelfde woordfilter als gebruikersnamen (20261206050000_username_filter_v2.sql: l33t, toegestane woorden,
-- verboden woorden), maar zonder de lijsten met gereserveerde namen: "Team support" is als groepsnaam prima.
create function private.clean_group_name(p_name text)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_name text := btrim(regexp_replace(coalesce(p_name, ''), '\s+', ' ', 'g'));
  v_word text;
  v_words text[];
  v_s text;
  v_allow record;
begin
  if char_length(v_name) < 1 or char_length(v_name) > 30 or v_name ~ '[[:cntrl:]]' then
    perform private.fail(400, 'validation_failed', 'Een groepsnaam is 1 tot 30 tekens.');
  end if;
  -- Elk woord apart. Bestaat de naam alleen uit losse letters ("k u t", "k.u.t"), dan ook alles aan elkaar.
  -- Altijd aan elkaar plakken zou vals alarm geven over woordgrenzen heen ("Sushi thursday").
  v_words := regexp_split_to_array(lower(v_name), '[^a-z0-9]+');
  if not exists (select 1 from unnest(v_words) w where char_length(w) > 2) then
    v_words := v_words || regexp_replace(lower(v_name), '[^a-z0-9]', '', 'g');
  end if;
  foreach v_word in array v_words
  loop
    continue when v_word = '';
    v_s := private.username_leet(v_word);
    for v_allow in
      select a.pattern from private.username_allow_words a order by char_length(a.word) desc, a.word
    loop
      v_s := regexp_replace(v_s, v_allow.pattern, '#', 'g');
    end loop;
    if exists (
      select 1 from private.blocked_words w
      where (w.exact_only and v_s ~ ('^' || w.pattern || '$')) or (not w.exact_only and v_s ~ w.pattern)) then
      perform private.fail(422, 'name_not_allowed', 'Deze groepsnaam is niet toegestaan. Kies een andere.');
    end if;
  end loop;
  return v_name;
end;
$$;

create function private.is_active_member(p_group uuid, p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.study_group_members m
                 where m.group_id = p_group and m.user_id = p_user and m.status = 'active');
$$;

-- Eén groepje zoals de kijker het ziet.
create function private.group_json(p_group uuid, p_viewer uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_tz text;
  v_start date;
  v_group public.study_groups;
  v_members jsonb;
  v_total integer;
  v_hidden integer;
begin
  select g.* into v_group from public.study_groups g where g.id = p_group;
  if v_group.id is null then
    return null;
  end if;
  select s.time_zone into v_tz from public.account_settings s where s.user_id = p_viewer;
  v_start := date_trunc('week', (now() at time zone coalesce(v_tz, 'Europe/Amsterdam'))::date)::date;  -- maandag

  with m as (
    select m.user_id, m.role, m.status, m.share_live, m.joined_at, m.created_at, p.username,
           s.share_focus_minutes, s.banned_at,
           private.is_blocked_either(p_viewer, m.user_id) as hidden
    from public.study_group_members m
    join public.profiles p on p.id = m.user_id
    join public.account_settings s on s.user_id = m.user_id
    where m.group_id = p_group
  ),
  visible as (
    select m.*,
      case when m.status = 'active' and m.share_focus_minutes then
        (select coalesce(sum(d.focus_minutes), 0)::int from public.daily_focus d
         where d.user_id = m.user_id and d.day >= v_start) end as week_minutes,
      case when m.status = 'active' and m.share_live then
        (select ps.ends_at from public.study_presence ps
         where ps.user_id = m.user_id and ps.ends_at > now()) end as studying_until
    from m
    where not m.hidden and m.banned_at is null
  )
  select
    coalesce(jsonb_agg(jsonb_build_object(
      'user', jsonb_build_object('id', v.user_id, 'username', v.username),
      'role', v.role,
      'status', v.status,
      'weekMinutes', v.week_minutes,
      'studyingUntil', v.studying_until,
      'shareLive', case when v.user_id = p_viewer then v.share_live end,   -- alleen je eigen keuze
      'isMe', v.user_id = p_viewer)
      order by (v.status = 'active') desc, coalesce(v.joined_at, v.created_at), v.username), '[]'::jsonb),
    coalesce(sum(v.week_minutes), 0)::int
    into v_members, v_total
  from visible v;

  select count(*)::int into v_hidden
  from public.study_group_members m
  where m.group_id = p_group and m.status = 'active'
    and (private.is_blocked_either(p_viewer, m.user_id)
         or exists (select 1 from public.account_settings s where s.user_id = m.user_id and s.banned_at is not null));

  return jsonb_build_object(
    'id', v_group.id,
    'name', v_group.name,
    'weeklyGoalMinutes', v_group.weekly_goal_minutes,
    'weekStartsOn', v_start,
    'weekMinutes', v_total,
    'members', v_members,
    'hiddenMembers', v_hidden,
    'createdAt', v_group.created_at);
end;
$$;

-- Eigenaar weg (verlaten, verwijderd, verbannen): langst zittende lid wordt eigenaar; geen leden meer = groepje weg.
create function private.repair_group(p_group uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_next uuid;
begin
  if not exists (select 1 from public.study_group_members m where m.group_id = p_group and m.status = 'active') then
    delete from public.study_groups g where g.id = p_group;
    return;
  end if;
  if not exists (select 1 from public.study_group_members m
                 where m.group_id = p_group and m.role = 'owner') then
    select m.user_id into v_next from public.study_group_members m
    where m.group_id = p_group and m.status = 'active'
    order by m.joined_at nulls last, m.created_at
    limit 1;
    update public.study_group_members m set role = 'owner' where m.group_id = p_group and m.user_id = v_next;
  end if;
end;
$$;

-- Na het verwijderen van een lid (ook via ON DELETE CASCADE bij account verwijderen) het groepje herstellen.
create function private.study_group_members_after_delete()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if exists (select 1 from public.study_groups g where g.id = old.group_id) then
    perform private.repair_group(old.group_id);
  end if;
  return null;
end;
$$;

create trigger study_group_members_after_delete
  after delete on public.study_group_members
  for each row execute function private.study_group_members_after_delete();

-- Blokkeren: openstaande groepsuitnodigingen tussen beide kanten verdwijnen.
create function private.blocks_after_insert_samen()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.study_group_members m
  where m.status = 'invited'
    and ((m.user_id = new.blocked and m.invited_by = new.blocker)
      or (m.user_id = new.blocker and m.invited_by = new.blocked));
  return null;
end;
$$;

create trigger blocks_after_insert_samen
  after insert on public.blocks
  for each row execute function private.blocks_after_insert_samen();

-- ---------------------------------------------------------------------------------------------
-- RPC's (private, SECURITY DEFINER)
-- ---------------------------------------------------------------------------------------------

create function private.get_samen()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_user();
begin
  perform private.hit_rate_limit('samen_read:' || v_uid, 240, 3600);
  return jsonb_build_object(
    'groups', coalesce((
      select jsonb_agg(private.group_json(m.group_id, v_uid) order by m.joined_at, m.group_id)
      from public.study_group_members m
      where m.user_id = v_uid and m.status = 'active'), '[]'::jsonb),
    'invites', coalesce((
      select jsonb_agg(jsonb_build_object(
        'group', jsonb_build_object('id', g.id, 'name', g.name, 'weeklyGoalMinutes', g.weekly_goal_minutes,
                  'memberCount', (select count(*) from public.study_group_members x
                                  where x.group_id = g.id and x.status = 'active')),
        'invitedBy', private.public_user(m.invited_by),
        'createdAt', m.created_at) order by m.created_at desc)
      from public.study_group_members m
      join public.study_groups g on g.id = m.group_id
      where m.user_id = v_uid and m.status = 'invited'
        and (m.invited_by is null or not private.is_blocked_either(v_uid, m.invited_by))), '[]'::jsonb),
    'updatedAt', now());
end;
$$;

create function private.create_study_group(p_name text, p_weekly_goal_minutes integer, p_share_live boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_user();
  v_name text;
  v_group uuid;
begin
  perform private.hit_rate_limit('samen:' || v_uid, 60, 3600);
  v_name := private.clean_group_name(p_name);
  if p_weekly_goal_minutes is not null and (p_weekly_goal_minutes < 60 or p_weekly_goal_minutes > 6720) then
    perform private.fail(400, 'validation_failed', 'Kies een groepsdoel tussen 1 en 112 uur.');
  end if;
  if (select count(*) from public.study_group_members m where m.user_id = v_uid and m.status = 'active') >= 3 then
    perform private.fail(409, 'group_limit', 'Je zit al in 3 groepjes.');
  end if;
  insert into public.study_groups (name, weekly_goal_minutes, created_by)
  values (v_name, coalesce(p_weekly_goal_minutes, 2400), v_uid)
  returning id into v_group;
  insert into public.study_group_members (group_id, user_id, role, status, share_live, joined_at)
  values (v_group, v_uid, 'owner', 'active', coalesce(p_share_live, false), now());
  perform set_config('response.status', '201', true);
  return private.group_json(v_group, v_uid);
end;
$$;

create function private.update_study_group(p_group_id uuid, p_name text, p_weekly_goal_minutes integer)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_user();
begin
  perform private.hit_rate_limit('samen:' || v_uid, 60, 3600);
  if not exists (select 1 from public.study_group_members m
                 where m.group_id = p_group_id and m.user_id = v_uid and m.role = 'owner') then
    perform private.fail(404, 'not_found', 'Groepje niet gevonden.');
  end if;
  if p_weekly_goal_minutes is not null and (p_weekly_goal_minutes < 60 or p_weekly_goal_minutes > 6720) then
    perform private.fail(400, 'validation_failed', 'Kies een groepsdoel tussen 1 en 112 uur.');
  end if;
  update public.study_groups g set
    name = case when p_name is null then g.name else private.clean_group_name(p_name) end,
    weekly_goal_minutes = coalesce(p_weekly_goal_minutes, g.weekly_goal_minutes),
    updated_at = now()
  where g.id = p_group_id;
  return private.group_json(p_group_id, v_uid);
end;
$$;

create function private.invite_to_study_group(p_group_id uuid, p_user_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_user();
begin
  perform private.hit_rate_limit('samen:' || v_uid, 60, 3600);
  if not private.is_active_member(p_group_id, v_uid) then
    perform private.fail(404, 'not_found', 'Groepje niet gevonden.');
  end if;
  -- Alleen vrienden; geblokkeerd (met wie dan ook in het groepje) of verbannen ziet eruit als "niet gevonden".
  if p_user_id is null or p_user_id = v_uid or not private.are_friends(v_uid, p_user_id)
     or exists (select 1 from public.account_settings s where s.user_id = p_user_id and s.banned_at is not null)
     or exists (select 1 from public.study_group_members m
                where m.group_id = p_group_id and private.is_blocked_either(m.user_id, p_user_id)) then
    perform private.fail(404, 'not_found', 'Geen vriend gevonden.');
  end if;
  if exists (select 1 from public.study_group_members m where m.group_id = p_group_id and m.user_id = p_user_id) then
    perform private.fail(409, 'already_member', 'Deze vriend zit al in het groepje of is al uitgenodigd.');
  end if;
  -- Max 4 plekken. Vergrendel het groepje zodat twee gelijktijdige uitnodigingen niet allebei passen.
  perform 1 from public.study_groups g where g.id = p_group_id for update;
  if (select count(*) from public.study_group_members m where m.group_id = p_group_id) >= 4 then
    perform private.fail(409, 'group_full', 'Een groepje heeft maximaal 4 plekken.');
  end if;
  if (select count(*) from public.study_group_members m where m.user_id = p_user_id and m.status = 'invited') >= 10 then
    perform private.fail(409, 'group_full', 'Deze vriend heeft al veel openstaande uitnodigingen.');
  end if;
  insert into public.study_group_members (group_id, user_id, role, status, invited_by)
  values (p_group_id, p_user_id, 'member', 'invited', v_uid);
  perform set_config('response.status', '201', true);
  return private.group_json(p_group_id, v_uid);
end;
$$;

create function private.respond_study_group_invite(p_group_id uuid, p_accept boolean, p_share_live boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_user();
begin
  perform private.hit_rate_limit('samen:' || v_uid, 60, 3600);
  if not exists (select 1 from public.study_group_members m
                 where m.group_id = p_group_id and m.user_id = v_uid and m.status = 'invited') then
    perform private.fail(404, 'not_found', 'Uitnodiging niet gevonden.');
  end if;
  if not coalesce(p_accept, false) then
    delete from public.study_group_members m where m.group_id = p_group_id and m.user_id = v_uid;
    perform set_config('response.status', '200', true);
    return jsonb_build_object('status', 'declined');
  end if;
  if (select count(*) from public.study_group_members m where m.user_id = v_uid and m.status = 'active') >= 3 then
    perform private.fail(409, 'group_limit', 'Je zit al in 3 groepjes.');
  end if;
  -- Intussen iemand in het groepje geblokkeerd (of door iemand geblokkeerd): dan niet meer bij elkaar.
  if exists (select 1 from public.study_group_members m
             where m.group_id = p_group_id and m.user_id <> v_uid and m.status = 'active'
               and private.is_blocked_either(m.user_id, v_uid)) then
    delete from public.study_group_members m where m.group_id = p_group_id and m.user_id = v_uid;
    perform private.fail(404, 'not_found', 'Uitnodiging niet gevonden.');
  end if;
  update public.study_group_members m
  set status = 'active', joined_at = now(), share_live = coalesce(p_share_live, false)
  where m.group_id = p_group_id and m.user_id = v_uid;
  return jsonb_build_object('status', 'joined', 'group', private.group_json(p_group_id, v_uid));
end;
$$;

-- Zelf weggaan, een uitnodiging intrekken (elk lid) of iemand verwijderen (alleen de eigenaar).
create function private.remove_from_study_group(p_group_id uuid, p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_user();
  v_target public.study_group_members;
  v_is_owner boolean;
begin
  perform private.hit_rate_limit('samen:' || v_uid, 60, 3600);
  select m.* into v_target from public.study_group_members m
  where m.group_id = p_group_id and m.user_id = coalesce(p_user_id, v_uid);
  if v_target.user_id is null then
    perform private.fail(404, 'not_found', 'Niet gevonden.');
  end if;
  v_is_owner := exists (select 1 from public.study_group_members m
                        where m.group_id = p_group_id and m.user_id = v_uid and m.role = 'owner');
  if not (v_target.user_id = v_uid
          or v_is_owner
          or (v_target.status = 'invited' and v_target.invited_by = v_uid)) then
    perform private.fail(404, 'not_found', 'Niet gevonden.');
  end if;
  delete from public.study_group_members m where m.group_id = p_group_id and m.user_id = v_target.user_id;
end;
$$;

create function private.set_study_group_live(p_group_id uuid, p_share_live boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_user();
begin
  update public.study_group_members m set share_live = coalesce(p_share_live, false)
  where m.group_id = p_group_id and m.user_id = v_uid and m.status = 'active';
  if not found then
    perform private.fail(404, 'not_found', 'Groepje niet gevonden.');
  end if;
end;
$$;

-- Begin van een blok. Alleen als je in een groepje zit dat het mag zien; anders bewaren we niets.
create function private.set_studying(p_minutes integer)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_user();
begin
  perform private.hit_rate_limit('presence:' || v_uid, 60, 3600);
  if p_minutes is null or p_minutes < 1 or p_minutes > 240 then
    perform private.fail(400, 'validation_failed', 'Een blok duurt 1 tot 240 minuten.');
  end if;
  if not exists (select 1 from public.study_group_members m
                 where m.user_id = v_uid and m.status = 'active' and m.share_live) then
    delete from public.study_presence ps where ps.user_id = v_uid;
    return;
  end if;
  insert into public.study_presence as ps (user_id, started_at, ends_at)
  values (v_uid, now(), now() + make_interval(mins => p_minutes))
  on conflict (user_id) do update set started_at = excluded.started_at, ends_at = excluded.ends_at;
end;
$$;

create function private.stop_studying()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_user();
begin
  delete from public.study_presence ps where ps.user_id = v_uid;
end;
$$;

-- Moderatie (alleen beheerder, via SQL Editor): ongepaste groepsnaam vervangen.
create function private.force_rename_group(p_group_id uuid, p_new_name text default 'Studiegroepje')
returns void
language sql
security definer
set search_path = ''
as $$
  update public.study_groups g set name = left(btrim(p_new_name), 30), updated_at = now() where g.id = p_group_id;
$$;

-- Opruimen: verlopen presence (elk kwartier) en uitnodigingen die 30 dagen openstaan.
create function private.cleanup_samen()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_presence integer;
  v_invites integer;
begin
  delete from public.study_presence ps where ps.ends_at < now() - interval '1 hour';
  get diagnostics v_presence = row_count;
  delete from public.study_group_members m where m.status = 'invited' and m.created_at < now() - interval '30 days';
  get diagnostics v_invites = row_count;
  return jsonb_build_object('presence', v_presence, 'groupInvites', v_invites);
end;
$$;

-- Export (AVG art. 15/20): de bestaande export plus groepjes en presence.
alter function private.export_my_data() rename to export_my_data_v1;

create function private.export_my_data()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    perform private.fail(401, 'unauthorized', 'Log opnieuw in.');
  end if;
  return private.export_my_data_v1() || jsonb_build_object(
    'studyGroups', (select coalesce(jsonb_agg(jsonb_build_object(
                      'name', g.name, 'weeklyGoalMinutes', g.weekly_goal_minutes,
                      'role', m.role, 'status', m.status, 'shareLive', m.share_live,
                      'invitedBy', private.public_user(m.invited_by),
                      'invitedAt', m.created_at, 'joinedAt', m.joined_at,
                      'members', (select coalesce(jsonb_agg(p.username order by p.username), '[]'::jsonb)
                                  from public.study_group_members o join public.profiles p on p.id = o.user_id
                                  where o.group_id = g.id and o.status = 'active' and o.user_id <> v_uid))
                    order by m.created_at), '[]'::jsonb)
                    from public.study_group_members m join public.study_groups g on g.id = m.group_id
                    where m.user_id = v_uid),
    'studyPresence', (select jsonb_build_object('startedAt', ps.started_at, 'endsAt', ps.ends_at)
                      from public.study_presence ps where ps.user_id = v_uid));
end;
$$;

-- ---------------------------------------------------------------------------------------------
-- Publieke wrappers
-- ---------------------------------------------------------------------------------------------

create function public.get_samen()
returns jsonb language sql security invoker set search_path = ''
as $$ select private.get_samen(); $$;

create function public.create_study_group(p_name text, p_weekly_goal_minutes integer default null,
                                          p_share_live boolean default false)
returns jsonb language sql security invoker set search_path = ''
as $$ select private.create_study_group(p_name, p_weekly_goal_minutes, p_share_live); $$;

create function public.update_study_group(p_group_id uuid, p_name text default null,
                                          p_weekly_goal_minutes integer default null)
returns jsonb language sql security invoker set search_path = ''
as $$ select private.update_study_group(p_group_id, p_name, p_weekly_goal_minutes); $$;

create function public.invite_to_study_group(p_group_id uuid, p_user_id uuid)
returns jsonb language sql security invoker set search_path = ''
as $$ select private.invite_to_study_group(p_group_id, p_user_id); $$;

create function public.respond_study_group_invite(p_group_id uuid, p_accept boolean,
                                                  p_share_live boolean default false)
returns jsonb language sql security invoker set search_path = ''
as $$ select private.respond_study_group_invite(p_group_id, p_accept, p_share_live); $$;

create function public.remove_from_study_group(p_group_id uuid, p_user_id uuid default null)
returns void language sql security invoker set search_path = ''
as $$ select private.remove_from_study_group(p_group_id, p_user_id); $$;

create function public.set_study_group_live(p_group_id uuid, p_share_live boolean)
returns void language sql security invoker set search_path = ''
as $$ select private.set_study_group_live(p_group_id, p_share_live); $$;

create function public.set_studying(p_minutes integer)
returns void language sql security invoker set search_path = ''
as $$ select private.set_studying(p_minutes); $$;

create function public.stop_studying()
returns void language sql security invoker set search_path = ''
as $$ select private.stop_studying(); $$;

-- ---------------------------------------------------------------------------------------------
-- Rechten
-- ---------------------------------------------------------------------------------------------

revoke execute on function
  private.clean_group_name(text), private.is_active_member(uuid, uuid), private.group_json(uuid, uuid),
  private.repair_group(uuid), private.study_group_members_after_delete(), private.blocks_after_insert_samen(),
  private.get_samen(), private.create_study_group(text, integer, boolean),
  private.update_study_group(uuid, text, integer), private.invite_to_study_group(uuid, uuid),
  private.respond_study_group_invite(uuid, boolean, boolean), private.remove_from_study_group(uuid, uuid),
  private.set_study_group_live(uuid, boolean), private.set_studying(integer), private.stop_studying(),
  private.force_rename_group(uuid, text), private.cleanup_samen(),
  private.export_my_data_v1(), private.export_my_data()
  from public, anon, authenticated;

revoke execute on function
  public.get_samen(), public.create_study_group(text, integer, boolean),
  public.update_study_group(uuid, text, integer), public.invite_to_study_group(uuid, uuid),
  public.respond_study_group_invite(uuid, boolean, boolean), public.remove_from_study_group(uuid, uuid),
  public.set_study_group_live(uuid, boolean), public.set_studying(integer), public.stop_studying()
  from public, anon;

grant execute on function
  public.get_samen(), public.create_study_group(text, integer, boolean),
  public.update_study_group(uuid, text, integer), public.invite_to_study_group(uuid, uuid),
  public.respond_study_group_invite(uuid, boolean, boolean), public.remove_from_study_group(uuid, uuid),
  public.set_study_group_live(uuid, boolean), public.set_studying(integer), public.stop_studying()
  to authenticated;

-- De wrappers roepen de private-functies aan als de ingelogde gebruiker.
grant execute on function
  private.get_samen(), private.create_study_group(text, integer, boolean),
  private.update_study_group(uuid, text, integer), private.invite_to_study_group(uuid, uuid),
  private.respond_study_group_invite(uuid, boolean, boolean), private.remove_from_study_group(uuid, uuid),
  private.set_study_group_live(uuid, boolean), private.set_studying(integer), private.stop_studying(),
  private.export_my_data()
  to authenticated;

-- ---------------------------------------------------------------------------------------------
-- Opruimtaak
-- ---------------------------------------------------------------------------------------------

select cron.schedule('outstudy-samen-cleanup', '*/15 * * * *', $$select private.cleanup_samen()$$);
