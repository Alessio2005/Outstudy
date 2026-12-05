-- FocusBlok: schema, tabellen en Row Level Security.
--
-- Uitgangspunten
-- * Elke tabel in het exposed schema `public` heeft RLS aan. Tabellen die de app nooit direct mag zien
--   (uitnodigingen, meldingen, rate limits, woordenlijsten) staan in het niet-exposed schema `private`
--   en hebben ook RLS aan, zonder policies (defense in depth).
-- * Niets is automatisch zichtbaar voor de Data API: we trekken de standaardrechten in en geven per
--   tabel/kolom alleen wat de app nodig heeft. Schrijven gaat vrijwel altijd via RPC-functies die de
--   regels afdwingen.
-- * Wachtwoorden beheert Supabase Auth (bcrypt in auth.users). Wij slaan geen wachtwoorden op.

create extension if not exists pgcrypto with schema extensions;

create schema if not exists private;
revoke all on schema private from public;
-- authenticated/anon hebben USAGE nodig om de private-functies aan te roepen die de publieke
-- wrapperfuncties gebruiken. Tabellen in private krijgen geen grants, dus lezen kan niet.
grant usage on schema private to anon, authenticated, service_role;

-- Geen automatische rechten voor nieuwe objecten in public (Supabase-advies, opt-in exposure).
alter default privileges for role postgres in schema public
  revoke select, insert, update, delete on tables from anon, authenticated, service_role;
alter default privileges for role postgres in schema public
  revoke execute on functions from anon, authenticated, service_role;
alter default privileges for role postgres in schema public
  revoke execute on functions from public;
alter default privileges for role postgres in schema public
  revoke usage, select on sequences from anon, authenticated, service_role;
alter default privileges for role postgres in schema private
  revoke execute on functions from public;

-- ---------------------------------------------------------------------------------------------
-- Publieke tabellen (exposed, RLS aan)
-- ---------------------------------------------------------------------------------------------

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  username text not null unique
    constraint username_format check (
      username ~ '^[a-z0-9][a-z0-9_.]{1,18}[a-z0-9_]$' and position('..' in username) = 0
    ),
  created_at timestamptz not null default now()
);
comment on table public.profiles is
  'Openbaar deel van een account: alleen id en gebruikersnaam. Zichtbaar voor jezelf, vrienden en wie een verzoek met je open heeft.';

create table public.account_settings (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  accepted_privacy_version text not null check (char_length(accepted_privacy_version) between 1 and 20),
  age_confirmed_at timestamptz not null,
  time_zone text not null default 'Europe/Amsterdam' check (char_length(time_zone) between 1 and 64),
  share_focus_minutes boolean not null default false,
  share_xp boolean not null default false,
  share_streak boolean not null default false,
  username_changed_at timestamptz,
  banned_at timestamptz,
  updated_at timestamptz not null default now()
);
comment on table public.account_settings is 'Eigen instellingen; alleen voor de eigenaar zichtbaar.';

create table public.user_stats (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  total_focus_minutes integer check (total_focus_minutes between 0 and 100000000),
  xp integer check (xp between 0 and 10000000),
  streak integer check (streak between 0 and 10000),
  updated_at timestamptz not null default now()
);
comment on table public.user_stats is
  'Opt-in geaggregeerde cijfers (geen Schermtijd-data). Alleen de eigenaar leest de tabel; vrienden zien cijfers via get_leaderboard.';

create table public.daily_focus (
  user_id uuid not null references public.profiles (id) on delete cascade,
  day date not null,
  focus_minutes integer not null check (focus_minutes between 0 and 1440),
  primary key (user_id, day)
);
create index daily_focus_day_idx on public.daily_focus (day);
comment on table public.daily_focus is 'Focusminuten per dag, max 62 dagen bewaard, alleen bij delen aan.';

