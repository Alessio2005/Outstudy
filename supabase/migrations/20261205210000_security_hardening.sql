-- FocusBlok: beveiligingsfixes uit de securitytest van fase 2 (docs/security-test-rapport.md).
--
-- S-1  resolve_login: nep-adressen zagen er anders uit dan echte (geen UUID v4), dus je kon zonder account
--      uitzoeken welke gebruikersnamen bestaan.
-- S-2  upload_stats: cijfers moeten fysiek mogelijk zijn. Groei per upload is begrensd door de verstreken tijd,
--      dagen liggen niet in de toekomst (lokale datum), vandaag kan niet meer minuten hebben dan er voorbij zijn,
--      en absolute grenzen volgen uit de startdatum van de app.
-- S-3  Tijdzone: niet opslaan als de gebruiker niets deelt, en terugzetten naar de standaard zodra alle delen uit gaat.
-- S-4  Bewaartermijn: actieve gebruikers loggen zelden opnieuw in (de app ververst alleen tokens), dus
--      last_sign_in_at is geen goede maat voor "inactief". Kijk ook naar de laatste tokenverversing.

-- ---------------------------------------------------------------------------------------------
-- S-1  resolve_login: nep-adres heeft hetzelfde formaat als een echte UUID v4
-- ---------------------------------------------------------------------------------------------
create or replace function private.resolve_login(p_username text)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  with h as (select md5('focusblok-login:' || lower(btrim(coalesce(p_username, '')))) as x)
  select coalesce(
    (select p.id::text from public.profiles p where p.username = lower(btrim(p_username))),
    (select substr(x, 1, 12) || '4' || substr(x, 14, 3)
            || substr('89ab', (get_byte(decode(substr(x, 17, 2), 'hex'), 0) % 4) + 1, 1)
            || substr(x, 18, 15) from h)::uuid::text
  ) || '@users.focusblok.invalid';
$$;

-- ---------------------------------------------------------------------------------------------
-- S-2  Plausibele cijfers
-- ---------------------------------------------------------------------------------------------
-- De app bestaat pas sinds 2026; niemand kan van daarvoor focusminuten of een streak hebben.
create function private.app_epoch()
returns timestamptz
language sql
immutable
set search_path = ''
as $$ select timestamptz '2026-01-01 00:00:00+00'; $$;

