-- FocusBlok: hulpfuncties, policies, triggers en de RPC-API.
--
-- Patroon voor functies die RLS moeten omzeilen (bijv. de cijfers van vrienden lezen):
--   public.<naam>()  = dunne wrapper, SECURITY INVOKER, is wat de app via /rest/v1/rpc/<naam> aanroept
--   private.<naam>() = SECURITY DEFINER met lege search_path, controleert zelf auth.uid()
-- Zo staat er geen enkele SECURITY DEFINER-functie in het exposed schema die anon/authenticated mogen
-- uitvoeren (Supabase security advisor 0028/0029), en kan de app private.* niet rechtstreeks bereiken.
--
-- Fouten hebben altijd de vorm {"code": "...", "message": "..."} met de juiste HTTP-status.

-- ---------------------------------------------------------------------------------------------
-- Hulpfuncties
-- ---------------------------------------------------------------------------------------------

create function private.fail(p_status integer, p_code text, p_message text)
returns void
language plpgsql
set search_path = ''
as $$
begin
  raise sqlstate 'PGRST' using
    message = json_build_object('code', p_code, 'message', p_message)::text,
    detail = json_build_object('status', p_status, 'headers', json_build_object())::text;
end;
$$;

-- Fout zonder rollback: nodig waar een rate-limit-teller moet blijven staan (bijv. lookups die 404 geven).
create function private.soft_error(p_status integer, p_code text, p_message text)
returns jsonb
language plpgsql
set search_path = ''
as $$
begin
  perform set_config('response.status', p_status::text, true);
  return jsonb_build_object('code', p_code, 'message', p_message);
end;
$$;

create function private.hit_rate_limit(p_key text, p_max integer, p_window_seconds integer)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_start timestamptz := to_timestamp(floor(extract(epoch from now()) / p_window_seconds) * p_window_seconds);
  v_count integer;
begin
  insert into private.rate_limits as r (key, window_start, count)
  values (p_key, v_start, 1)
  on conflict (key, window_start) do update set count = r.count + 1
  returning r.count into v_count;
  if v_count > p_max then
    raise sqlstate 'PGRST' using
      message = json_build_object('code', 'rate_limited',
                                  'message', 'Even rustig aan. Probeer het later opnieuw.')::text,
      detail = json_build_object('status', 429, 'headers', json_build_object('Retry-After',
        greatest(1, ceil(extract(epoch from (v_start + make_interval(secs => p_window_seconds) - now())))::int)::text))::text;
  end if;
end;
$$;

create function private.require_user()
returns uuid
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
  if not exists (
    select 1 from public.account_settings s where s.user_id = v_uid and s.banned_at is null
  ) then
    perform private.fail(403, 'account_unavailable', 'Dit account is niet beschikbaar.');
  end if;
  return v_uid;
end;
$$;

create function private.is_valid_time_zone(p_tz text)
returns boolean
language sql
stable
set search_path = ''
as $$
  select p_tz is not null and exists (select 1 from pg_catalog.pg_timezone_names where name = p_tz);
$$;

-- Geeft null als de naam mag, anders 'validation_failed' of 'username_not_allowed'.
create function private.username_problem(p_username text)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_plain text;
  v_skel text;
begin
  if p_username is null
     or p_username !~ '^[a-z0-9][a-z0-9_.]{1,18}[a-z0-9_]$'
     or position('..' in p_username) > 0 then
    return 'validation_failed';
  end if;
  v_plain := replace(replace(p_username, '_', ''), '.', '');
  if exists (select 1 from private.reserved_usernames r where r.name in (p_username, v_plain)) then
    return 'username_not_allowed';
  end if;
  -- l33t-varianten en herhaalde letters ("kkkut" -> "kut")
  v_skel := regexp_replace(
    replace(replace(translate(p_username, '01345789$', 'oieastbgs'), '_', ''), '.', ''),
    '(.)\1+', '\1', 'g');
  if exists (
    select 1 from private.blocked_words w
    where (w.exact_only and w.word in (v_skel, v_plain))
       or (not w.exact_only and (position(w.word in v_skel) > 0 or position(w.word in v_plain) > 0))
  ) then
    return 'username_not_allowed';
  end if;
  return null;
end;
$$;

-- Alle accounts waarmee de huidige gebruiker iets heeft (vriend of open verzoek). Gebruikt door RLS.
create function private.related_user_ids()
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select f.user_b from public.friendships f where f.user_a = auth.uid()
  union
  select f.user_a from public.friendships f where f.user_b = auth.uid()
  union
  select r.to_user from public.friend_requests r where r.from_user = auth.uid()
  union
  select r.from_user from public.friend_requests r where r.to_user = auth.uid();
$$;

create function private.are_friends(p_a uuid, p_b uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.friendships f
    where f.user_a = least(p_a, p_b) and f.user_b = greatest(p_a, p_b)
  );
