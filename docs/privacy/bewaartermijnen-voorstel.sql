-- VOORSTEL (fase 3, privacy) voor de Supabase-thread: aanvulling op
-- supabase/migrations/20261205190200_moderation_retention.sql (PR 10).
-- Nog NIET als migratie toegevoegd: de Supabase-thread neemt dit over (als nieuwe migratie) en test het met
-- `supabase db reset` + pgTAP. Toelichting: docs/privacy/bewaartermijnen.md.
--
-- Wat het oplost
-- 1. Inactiviteit: auth.users.last_sign_in_at verandert NIET als supabase-swift het token ververst. Een gebruiker die
--    2 jaar ingelogd blijft en de app dagelijks gebruikt, zou nu na 24 maanden gewist worden. We houden daarom zelf
--    last_active_at bij, op basis van sessies die ververst zijn.
-- 2. Sessies (IP-adres, user agent) bleven onbeperkt staan. Nu: weg na 180 dagen zonder verversen.
-- 3. Auth-auditlog (IP-adres) bleef onbeperkt staan. Nu: 30 dagen.
-- 4. Open vriendverzoeken bleven onbeperkt staan. Nu: 30 dagen (zoals in de privacyverklaring).
-- 5. cron.job_run_details groeit onbeperkt (geen persoonsgegevens, wel opruimen): 30 dagen.

alter table public.account_settings
  add column if not exists last_active_at timestamptz;
comment on column public.account_settings.last_active_at is
  'Laatste keer dat de sessie van dit account ververst werd (bijgewerkt door private.run_retention). Alleen voor de bewaartermijn van 24 maanden; niet zichtbaar voor anderen.';
-- Geen extra grant: authenticated mag alleen de kolommen bijwerken die in de schema-migratie staan.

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

-- De bestaande planning ('focusblok-retention', elk uur op :17) blijft gelden; cron.schedule met dezelfde naam
-- overschrijft hem als dat nodig is:
-- select cron.schedule('focusblok-retention', '17 * * * *', $$select private.run_retention()$$);

-- Voorstel voor pgTAP-tests (supabase/tests/database/):
--  * gebruiker met last_sign_in_at 25 maanden geleden maar sessie gisteren ververst -> blijft bestaan
--  * gebruiker met alles ouder dan 24 maanden -> weg, inclusief profiel, vrienden, cijfers (cascade)
--  * demo-account (review_demo) ouder dan 24 maanden -> blijft
--  * sessie 181 dagen niet ververst -> weg; 179 dagen -> blijft; last_active_at daarna wel gevuld
--  * friend_request van 31 dagen -> weg; 29 dagen -> blijft
--  * export_my_data bevat geen last_active_at van anderen (alleen eigen account)