create or replace function private.upload_stats(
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
  v_prev public.user_stats;
  v_days jsonb := coalesce(p_days, '[]'::jsonb);
  v_tz text;
  v_local_now timestamp;
  v_today date;
  v_count integer;
  v_distinct integer;
  v_sum bigint;
  v_bad integer;
  v_today_minutes integer;
  v_elapsed integer;          -- minuten sinds de vorige upload (+ marge)
  v_since_epoch integer;      -- minuten sinds de start van de app
  v_growth bigint;
  v_shares_anything boolean;
begin
  perform private.hit_rate_limit('stats:' || v_uid, 60, 3600);

  select * into v_settings from public.account_settings s where s.user_id = v_uid;
  v_shares_anything := v_settings.share_focus_minutes or v_settings.share_xp or v_settings.share_streak;

  if p_time_zone is not null and not private.is_valid_time_zone(p_time_zone) then
    perform private.fail(400, 'validation_failed', 'Onbekende tijdzone.');
  end if;
  -- S-3: zonder delen slaan we geen tijdzone op.
  if p_time_zone is not null and v_shares_anything then
    update public.account_settings s set time_zone = p_time_zone where s.user_id = v_uid;
    v_settings.time_zone := p_time_zone;
  end if;
  v_tz := v_settings.time_zone;
  v_local_now := now() at time zone v_tz;
  v_today := v_local_now::date;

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

  -- Dagen: uniek, binnen 62 dagen, niet in de toekomst (lokale datum), 0-1440 minuten.
  select count(*), count(distinct day), coalesce(sum(focus_minutes), 0),
         count(*) filter (where day is null or focus_minutes is null or focus_minutes not between 0 and 1440
                          or day < v_today - 61 or day > v_today),
         coalesce(max(focus_minutes) filter (where day = v_today), 0)
    into v_count, v_distinct, v_sum, v_bad, v_today_minutes
  from pg_temp.upload_days;
  if v_bad > 0 or v_count <> v_distinct then
    perform private.fail(400, 'validation_failed', 'Dagen moeten uniek zijn, binnen 62 dagen vallen en 0-1440 minuten hebben.');
  end if;
  -- Vandaag kan niet meer focusminuten hebben dan er sinds middernacht voorbij zijn (5 minuten marge).
  if v_today_minutes > extract(epoch from (v_local_now - v_today::timestamp)) / 60 + 5 then
    perform private.fail(422, 'implausible_stats', 'Deze cijfers kloppen niet met de tijd van vandaag.');
  end if;

  v_since_epoch := (extract(epoch from (now() - private.app_epoch())) / 60)::integer;
  if p_total_focus_minutes is not null
     and (p_total_focus_minutes < v_sum or p_total_focus_minutes > least(100000000, v_since_epoch)) then
    perform private.fail(400, 'validation_failed', 'totalFocusMinutes moet minstens de som van days zijn.');
  end if;
  if p_xp is not null and p_xp not between 0 and least(10000000, v_since_epoch) then
    perform private.fail(400, 'validation_failed', 'xp valt buiten het toegestane bereik.');
  end if;
  if p_streak is not null and p_streak not between 0 and least(10000, (v_today - private.app_epoch()::date) + 1) then
    perform private.fail(400, 'validation_failed', 'streak valt buiten het toegestane bereik.');
  end if;

  -- Groei sinds de vorige upload kan niet groter zijn dan de verstreken tijd. Bij de eerste upload (of na
  -- opnieuw aanzetten van delen) is er geen vorige waarde; dan gelden alleen de absolute grenzen hierboven.
  -- Dalen mag altijd (bijvoorbeeld na herinstallatie van de app).
  select * into v_prev from public.user_stats u where u.user_id = v_uid;
  v_elapsed := coalesce((extract(epoch from (now() - v_prev.updated_at)) / 60)::integer, 0) + 10;

  if v_settings.share_focus_minutes then
    if v_prev.total_focus_minutes is not null and p_total_focus_minutes is not null
       and p_total_focus_minutes - v_prev.total_focus_minutes > v_elapsed then
      perform private.fail(422, 'implausible_stats', 'Er kwamen meer focusminuten bij dan er tijd voorbij is.');
    end if;
    if v_prev.total_focus_minutes is not null then
      select coalesce(sum(greatest(0, d.focus_minutes - coalesce(o.focus_minutes, 0))), 0) into v_growth
      from pg_temp.upload_days d
      left join public.daily_focus o on o.user_id = v_uid and o.day = d.day;
      if v_growth > v_elapsed then
        perform private.fail(422, 'implausible_stats', 'Er kwamen meer focusminuten bij dan er tijd voorbij is.');
      end if;
    end if;
  end if;
  if v_settings.share_xp and v_prev.xp is not null and p_xp is not null and p_xp - v_prev.xp > v_elapsed then
    perform private.fail(422, 'implausible_stats', 'Er kwam meer XP bij dan er tijd voorbij is.');
  end if;
  if v_settings.share_xp and v_settings.share_focus_minutes and p_xp is not null and p_total_focus_minutes is not null
     and p_xp > p_total_focus_minutes then
    -- Focus-XP is 1 per focusminuut (compliance C-1), dus nooit meer dan het totaal aan minuten.
    perform private.fail(422, 'implausible_stats', 'XP kan niet hoger zijn dan je focusminuten.');
  end if;
  if v_settings.share_streak and v_prev.streak is not null and p_streak is not null
     and p_streak - v_prev.streak > (v_today - (v_prev.updated_at at time zone v_tz)::date) + 1 then
    perform private.fail(422, 'implausible_stats', 'Je streak kan niet sneller groeien dan één per dag.');
  end if;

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

-- ---------------------------------------------------------------------------------------------
-- S-3  Tijdzone weg zodra niets meer gedeeld wordt; ook niet direct via PATCH account_settings
-- ---------------------------------------------------------------------------------------------
create or replace function private.account_settings_before_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if not (new.share_focus_minutes or new.share_xp or new.share_streak) then
    new.time_zone := 'Europe/Amsterdam';   -- standaardwaarde, zegt niets over de gebruiker
  elsif new.time_zone is distinct from old.time_zone and not private.is_valid_time_zone(new.time_zone) then
    perform private.fail(400, 'validation_failed', 'Onbekende tijdzone.');
  end if;
  new.updated_at := now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------------------------------
-- S-4  Inactief = geen login én geen tokenverversing
-- ---------------------------------------------------------------------------------------------
create or replace function private.run_retention()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_daily integer;
  v_rates integer;
  v_invites integer;
  v_reports integer;
  v_inactive integer;
begin
  delete from public.daily_focus where day < current_date - 62;
  get diagnostics v_daily = row_count;
  delete from private.rate_limits where window_start < now() - interval '2 days';
  get diagnostics v_rates = row_count;
  delete from private.invites where expires_at < now();
  get diagnostics v_invites = row_count;
  delete from private.reports where resolved_at < now() - interval '180 days';
  get diagnostics v_reports = row_count;
  -- Accounts die 24 maanden niet zijn gebruikt: volledig verwijderen (cascade wist alles). "Gebruikt" is
  -- inloggen, een token verversen (zo blijft de app ingelogd) of cijfers uploaden.
  delete from auth.users a
  where greatest(
          coalesce(a.last_sign_in_at, a.created_at),
          (select max(greatest(s.updated_at, s.refreshed_at::timestamptz)) from auth.sessions s where s.user_id = a.id),
          (select u.updated_at from public.user_stats u where u.user_id = a.id)
        ) < now() - interval '24 months'
    and not exists (
      select 1 from public.profiles p
      join private.protected_usernames x on x.username = p.username
      where p.id = a.id);
  get diagnostics v_inactive = row_count;
  return jsonb_build_object('dailyFocus', v_daily, 'rateLimits', v_rates, 'invites', v_invites,
                            'reports', v_reports, 'inactiveAccounts', v_inactive);
end;
$$;

-- Rechten blijven zoals ze waren (create or replace behoudt grants); expliciet voor de duidelijkheid.
revoke execute on function private.app_epoch() from public;
revoke execute on function private.run_retention() from public, anon, authenticated, service_role;