$$;

create function private.is_blocked_either(p_a uuid, p_b uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.blocks b
    where (b.blocker = p_a and b.blocked = p_b) or (b.blocker = p_b and b.blocked = p_a)
  );
$$;

create function private.friend_count(p_user uuid)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select (select count(*) from public.friendships f where f.user_a = p_user)::int
       + (select count(*) from public.friendships f where f.user_b = p_user)::int;
$$;

create function private.public_user(p_user uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('id', p.id, 'username', p.username) from public.profiles p where p.id = p_user;
$$;

create function private.make_friends(p_a uuid, p_b uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_since timestamptz;
begin
  insert into public.friendships (user_a, user_b)
  values (least(p_a, p_b), greatest(p_a, p_b))
  on conflict do nothing;
  delete from public.friend_requests r
  where (r.from_user = p_a and r.to_user = p_b) or (r.from_user = p_b and r.to_user = p_a);
  select f.created_at into v_since from public.friendships f
  where f.user_a = least(p_a, p_b) and f.user_b = greatest(p_a, p_b);
  return jsonb_build_object('user', private.public_user(p_b), 'since', v_since);
end;
$$;

create function private.me_json(p_user uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', p.id,
    'username', p.username,
    'createdAt', p.created_at,
    'timeZone', s.time_zone,
    'sharing', jsonb_build_object(
      'focusMinutes', s.share_focus_minutes, 'xp', s.share_xp, 'streak', s.share_streak),
    'usernameChangedAt', s.username_changed_at,
    'acceptedPrivacyVersion', s.accepted_privacy_version
  )
  from public.profiles p
  join public.account_settings s on s.user_id = p.id
  where p.id = p_user;
$$;

-- ---------------------------------------------------------------------------------------------
-- RLS-policies
-- ---------------------------------------------------------------------------------------------

create policy "Eigen profiel, vrienden en open verzoeken" on public.profiles
  for select to authenticated
  using (id = (select auth.uid()) or id in (select private.related_user_ids()));

create policy "Eigen instellingen lezen" on public.account_settings
  for select to authenticated
  using (user_id = (select auth.uid()));

create policy "Eigen instellingen wijzigen" on public.account_settings
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

create policy "Eigen totalen lezen" on public.user_stats
  for select to authenticated
  using (user_id = (select auth.uid()));

create policy "Eigen dagcijfers lezen" on public.daily_focus
  for select to authenticated
  using (user_id = (select auth.uid()));

create policy "Eigen vriendschappen lezen" on public.friendships
  for select to authenticated
  using (user_a = (select auth.uid()) or user_b = (select auth.uid()));

create policy "Eigen vriendschappen verwijderen" on public.friendships
  for delete to authenticated
  using (user_a = (select auth.uid()) or user_b = (select auth.uid()));

create policy "Eigen verzoeken lezen" on public.friend_requests
  for select to authenticated
  using (from_user = (select auth.uid()) or to_user = (select auth.uid()));

-- Verzender trekt in, ontvanger weigert: beide is een DELETE.
create policy "Eigen verzoeken intrekken of weigeren" on public.friend_requests
  for delete to authenticated
  using (from_user = (select auth.uid()) or to_user = (select auth.uid()));

create policy "Eigen blokkades lezen" on public.blocks
  for select to authenticated
  using (blocker = (select auth.uid()));

create policy "Eigen blokkade opheffen" on public.blocks
  for delete to authenticated
  using (blocker = (select auth.uid()));

grant delete on public.friendships, public.blocks to authenticated;

-- ---------------------------------------------------------------------------------------------
-- Triggers
-- ---------------------------------------------------------------------------------------------

-- Nieuw account: alleen via de Edge Function `register` (die zet app_metadata, wat een client niet kan).
-- Supabase Auth schrijft app_metadata in dezelfde transactie maar soms ná de INSERT, dus:
--  1. bij INSERT of UPDATE van app_metadata maken we het profiel aan zodra de gegevens er zijn;
--  2. een uitgestelde constraint-trigger controleert bij COMMIT dat er echt een profiel is. Een directe
--     /auth/v1/signup zonder die gegevens wordt zo teruggedraaid, ook als signups per ongeluk aan staan.
create function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_username text := new.raw_app_meta_data ->> 'username';
  v_privacy text := new.raw_app_meta_data ->> 'accepted_privacy_version';
  v_age boolean := coalesce((new.raw_app_meta_data ->> 'age_confirmed')::boolean, false);
  v_problem text;
begin
  if v_username is null or v_privacy is null or not v_age
     or exists (select 1 from public.profiles p where p.id = new.id) then
    return new;
  end if;
  v_problem := private.username_problem(v_username);
  if v_problem is not null then
    raise exception 'focusblok: %', v_problem using errcode = '22023';
  end if;
  insert into public.profiles (id, username) values (new.id, v_username);
  insert into public.account_settings (user_id, accepted_privacy_version, age_confirmed_at)
  values (new.id, v_privacy, now());
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert or update of raw_app_meta_data on auth.users
  for each row execute function private.handle_new_user();

create function private.ensure_profile()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if exists (select 1 from auth.users a where a.id = new.id)
     and not exists (select 1 from public.profiles p where p.id = new.id) then
    raise exception 'focusblok: registreren kan alleen via de register-functie' using errcode = '42501';
  end if;
  return null;
end;
$$;

create constraint trigger ensure_profile_on_signup
  after insert on auth.users
  deferrable initially deferred
  for each row execute function private.ensure_profile();

create function private.account_settings_before_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.time_zone is distinct from old.time_zone and not private.is_valid_time_zone(new.time_zone) then
    perform private.fail(400, 'validation_failed', 'Onbekende tijdzone.');
  end if;
  new.updated_at := now();
  return new;
end;
$$;

create trigger account_settings_before_update
  before update on public.account_settings
  for each row execute function private.account_settings_before_update();

-- Delen uitzetten = toestemming intrekken: de cijfers worden meteen gewist.
create function private.account_settings_after_update()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if old.share_focus_minutes and not new.share_focus_minutes then
    delete from public.daily_focus d where d.user_id = new.user_id;
    update public.user_stats u set total_focus_minutes = null, updated_at = now() where u.user_id = new.user_id;
  end if;
  if old.share_xp and not new.share_xp then
    update public.user_stats u set xp = null, updated_at = now() where u.user_id = new.user_id;
  end if;
  if old.share_streak and not new.share_streak then
    update public.user_stats u set streak = null, updated_at = now() where u.user_id = new.user_id;
  end if;
  return new;
end;
$$;

create trigger account_settings_after_update
  after update on public.account_settings
  for each row execute function private.account_settings_after_update();

-- Nieuwe melding: stuur een korte notificatie naar de moderatie-webhook (Discord/Slack/ntfy-achtig)
-- als die in Vault staat onder de naam 'moderation_webhook_url'. Zonder webhook gebeurt er niets extra's;
-- de melding staat dan alleen in private.reports. De vrije toelichting gaat bewust niet mee.
create function private.notify_moderation()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_url text;
  v_msg text;
begin
  if to_regnamespace('vault') is null or to_regnamespace('net') is null then
    return new;
  end if;
  execute 'select decrypted_secret from vault.decrypted_secrets where name = $1 limit 1'
    into v_url using 'moderation_webhook_url';
  if v_url is null then
    return new;
  end if;
  v_msg := format('FocusBlok: nieuwe melding (%s) over @%s. Bekijk private.reports, id %s.',
                  new.reason, new.reported_username, new.id);
  execute 'select net.http_post(url := $1, body := $2, headers := $3)'
    using v_url, jsonb_build_object('content', v_msg, 'text', v_msg),
          '{"Content-Type": "application/json"}'::jsonb;
  return new;
exception when others then
  raise warning 'focusblok: moderatienotificatie niet verstuurd: %', sqlerrm;
  return new;
end;
$$;

create trigger reports_notify
  after insert on private.reports
  for each row execute function private.notify_moderation();

-- ---------------------------------------------------------------------------------------------
-- API: implementaties (private, SECURITY DEFINER)
-- ---------------------------------------------------------------------------------------------

-- Inloggen met gebruikersnaam: geeft het interne inlogadres terug. Voor onbekende namen komt er een
-- nep-adres uit dat er hetzelfde uitziet, zodat dit niet verraadt of een naam bestaat.
create function private.resolve_login(p_username text)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select p.id from public.profiles p where p.username = lower(btrim(p_username))),
    md5('focusblok-login:' || lower(btrim(coalesce(p_username, ''))))::uuid
  )::text || '@users.focusblok.invalid';
