-- Demo-accounts voor App Review: review_demo met vrienden demo_lisa en demo_noah.
-- Draaien (eenmalig, als beheerder): psql "$DB_URL" -v demo_password='...' -f supabase/scripts/seed_demo.sql
-- of in de SQL-editor met het wachtwoord ingevuld op de plek van :'demo_password'.
-- Inloggen in de app: gebruikersnaam review_demo + dat wachtwoord. Idempotent.
-- Wachtwoorden worden gehasht met bcrypt van pgcrypto, hetzelfde formaat dat Supabase Auth zelf gebruikt.
begin;
-- Demo-namen (demo_…, review_…) zijn voor gewone registraties geblokkeerd; alleen dit script mag ze aanmaken.
set local focusblok.seeding = 'on';

create temporary table demo_users (id uuid, username text) on commit drop;
insert into demo_users values
  ('d0000000-0000-4000-8000-000000000001', 'review_demo'),
  ('d0000000-0000-4000-8000-000000000002', 'demo_lisa'),
  ('d0000000-0000-4000-8000-000000000003', 'demo_noah');

insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
                        raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
                        confirmation_token, recovery_token, email_change_token_new, email_change)
select '00000000-0000-0000-0000-000000000000', d.id, 'authenticated', 'authenticated',
       d.id || '@users.focusblok.invalid',
       extensions.crypt(:'demo_password', extensions.gen_salt('bf', 10)), now(),
       jsonb_build_object('provider', 'email', 'providers', jsonb_build_array('email'), 'username', d.username,
                          'accepted_privacy_version', 'demo', 'age_confirmed', true),
       '{}'::jsonb, now(), now(), '', '', '', ''
from demo_users d
on conflict (id) do update set encrypted_password = excluded.encrypted_password, updated_at = now();

insert into auth.identities (id, user_id, provider_id, provider, identity_data, last_sign_in_at, created_at, updated_at)
select gen_random_uuid(), d.id, d.id::text, 'email',
       jsonb_build_object('sub', d.id::text, 'email', d.id || '@users.focusblok.invalid', 'email_verified', true),
       now(), now(), now()
from demo_users d
on conflict (provider_id, provider) do nothing;

update public.account_settings set share_focus_minutes = true, share_xp = true, share_streak = true
where user_id in (select id from demo_users);

insert into public.friendships (user_a, user_b) values
  ('d0000000-0000-4000-8000-000000000001', 'd0000000-0000-4000-8000-000000000002'),
  ('d0000000-0000-4000-8000-000000000001', 'd0000000-0000-4000-8000-000000000003')
on conflict do nothing;

insert into public.user_stats (user_id, total_focus_minutes, xp, streak) values
  ('d0000000-0000-4000-8000-000000000001', 1260, 1260, 4),
  ('d0000000-0000-4000-8000-000000000002', 2150, 2150, 9),
  ('d0000000-0000-4000-8000-000000000003', 870, 870, 2)
on conflict (user_id) do update set total_focus_minutes = excluded.total_focus_minutes, xp = excluded.xp,
  streak = excluded.streak, updated_at = now();

insert into public.daily_focus (user_id, day, focus_minutes)
select d.id, current_date - g,
       round((array[45, 90, 30, 60, 75, 20, 50])[1 + g % 7]
             * case d.username when 'demo_lisa' then 1.4 when 'demo_noah' then 0.6 else 1 end)::int
from demo_users d cross join generate_series(0, 13) g
on conflict (user_id, day) do update set focus_minutes = excluded.focus_minutes;

commit;
