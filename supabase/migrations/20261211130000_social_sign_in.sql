-- Inloggen met Apple of Google (Edge Function `social-login`).
-- We bewaren alleen de vaste gebruikers-ID van de aanbieder (`sub`), nooit een e-mailadres of naam.
-- Bij Apple bewaren we ook het refresh token, uitsluitend om de toegang van de app in te trekken als iemand zijn
-- account verwijdert (App Store-richtlijn 5.1.1(v)). Het verdwijnt samen met het account (ON DELETE CASCADE).

create table private.social_identities (
  provider text not null check (provider in ('apple', 'google')),
  subject text not null check (char_length(subject) between 1 and 255),
  user_id uuid not null unique references auth.users (id) on delete cascade,
  apple_refresh_token text check (apple_refresh_token is null or provider = 'apple'),
  created_at timestamptz not null default now(),
  primary key (provider, subject)
);
alter table private.social_identities enable row level security;
create policy "Geen toegang voor app-rollen" on private.social_identities
  as restrictive for all to anon, authenticated using (false) with check (false);

-- Hoe je inlogt: de app verbergt "Wachtwoord wijzigen" voor Apple- en Google-accounts en vraagt bij verwijderen
-- een nieuwe Apple- of Google-login in plaats van een wachtwoord.
create or replace function private.me_json(p_user uuid)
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
    'acceptedPrivacyVersion', s.accepted_privacy_version,
    'signInMethod', coalesce((select i.provider from private.social_identities i where i.user_id = p.id), 'password')
  )
  from public.profiles p
  join public.account_settings s on s.user_id = p.id
  where p.id = p_user;
$$;

-- Alleen voor de Edge Functions (service_role).
create function public.svc_social_user(p_provider text, p_subject text)
returns uuid language sql stable security definer set search_path = ''
as $$ select i.user_id from private.social_identities i where i.provider = p_provider and i.subject = p_subject; $$;

create function public.svc_social_link(p_provider text, p_subject text, p_user uuid, p_apple_token text)
returns void language sql security definer set search_path = ''
as $$
  insert into private.social_identities (provider, subject, user_id, apple_refresh_token)
  values (p_provider, p_subject, p_user, case when p_provider = 'apple' then p_apple_token end);
$$;

create function public.svc_social_set_apple_token(p_user uuid, p_token text)
returns void language sql security definer set search_path = ''
as $$ update private.social_identities set apple_refresh_token = p_token where user_id = p_user and provider = 'apple'; $$;

create function public.svc_social_get(p_user uuid)
returns jsonb language sql stable security definer set search_path = ''
as $$
  select jsonb_build_object('provider', i.provider, 'subject', i.subject, 'appleRefreshToken', i.apple_refresh_token)
  from private.social_identities i where i.user_id = p_user;
$$;

revoke execute on function
  public.svc_social_user(text, text), public.svc_social_link(text, text, uuid, text),
  public.svc_social_set_apple_token(uuid, text), public.svc_social_get(uuid)
  from public, anon, authenticated;
grant execute on function
  public.svc_social_user(text, text), public.svc_social_link(text, text, uuid, text),
  public.svc_social_set_apple_token(uuid, text), public.svc_social_get(uuid)
  to service_role;