$$;

create function private.change_username(p_username text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_user();
  v_name text := lower(btrim(coalesce(p_username, '')));
  v_problem text := private.username_problem(v_name);
  v_changed timestamptz;
begin
  if v_problem = 'validation_failed' then
    perform private.fail(400, 'validation_failed',
      'Gebruik 3 tot 20 tekens: kleine letters, cijfers, _ en punt (niet aan het begin of eind).');
  elsif v_problem is not null then
    perform private.fail(422, 'username_not_allowed', 'Deze gebruikersnaam is niet toegestaan. Kies een andere.');
  end if;
  if exists (select 1 from public.profiles p where p.id = v_uid and p.username = v_name) then
    return private.me_json(v_uid);
  end if;
  select s.username_changed_at into v_changed from public.account_settings s where s.user_id = v_uid;
  if v_changed is not null and v_changed > now() - interval '30 days' then
    perform private.fail(409, 'username_change_limit', 'Je kunt je gebruikersnaam één keer per 30 dagen wijzigen.');
  end if;
  begin
    update public.profiles p set username = v_name where p.id = v_uid;
  exception when unique_violation then
    perform private.fail(409, 'username_taken', 'Deze gebruikersnaam is al bezet.');
  end;
  update public.account_settings s set username_changed_at = now() where s.user_id = v_uid;
  return private.me_json(v_uid);
end;
$$;

create function private.upload_stats(
  p_time_zone text,
  p_days jsonb,
  p_total_focus_minutes integer,
  p_xp integer,
  p_streak integer
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_user();
  v_settings public.account_settings;
  v_days jsonb := coalesce(p_days, '[]'::jsonb);
  v_count integer;
  v_distinct integer;
  v_sum bigint;
  v_bad integer;
begin
  perform private.hit_rate_limit('stats:' || v_uid, 60, 3600);

  if p_time_zone is not null and not private.is_valid_time_zone(p_time_zone) then
    perform private.fail(400, 'validation_failed', 'Onbekende tijdzone.');
  end if;
  if jsonb_typeof(v_days) <> 'array' or jsonb_array_length(v_days) > 62 then
    perform private.fail(400, 'validation_failed', 'days moet een lijst van maximaal 62 dagen zijn.');
  end if;

  create temporary table if not exists pg_temp.upload_days (day date, focus_minutes integer) on commit drop;
  truncate pg_temp.upload_days;
  begin
    insert into pg_temp.upload_days (day, focus_minutes)
    select (e ->> 'date')::date, (e ->> 'focusMinutes')::integer
    from jsonb_array_elements(v_days) e;
  exception when others then
    perform private.fail(400, 'validation_failed', 'Ongeldige dag in days.');
  end;

  select count(*), count(distinct day), coalesce(sum(focus_minutes), 0),
         count(*) filter (where day is null or focus_minutes is null or focus_minutes not between 0 and 1440
                          or day < current_date - 62 or day > current_date + 1)
    into v_count, v_distinct, v_sum, v_bad
  from pg_temp.upload_days;
  if v_bad > 0 or v_count <> v_distinct then
    perform private.fail(400, 'validation_failed', 'Dagen moeten uniek zijn, binnen 62 dagen vallen en 0-1440 minuten hebben.');
  end if;
  if p_total_focus_minutes is not null and (p_total_focus_minutes < v_sum or p_total_focus_minutes > 100000000) then
    perform private.fail(400, 'validation_failed', 'totalFocusMinutes moet minstens de som van days zijn.');
  end if;
  if p_xp is not null and p_xp not between 0 and 10000000 then
    perform private.fail(400, 'validation_failed', 'xp valt buiten het toegestane bereik.');
  end if;
  if p_streak is not null and p_streak not between 0 and 10000 then
    perform private.fail(400, 'validation_failed', 'streak valt buiten het toegestane bereik.');
  end if;

  if p_time_zone is not null then
    update public.account_settings s set time_zone = p_time_zone where s.user_id = v_uid;
  end if;
  select * into v_settings from public.account_settings s where s.user_id = v_uid;

  -- Alleen opslaan wat gedeeld wordt; de rest wordt genegeerd.
  if v_settings.share_focus_minutes then
    insert into public.daily_focus (user_id, day, focus_minutes)
    select v_uid, d.day, d.focus_minutes from pg_temp.upload_days d
    on conflict (user_id, day) do update set focus_minutes = excluded.focus_minutes;
    delete from public.daily_focus d where d.user_id = v_uid and d.day < current_date - 62;
  end if;

  insert into public.user_stats as u (user_id, total_focus_minutes, xp, streak, updated_at)
  values (
    v_uid,
    case when v_settings.share_focus_minutes then p_total_focus_minutes end,
    case when v_settings.share_xp then p_xp end,
    case when v_settings.share_streak then p_streak end,
    now()
  )
  on conflict (user_id) do update set
    total_focus_minutes = case when v_settings.share_focus_minutes
                               then coalesce(p_total_focus_minutes, u.total_focus_minutes) end,
    xp = case when v_settings.share_xp then coalesce(p_xp, u.xp) end,
    streak = case when v_settings.share_streak then coalesce(p_streak, u.streak) end,
    updated_at = now();
end;
$$;

create function private.lookup_user(p_username text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_user();
  v_target public.profiles;
begin
  perform private.hit_rate_limit('lookup:' || v_uid, 30, 3600);
  select p.* into v_target
  from public.profiles p
  join public.account_settings s on s.user_id = p.id
  where p.username = lower(btrim(coalesce(p_username, '')))
    and p.id <> v_uid
    and s.banned_at is null
    and not private.is_blocked_either(v_uid, p.id);
  if v_target.id is null then
    return private.soft_error(404, 'not_found', 'Geen gebruiker gevonden.');
  end if;
  return jsonb_build_object('id', v_target.id, 'username', v_target.username);
end;
$$;

create function private.send_friend_request(p_username text, p_invite_code text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_user();
  v_target uuid;
  v_invite private.invites;
  v_code text;
  v_request public.friend_requests;
begin
  perform private.hit_rate_limit('friend_request:' || v_uid, 30, 3600);
  if (p_username is null) = (p_invite_code is null) then
    perform private.fail(400, 'validation_failed', 'Geef een gebruikersnaam of een uitnodigingscode.');
  end if;

  -- Via uitnodigingscode: direct vrienden.
  if p_invite_code is not null then
    v_code := upper(regexp_replace(p_invite_code, '[^A-Za-z0-9]', '', 'g'));
    select i.* into v_invite from private.invites i
    where i.code_hash = extensions.digest(v_code, 'sha256')
      and i.expires_at > now() and i.uses < 20;
    if v_invite.user_id is null or v_invite.user_id = v_uid
       or private.is_blocked_either(v_uid, v_invite.user_id)
       or exists (select 1 from public.account_settings s where s.user_id = v_invite.user_id and s.banned_at is not null) then
      return private.soft_error(404, 'not_found', 'Deze uitnodiging is ongeldig of verlopen.');
    end if;
    if not private.are_friends(v_uid, v_invite.user_id) then
      if private.friend_count(v_uid) >= 200 or private.friend_count(v_invite.user_id) >= 200 then
        perform private.fail(409, 'friend_limit', 'Maximaal 200 vrienden.');
      end if;
      update private.invites i set uses = i.uses + 1 where i.user_id = v_invite.user_id;
    end if;
    perform set_config('response.status', '200', true);
    return jsonb_build_object('status', 'friends', 'friend', private.make_friends(v_uid, v_invite.user_id));
  end if;

  -- Via gebruikersnaam.
  select p.id into v_target
  from public.profiles p
  join public.account_settings s on s.user_id = p.id
  where p.username = lower(btrim(p_username)) and p.id <> v_uid and s.banned_at is null
    and not private.is_blocked_either(v_uid, p.id);
  if v_target is null then
    return private.soft_error(404, 'not_found', 'Geen gebruiker gevonden.');
  end if;
  if private.are_friends(v_uid, v_target) then
    perform private.fail(409, 'already_friends', 'Jullie zijn al vrienden.');
  end if;
  -- De ander had jou al een verzoek gestuurd: meteen vrienden.
  if exists (select 1 from public.friend_requests r where r.from_user = v_target and r.to_user = v_uid) then
    if private.friend_count(v_uid) >= 200 or private.friend_count(v_target) >= 200 then
      perform private.fail(409, 'friend_limit', 'Maximaal 200 vrienden.');
    end if;
    perform set_config('response.status', '200', true);
    return jsonb_build_object('status', 'friends', 'friend', private.make_friends(v_uid, v_target));
  end if;
  if exists (select 1 from public.friend_requests r where r.from_user = v_uid and r.to_user = v_target) then
    perform private.fail(409, 'request_exists', 'Je hebt al een verzoek gestuurd.');
  end if;
  if private.friend_count(v_uid) >= 200 then
    perform private.fail(409, 'friend_limit', 'Maximaal 200 vrienden.');
  end if;
  if (select count(*) from public.friend_requests r where r.from_user = v_uid) >= 50 then
    perform private.fail(409, 'request_limit', 'Je hebt te veel openstaande verzoeken.');
  end if;

  insert into public.friend_requests (from_user, to_user) values (v_uid, v_target) returning * into v_request;
  perform set_config('response.status', '201', true);
  return jsonb_build_object('status', 'pending', 'request', jsonb_build_object(
    'id', v_request.id,
    'from', private.public_user(v_uid),
    'to', private.public_user(v_target),
    'createdAt', v_request.created_at));
end;
$$;

create function private.accept_friend_request(p_request_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_user();
  v_from uuid;
begin
  select r.from_user into v_from from public.friend_requests r where r.id = p_request_id and r.to_user = v_uid;
  if v_from is null then
    perform private.fail(404, 'not_found', 'Verzoek niet gevonden.');
  end if;
  if private.friend_count(v_uid) >= 200 or private.friend_count(v_from) >= 200 then
    perform private.fail(409, 'friend_limit', 'Maximaal 200 vrienden.');
  end if;
  return private.make_friends(v_uid, v_from);
end;
$$;

create function private.block_user(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_user();
begin
  perform private.hit_rate_limit('block:' || v_uid, 60, 3600);
  if p_user_id is null or p_user_id = v_uid or not exists (select 1 from public.profiles p where p.id = p_user_id) then
    perform private.fail(404, 'not_found', 'Geen gebruiker gevonden.');
  end if;
  insert into public.blocks (blocker, blocked) values (v_uid, p_user_id) on conflict do nothing;
  delete from public.friendships f where f.user_a = least(v_uid, p_user_id) and f.user_b = greatest(v_uid, p_user_id);
  delete from public.friend_requests r
  where (r.from_user = v_uid and r.to_user = p_user_id) or (r.from_user = p_user_id and r.to_user = v_uid);
end;
$$;

create function private.get_blocks()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('blocked', coalesce(jsonb_agg(
           jsonb_build_object('id', p.id, 'username', p.username) order by p.username), '[]'::jsonb))
  from public.blocks b
  join public.profiles p on p.id = b.blocked
  where b.blocker = auth.uid();
$$;

create function private.report_user(p_user_id uuid, p_reason text, p_details text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_user();
  v_username text;
begin
  perform private.hit_rate_limit('report:' || v_uid, 20, 86400);
  if p_reason is null or p_reason not in ('username', 'cheating', 'harassment', 'other') then
    perform private.fail(400, 'validation_failed', 'Kies een geldige reden.');
  end if;
  if p_details is not null and char_length(p_details) > 500 then
    perform private.fail(400, 'validation_failed', 'De toelichting mag maximaal 500 tekens zijn.');
  end if;
  select p.username into v_username from public.profiles p where p.id = p_user_id and p.id <> v_uid;
  if v_username is null then
    return private.soft_error(404, 'not_found', 'Geen gebruiker gevonden.');
  end if;
  insert into private.reports (reporter_id, reported_id, reported_username, reason, details)
  values (v_uid, p_user_id, v_username, p_reason, nullif(btrim(p_details), ''));
  perform set_config('response.status', '202', true);
  return jsonb_build_object('status', 'accepted');
end;
$$;

create function private.create_invite()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_user();
  v_alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';  -- 32 tekens, geen 0/O/1/I
  v_bytes bytea := extensions.gen_random_bytes(8);
  v_code text := '';
  v_expires timestamptz := now() + interval '7 days';
begin
  perform private.hit_rate_limit('invite:' || v_uid, 20, 86400);
  for i in 0..7 loop
    v_code := v_code || substr(v_alphabet, (get_byte(v_bytes, i) % 32) + 1, 1);
  end loop;
  -- Een nieuwe code maakt de oude ongeldig (één rij per gebruiker).
  insert into private.invites as i (user_id, code_hash, uses, expires_at)
  values (v_uid, extensions.digest(v_code, 'sha256'), 0, v_expires)
  on conflict (user_id) do update set code_hash = excluded.code_hash, uses = 0, expires_at = excluded.expires_at;
  perform set_config('response.status', '201', true);
  return jsonb_build_object(
    'code', substr(v_code, 1, 4) || '-' || substr(v_code, 5, 4),
    'expiresAt', v_expires,
    'maxUses', 20);
end;
$$;

create function private.get_leaderboard(p_period text, p_metric text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_user();
  v_tz text;
  v_today date;
  v_start date;
  v_entries jsonb;
begin
  perform private.hit_rate_limit('leaderboard:' || v_uid, 120, 3600);
  if p_period is null or p_period not in ('week', 'month', 'all') then
    perform private.fail(400, 'validation_failed', 'period moet week, month of all zijn.');
  end if;
  if p_metric is null or p_metric not in ('focusMinutes', 'xp', 'streak') then
    perform private.fail(400, 'validation_failed', 'metric moet focusMinutes, xp of streak zijn.');
  end if;

  select s.time_zone into v_tz from public.account_settings s where s.user_id = v_uid;
  v_today := (now() at time zone v_tz)::date;
  if p_metric = 'focusMinutes' and p_period = 'week' then
    v_start := date_trunc('week', v_today)::date;           -- maandag
  elsif p_metric = 'focusMinutes' and p_period = 'month' then
    v_start := date_trunc('month', v_today)::date;
  end if;

  with members as (
    -- Jij plus geaccepteerde vrienden, zonder verbannen accounts. Geblokkeerden zijn nooit vrienden.
    select v_uid as id
    union
    select f.user_b from public.friendships f where f.user_a = v_uid
    union
    select f.user_a from public.friendships f where f.user_b = v_uid
  ),
  scored as (
    select p.id, p.username,
      case
        when p_metric = 'xp' then case when s.share_xp then u.xp end
        when p_metric = 'streak' then case when s.share_streak then u.streak end
        when p_period = 'all' then case when s.share_focus_minutes then u.total_focus_minutes end
        else case when s.share_focus_minutes and u.user_id is not null then
          (select coalesce(sum(d.focus_minutes), 0)::int from public.daily_focus d
           where d.user_id = p.id and d.day >= v_start) end
      end as value
    from members m
    join public.profiles p on p.id = m.id
    join public.account_settings s on s.user_id = p.id and s.banned_at is null
    left join public.user_stats u on u.user_id = p.id
  ),
  ranked as (
    select id, username, value, rank() over (order by value desc) as rnk
    from scored where value is not null
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'rank', r.rnk,
           'user', jsonb_build_object('id', r.id, 'username', r.username),
           'value', r.value,
           'isMe', r.id = v_uid) order by r.rnk, r.username), '[]'::jsonb)
    into v_entries
  from ranked r;

  return jsonb_build_object(
    'period', p_period,
    'metric', p_metric,
    'startsOn', v_start,
    'entries', v_entries,
    'updatedAt', now());
end;
$$;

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
  return jsonb_build_object(
    'exportedAt', now(),
    'account', (select jsonb_build_object('createdAt', a.created_at, 'lastSignInAt', a.last_sign_in_at)
                from auth.users a where a.id = v_uid),
    'profile', private.me_json(v_uid),
    'ageConfirmedAt', (select s.age_confirmed_at from public.account_settings s where s.user_id = v_uid),
    'stats', (select to_jsonb(u) - 'user_id' from public.user_stats u where u.user_id = v_uid),
    'dailyFocus', (select coalesce(jsonb_agg(jsonb_build_object('date', d.day, 'focusMinutes', d.focus_minutes)
                   order by d.day), '[]'::jsonb) from public.daily_focus d where d.user_id = v_uid),
    'friends', (select coalesce(jsonb_agg(jsonb_build_object(
                  'user', private.public_user(case when f.user_a = v_uid then f.user_b else f.user_a end),
                  'since', f.created_at)), '[]'::jsonb)
                from public.friendships f where v_uid in (f.user_a, f.user_b)),
    'friendRequests', (select coalesce(jsonb_agg(jsonb_build_object(
                  'from', private.public_user(r.from_user), 'to', private.public_user(r.to_user),
                  'createdAt', r.created_at)), '[]'::jsonb)
                from public.friend_requests r where v_uid in (r.from_user, r.to_user)),
    'blocked', (select coalesce(jsonb_agg(jsonb_build_object('user', private.public_user(b.blocked),
                  'since', b.created_at)), '[]'::jsonb)
                from public.blocks b where b.blocker = v_uid),
    'invite', (select jsonb_build_object('uses', i.uses, 'expiresAt', i.expires_at)
               from private.invites i where i.user_id = v_uid),
    'reportsYouMade', (select coalesce(jsonb_agg(jsonb_build_object(
                  'reportedUsername', r.reported_username, 'reason', r.reason, 'details', r.details,
                  'createdAt', r.created_at, 'resolvedAt', r.resolved_at)), '[]'::jsonb)
                from private.reports r where r.reporter_id = v_uid)
  );
end;
$$;

-- ---------------------------------------------------------------------------------------------
-- API: publieke wrappers (SECURITY INVOKER) en eenvoudige invoker-functies
-- ---------------------------------------------------------------------------------------------

create function public.resolve_login(p_username text)
returns text language sql stable security invoker set search_path = ''
as $$ select private.resolve_login(p_username); $$;

create function private.get_me()
returns jsonb language sql stable security definer set search_path = ''
as $$ select private.me_json(auth.uid()); $$;

create function public.get_me()
returns jsonb language sql stable security invoker set search_path = ''
as $$ select private.get_me(); $$;

create function public.change_username(p_username text)
returns jsonb language sql security invoker set search_path = ''
as $$ select private.change_username(p_username); $$;

create function public.upload_stats(
  p_time_zone text default null,
  p_days jsonb default '[]'::jsonb,
  p_total_focus_minutes integer default null,
  p_xp integer default null,
  p_streak integer default null
)
returns void language sql security invoker set search_path = ''
as $$ select private.upload_stats(p_time_zone, p_days, p_total_focus_minutes, p_xp, p_streak); $$;

create function public.lookup_user(p_username text)
returns jsonb language sql security invoker set search_path = ''
as $$ select private.lookup_user(p_username); $$;

create function public.send_friend_request(p_username text default null, p_invite_code text default null)
returns jsonb language sql security invoker set search_path = ''
as $$ select private.send_friend_request(p_username, p_invite_code); $$;

create function public.accept_friend_request(p_request_id uuid)
returns jsonb language sql security invoker set search_path = ''
as $$ select private.accept_friend_request(p_request_id); $$;

create function public.block_user(p_user_id uuid)
returns void language sql security invoker set search_path = ''
as $$ select private.block_user(p_user_id); $$;

create function public.get_blocks()
returns jsonb language sql stable security invoker set search_path = ''
as $$ select private.get_blocks(); $$;

create function public.report_user(p_user_id uuid, p_reason text, p_details text default null)
returns jsonb language sql security invoker set search_path = ''
as $$ select private.report_user(p_user_id, p_reason, p_details); $$;

create function public.create_invite()
returns jsonb language sql security invoker set search_path = ''
as $$ select private.create_invite(); $$;

create function public.get_leaderboard(p_period text default 'week', p_metric text default 'focusMinutes')
returns jsonb language sql security invoker set search_path = ''
as $$ select private.get_leaderboard(p_period, p_metric); $$;

create function public.export_my_data()
returns jsonb language sql stable security invoker set search_path = ''
as $$ select private.export_my_data(); $$;

-- Invoker-functies: RLS doet het werk.
create function public.get_friends()
returns jsonb language sql stable security invoker set search_path = ''
as $$
  select jsonb_build_object('friends', coalesce(jsonb_agg(jsonb_build_object(
           'user', jsonb_build_object('id', p.id, 'username', p.username),
           'since', f.created_at) order by p.username), '[]'::jsonb))
  from public.friendships f
  join public.profiles p
    on p.id = case when f.user_a = (select auth.uid()) then f.user_b else f.user_a end;
$$;

create function public.get_friend_requests()
returns jsonb language sql stable security invoker set search_path = ''
as $$
  with r as (
    select r.id, r.created_at, r.from_user, r.to_user,
           jsonb_build_object('id', pf.id, 'username', pf.username) as from_json,
           jsonb_build_object('id', pt.id, 'username', pt.username) as to_json
    from public.friend_requests r
    join public.profiles pf on pf.id = r.from_user
    join public.profiles pt on pt.id = r.to_user
  )
  select jsonb_build_object(
    'incoming', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'from', from_json, 'to', to_json,
                  'createdAt', created_at) order by created_at desc)
                from r where to_user = (select auth.uid())), '[]'::jsonb),
    'outgoing', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'from', from_json, 'to', to_json,
                  'createdAt', created_at) order by created_at desc)
                from r where from_user = (select auth.uid())), '[]'::jsonb));
