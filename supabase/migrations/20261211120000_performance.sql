-- Performance: indexes voor de nachtelijke opruimtaak en de moderatie.
-- Gedrag en rechten veranderen niet.
--
-- N+1-controle (2026-12-11): de server heeft geen N+1. Elke app-actie is één RPC die alles in één
-- query ophaalt (get_friends, get_friend_requests en get_leaderboard joinen profiles in één keer).
-- De weeksom in get_leaderboard is een subquery per vriend, maar dat is een index-range-scan op de
-- primaire sleutel (user_id, day) binnen dezelfde query, geen extra round-trip. Een group-by-variant
-- is getest en was trager (hash join met seq scan op heel daily_focus), dus die blijft zoals hij is.

-- ---------------------------------------------------------------------------------------------
-- Indexes
-- ---------------------------------------------------------------------------------------------
-- Zoekkolommen die de app gebruikt hadden al een index: profiles.username (unique, voor
-- lookup_user, resolve_login en verzoeken op naam), friendships (user_a, user_b) + user_b,
-- friend_requests (from_user, to_user) + to_user, blocks (blocker, blocked) + blocked,
-- daily_focus (user_id, day) + day, reports reporter_id/reported_id en open meldingen.
-- Wat nog ontbrak, zijn de kolommen waarop run_retention() elke nacht filtert; zonder index
-- leest die elke nacht de hele tabel.
create index if not exists friend_requests_created_at_idx on public.friend_requests (created_at);
create index if not exists invites_expires_at_idx on private.invites (expires_at);
create index if not exists reports_resolved_at_idx on private.reports (resolved_at) where resolved_at is not null;


analyze public.friend_requests;
analyze private.invites;
analyze private.reports;
