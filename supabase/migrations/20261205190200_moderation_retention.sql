-- FocusBlok: woordfilter, moderatie-hulpfuncties en bewaartermijnen (pg_cron).

-- Woorden die niet in een gebruikersnaam mogen (NL/EN). exact_only = alleen verboden als hele naam.
insert into private.blocked_words (word, exact_only) values
  ('kanker', false),
  ('kankr', false),
  ('tering', false),
  ('tyfus', false),
  ('klootzak', false),
  ('lul', true),
  ('kut', true),
  ('kutje', false),
  ('hoer', false),
  ('slet', false),
  ('neuk', false),
  ('pik', true),
  ('flikker', false),
  ('mietje', false),
  ('nikker', false),
  ('neger', false),
  ('kech', false),
  ('mongool', true),
  ('mongol', true),
  ('debiel', false),
  ('homo', false),
  ('gay', true),
  ('lesbo', false),
  ('pedo', false),
  ('verkracht', false),
  ('nazi', false),
  ('hitler', false),
  ('holocaust', false),
  ('kkk', false),
  ('jihad', false),
  ('isis', true),
  ('terrorist', false),
  ('kontgat', false),
  ('reet', true),
  ('poep', true),
  ('drol', false),
  ('pis', true),
  ('zeik', false),
  ('sukkel', false),
  ('hoer', true),
  ('fuck', false),
  ('fuk', false),
  ('shit', false),
  ('bitch', false),
  ('cunt', false),
  ('dick', false),
  ('cock', true),
  ('pussy', false),
  ('asshole', false),
  ('bastard', false),
  ('whore', false),
  ('slut', false),
  ('nigg', false),
  ('nigga', false),
  ('fag', false),
  ('retard', false),
  ('rape', true),
  ('rapist', false),
  ('porn', false),
  ('sex', true),
  ('xxx', true),
  ('penis', false),
  ('vagina', false),
  ('boob', false),
  ('tits', true),
  ('dildo', false),
  ('anal', true),
  ('cum', true),
  ('milf', false),
  ('hentai', false),
  ('nude', false),
  ('naked', false),
  ('killyou', false),
  ('suicide', false),
  ('kys', true),
  ('wtf', true),
  ('heil', true),
  ('swastika', false)
on conflict do nothing;

-- ---------------------------------------------------------------------------------------------
-- Moderatie (alleen voor de beheerder in de SQL-editor; niet bereikbaar via de API)
-- ---------------------------------------------------------------------------------------------

create function private.open_reports()
returns table (id uuid, created_at timestamptz, reason text, reported_id uuid, reported_username text,
               current_username text, details text, reporter_id uuid)
language sql
stable
set search_path = ''
as $$
  select r.id, r.created_at, r.reason, r.reported_id, r.reported_username, p.username, r.details, r.reporter_id
  from private.reports r
  left join public.profiles p on p.id = r.reported_id
  where r.resolved_at is null
  order by r.created_at;
$$;

create function private.resolve_report(p_report_id uuid, p_resolution text)
returns void
language sql
set search_path = ''
as $$
  update private.reports set resolved_at = now(), resolution = left(p_resolution, 200) where id = p_report_id;
$$;

-- Verbannen: account blijft bestaan (voor eventuele bezwaar), maar kan niet meer inloggen en verdwijnt
-- uit leaderboards en zoekresultaten. Lopende sessies worden ingetrokken.
create function private.ban_user(p_user_id uuid)
returns void
language plpgsql
set search_path = ''
as $$
begin
  update public.account_settings set banned_at = now() where user_id = p_user_id;
  update auth.users set banned_until = now() + interval '100 years' where id = p_user_id;
  delete from auth.sessions where user_id = p_user_id;
end;
$$;

create function private.unban_user(p_user_id uuid)
returns void
language plpgsql
set search_path = ''
as $$
begin
  update public.account_settings set banned_at = null where user_id = p_user_id;
  update auth.users set banned_until = null where id = p_user_id;
end;
$$;

-- Ongepaste naam vervangen door een neutrale naam; de gebruiker kan daarna zelf een nieuwe kiezen.
create function private.force_rename(p_user_id uuid, p_new_username text default null)
returns text
language plpgsql
set search_path = ''
as $$
declare
  v_name text := coalesce(p_new_username, 'user_' || substr(replace(p_user_id::text, '-', ''), 1, 10));
begin
  update public.profiles set username = v_name where id = p_user_id;
  update public.account_settings set username_changed_at = null where user_id = p_user_id;
  return v_name;
end;
$$;

revoke execute on function private.open_reports(), private.resolve_report(uuid, text), private.ban_user(uuid),
  private.unban_user(uuid), private.force_rename(uuid, text) from public, anon, authenticated, service_role;

-- ---------------------------------------------------------------------------------------------
-- Bewaartermijnen
-- ---------------------------------------------------------------------------------------------

create function private.run_retention()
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
  -- Accounts die 24 maanden niet zijn gebruikt: volledig verwijderen (cascade wist alles).
  delete from auth.users a
  where coalesce(a.last_sign_in_at, a.created_at) < now() - interval '24 months'
    and not exists (
      select 1 from public.profiles p
      join private.protected_usernames x on x.username = p.username
      where p.id = a.id);
  get diagnostics v_inactive = row_count;
  return jsonb_build_object('dailyFocus', v_daily, 'rateLimits', v_rates, 'invites', v_invites,
                            'reports', v_reports, 'inactiveAccounts', v_inactive);
end;
$$;

revoke execute on function private.run_retention() from public, anon, authenticated, service_role;

create extension if not exists pg_cron;
create extension if not exists pg_net with schema extensions;

select cron.schedule('focusblok-retention', '17 * * * *', $$select private.run_retention()$$);