$$;

create function public.remove_friend(p_user_id uuid)
returns void language sql security invoker set search_path = ''
as $$
  delete from public.friendships f
  where f.user_a = least((select auth.uid()), p_user_id) and f.user_b = greatest((select auth.uid()), p_user_id);
$$;

create function public.delete_friend_request(p_request_id uuid)
returns void language sql security invoker set search_path = ''
as $$ delete from public.friend_requests r where r.id = p_request_id; $$;

create function public.unblock_user(p_user_id uuid)
returns void language sql security invoker set search_path = ''
as $$ delete from public.blocks b where b.blocker = (select auth.uid()) and b.blocked = p_user_id; $$;

-- ---------------------------------------------------------------------------------------------
-- Voor de Edge Functions (alleen service_role)
-- ---------------------------------------------------------------------------------------------

create function public.svc_registration_check(p_username text)
returns text language sql stable security invoker set search_path = ''
as $$
  select coalesce(private.username_problem(p_username),
                  case when exists (select 1 from public.profiles p where p.username = p_username)
                       then 'username_taken' end);
$$;

create function public.svc_hit_rate_limit(p_key text, p_max integer, p_window_seconds integer)
returns boolean language plpgsql security invoker set search_path = ''
as $$
begin
  perform private.hit_rate_limit(p_key, p_max, p_window_seconds);
  return true;
