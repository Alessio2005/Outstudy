-- Bewaartermijnen aangescherpt (voorstel uit de privacythread, fase 3).
-- 1. Inactiviteit: auth.users.last_sign_in_at verandert niet bij het verversen van een token. We houden daarom
--    zelf account_settings.last_active_at bij uit auth.sessions, zodat actieve gebruikers na 24 maanden niet
--    ten onrechte gewist worden.
-- 2. Sessies (IP-adres, user agent) weg na 180 dagen zonder verversen; refresh tokens gaan mee via cascade.
-- 3. Auth-auditlog (IP-adressen) na 30 dagen weg.
-- 4. Open vriendverzoeken na 30 dagen weg.
-- 5. Logboek van pg_cron na 30 dagen weg.
-- Daarnaast bevat export_my_data nu ook lastActiveAt en de eigen sessies.

alter table public.account_settings add column if not exists last_active_at timestamptz;
comment on column public.account_settings.last_active_at is
  'Laatste keer dat een sessie van dit account ververst werd (bijgewerkt door private.run_retention). Alleen voor de bewaartermijn van 24 maanden.';

-- Het bijwerken van last_active_at door de opruimtaak telt niet als wijziging van de instellingen.
-- De tijdzoneregel (S-3) komt uit 20261205210000_security_hardening.sql en blijft gelijk.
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
  if (to_jsonb(new) - 'last_active_at' - 'updated_at') is distinct from (to_jsonb(old) - 'last_active_at' - 'updated_at') then
    new.updated_at := now();
  end if;
  return new;
end;
$$;

create or replace function private.run_retention()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_active integer;
  v_sessions integer;
  v_audit integer := 0;
  v_requests integer;
  v_daily integer;
  v_rates integer;
  v_invites integer;
  v_reports integer;
  v_inactive integer;
  v_cron integer := 0;
begin
  -- 1. Activiteit vastleggen vóórdat oude sessies verdwijnen.
  update public.account_settings s
  set last_active_at = x.last_seen
  from (
    select ses.user_id,
           max(greatest(ses.updated_at, ses.refreshed_at at time zone 'UTC', ses.created_at)) as last_seen
    from auth.sessions ses
    group by ses.user_id
  ) x
  where x.user_id = s.user_id
    and (s.last_active_at is null or x.last_seen > s.last_active_at);
  get diagnostics v_active = row_count;

  -- 2. Sessies die 180 dagen niet ververst zijn (refresh tokens gaan mee via ON DELETE CASCADE).
  delete from auth.sessions ses
  where greatest(ses.updated_at, ses.refreshed_at at time zone 'UTC', ses.created_at) < now() - interval '180 days';
  get diagnostics v_sessions = row_count;

  -- 3. Auditlog van Supabase Auth (bevat IP-adressen). Bestaat alleen als Auth naar de database logt.
  if to_regclass('auth.audit_log_entries') is not null then
    execute 'delete from auth.audit_log_entries where created_at < now() - interval ''30 days''';
    get diagnostics v_audit = row_count;
  end if;

  -- 4. Open vriendverzoeken.
  delete from public.friend_requests where created_at < now() - interval '30 days';
  get diagnostics v_requests = row_count;

  -- Ongewijzigd uit PR 10:
  delete from public.daily_focus where day < current_date - 62;
  get diagnostics v_daily = row_count;
  delete from private.rate_limits where window_start < now() - interval '2 days';
  get diagnostics v_rates = row_count;
  delete from private.invites where expires_at < now();
  get diagnostics v_invites = row_count;
  delete from private.reports where resolved_at < now() - interval '180 days';
  get diagnostics v_reports = row_count;

  -- 5. Accounts 24 maanden niet gebruikt: laatste inlog, laatste verversing of laatste upload, wat het laatst was.
  delete from auth.users a
  where greatest(
          a.created_at,
          a.last_sign_in_at,
          (select s.last_active_at from public.account_settings s where s.user_id = a.id),
          (select u.updated_at from public.user_stats u where u.user_id = a.id)
        ) < now() - interval '24 months'
    and not exists (
      select 1 from public.profiles p
      join private.protected_usernames x on x.username = p.username
      where p.id = a.id);
  get diagnostics v_inactive = row_count;

  -- 6. Logboek van pg_cron zelf.
  if to_regclass('cron.job_run_details') is not null then
    execute 'delete from cron.job_run_details where end_time < now() - interval ''30 days''';
    get diagnostics v_cron = row_count;
  end if;

  return jsonb_build_object('lastActiveUpdated', v_active, 'sessions', v_sessions, 'authAuditLog', v_audit,
                            'friendRequests', v_requests, 'dailyFocus', v_daily, 'rateLimits', v_rates,
                            'invites', v_invites, 'reports', v_reports, 'inactiveAccounts', v_inactive,
                            'cronLog', v_cron);
end;
$$;

revoke execute on function private.run_retention() from public, anon, authenticated, service_role;

create or replace function private.export_my_data()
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
    'account', (select jsonb_build_object('createdAt', a.created_at, 'lastSignInAt', a.last_sign_in_at,
                                          'lastActiveAt', s.last_active_at)
                from auth.users a left join public.account_settings s on s.user_id = a.id
                where a.id = v_uid),
    'sessions', (select coalesce(jsonb_agg(jsonb_build_object(
                  'createdAt', ses.created_at, 'updatedAt', ses.updated_at,
                  'refreshedAt', ses.refreshed_at at time zone 'UTC', 'notAfter', ses.not_after,
                  'ipAddress', host(ses.ip), 'userAgent', ses.user_agent) order by ses.created_at), '[]'::jsonb)
                 from auth.sessions ses where ses.user_id = v_uid),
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