create table public.friendships (
  user_a uuid not null references public.profiles (id) on delete cascade,
  user_b uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_a, user_b),
  constraint friendship_order check (user_a < user_b)
);
create index friendships_user_b_idx on public.friendships (user_b);

create table public.friend_requests (
  id uuid primary key default gen_random_uuid(),
  from_user uuid not null references public.profiles (id) on delete cascade,
  to_user uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  constraint friend_request_pair unique (from_user, to_user),
  constraint friend_request_not_self check (from_user <> to_user)
);
create index friend_requests_to_user_idx on public.friend_requests (to_user);

create table public.blocks (
  blocker uuid not null references public.profiles (id) on delete cascade,
  blocked uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker, blocked),
  constraint block_not_self check (blocker <> blocked)
);
create index blocks_blocked_idx on public.blocks (blocked);

-- ---------------------------------------------------------------------------------------------
-- Private tabellen (niet exposed)
-- ---------------------------------------------------------------------------------------------

create table private.invites (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  code_hash bytea not null unique,
  uses integer not null default 0,
  expires_at timestamptz not null
);

create table private.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid references public.profiles (id) on delete set null,
  reported_id uuid not null references public.profiles (id) on delete cascade,
  reported_username text not null,
  reason text not null check (reason in ('username', 'cheating', 'harassment', 'other')),
  details text check (char_length(details) <= 500),
  created_at timestamptz not null default now(),
  resolved_at timestamptz,
  resolution text check (char_length(resolution) <= 200)
);
create index reports_reporter_id_idx on private.reports (reporter_id);
create index reports_reported_id_idx on private.reports (reported_id);
create index reports_open_idx on private.reports (created_at) where resolved_at is null;

create table private.rate_limits (
  key text not null,
  window_start timestamptz not null,
  count integer not null default 0,
  primary key (key, window_start)
);
create index rate_limits_window_start_idx on private.rate_limits (window_start);

create table private.blocked_words (
  word text primary key,
  exact_only boolean not null default false
);

create table private.reserved_usernames (name text primary key);

-- Demo-accounts voor App Review: worden nooit automatisch opgeruimd.
create table private.protected_usernames (username text primary key);

insert into private.reserved_usernames (name) values
  ('admin'), ('administrator'), ('root'), ('system'), ('support'), ('help'), ('moderator'), ('mod'),
  ('staff'), ('focusblok'), ('focus'), ('official'), ('apple'), ('privacy'), ('security'), ('null'),
  ('undefined'), ('me'), ('anonymous'), ('deleted'), ('team'), ('info'), ('noreply'), ('api'), ('www'),
  ('supabase'), ('service'), ('demo')
on conflict do nothing;

insert into private.protected_usernames (username) values ('review_demo'), ('demo_lisa'), ('demo_noah')
on conflict do nothing;

-- ---------------------------------------------------------------------------------------------
-- RLS aan op alles
-- ---------------------------------------------------------------------------------------------

alter table public.profiles enable row level security;
alter table public.account_settings enable row level security;
alter table public.user_stats enable row level security;
alter table public.daily_focus enable row level security;
alter table public.friendships enable row level security;
alter table public.friend_requests enable row level security;
alter table public.blocks enable row level security;
alter table private.invites enable row level security;
alter table private.reports enable row level security;
alter table private.rate_limits enable row level security;
alter table private.blocked_words enable row level security;
alter table private.reserved_usernames enable row level security;
alter table private.protected_usernames enable row level security;

-- Rechten: eerst alles weg, dan precies wat nodig is.
revoke all on all tables in schema public from anon, authenticated;
revoke all on all tables in schema private from anon, authenticated, public;

grant select on public.profiles, public.account_settings, public.user_stats, public.daily_focus,
  public.friendships, public.friend_requests, public.blocks to authenticated;
grant update (time_zone, share_focus_minutes, share_xp, share_streak) on public.account_settings to authenticated;
grant delete on public.friend_requests to authenticated;
grant select, insert, update, delete on all tables in schema public to service_role;