exception when sqlstate 'PGRST' then
  return false;
end;
$$;

-- ---------------------------------------------------------------------------------------------
-- Rechten op functies
-- ---------------------------------------------------------------------------------------------

revoke execute on all functions in schema public from public, anon, authenticated;
revoke execute on all functions in schema private from public, anon, authenticated;

grant execute on function
  public.get_me(), public.change_username(text),
  public.upload_stats(text, jsonb, integer, integer, integer),
  public.lookup_user(text), public.send_friend_request(text, text), public.accept_friend_request(uuid),
  public.block_user(uuid), public.get_blocks(), public.report_user(uuid, text, text),
  public.create_invite(), public.get_leaderboard(text, text), public.export_my_data(),
  public.get_friends(), public.get_friend_requests(), public.remove_friend(uuid),
  public.delete_friend_request(uuid), public.unblock_user(uuid)
  to authenticated;
grant execute on function public.resolve_login(text) to anon, authenticated;

grant execute on function
  private.get_me(), private.change_username(text),
  private.upload_stats(text, jsonb, integer, integer, integer),
  private.lookup_user(text), private.send_friend_request(text, text), private.accept_friend_request(uuid),
  private.block_user(uuid), private.get_blocks(), private.report_user(uuid, text, text),
  private.create_invite(), private.get_leaderboard(text, text), private.export_my_data(),
  private.related_user_ids(), private.fail(integer, text, text), private.is_valid_time_zone(text)
  to authenticated;
grant execute on function private.resolve_login(text) to anon, authenticated;

grant execute on function public.svc_registration_check(text), public.svc_hit_rate_limit(text, integer, integer)
  to service_role;
grant execute on function private.username_problem(text), private.hit_rate_limit(text, integer, integer)
  to service_role;
