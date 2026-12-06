-- FocusBlok: demo-accounts voor App Review elke nacht verversen.
-- Waarom: App Review kan dagen tot weken na indienen pas kijken. Zonder verversing is het weekleaderboard van
-- review_demo dan leeg (dagcijfers ouder dan deze week tellen niet mee), en als de reviewer demo_lisa of demo_noah
-- blokkeert of verwijdert, ziet de volgende reviewer een kaal scherm. Deze functie zet de demo terug in de
-- beginstand. Doet niets zolang de demo-accounts niet bestaan (seedscript supabase/scripts/seed_demo.sql).

create or replace function private.refresh_review_demo()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_review uuid;
  v_lisa uuid;
  v_noah uuid;
begin
  select id into v_review from public.profiles where username = 'review_demo';
  select id into v_lisa from public.profiles where username = 'demo_lisa';
  select id into v_noah from public.profiles where username = 'demo_noah';
  if v_review is null or v_lisa is null or v_noah is null then
    return jsonb_build_object('status', 'skipped');
  end if;

  -- Blokkades tussen demo-accounts weg, vriendschappen terug.
  delete from public.blocks b
  where b.blocker in (v_review, v_lisa, v_noah) and b.blocked in (v_review, v_lisa, v_noah);
  insert into public.friendships (user_a, user_b) values
    (least(v_review, v_lisa), greatest(v_review, v_lisa)),
    (least(v_review, v_noah), greatest(v_review, v_noah))
  on conflict do nothing;

  -- Delen aan voor de twee demovrienden (review_demo zelf mag de reviewer aan- en uitzetten).
  update public.account_settings set share_focus_minutes = true, share_xp = true, share_streak = true, banned_at = null
  where user_id in (v_lisa, v_noah);

  -- Dagcijfers van de afgelopen 14 dagen, zodat week én maand gevuld zijn.
  insert into public.daily_focus (user_id, day, focus_minutes)
  select u.id, current_date - g,
         round((array[45, 90, 30, 60, 75, 20, 50])[1 + g % 7] * u.factor)::int
  from (values (v_review, 1.0), (v_lisa, 1.4), (v_noah, 0.6)) as u(id, factor)
  cross join generate_series(0, 13) g
  on conflict (user_id, day) do update set focus_minutes = excluded.focus_minutes;

  insert into public.user_stats (user_id, total_focus_minutes, xp, streak) values
    (v_lisa, 2150, 2150, 9),
    (v_noah, 870, 870, 2)
  on conflict (user_id) do update set total_focus_minutes = greatest(public.user_stats.total_focus_minutes, excluded.total_focus_minutes),
    xp = greatest(public.user_stats.xp, excluded.xp), streak = excluded.streak, updated_at = now();

  return jsonb_build_object('status', 'refreshed');
end;
$$;

revoke execute on function private.refresh_review_demo() from public, anon, authenticated, service_role;

select cron.schedule('focusblok-review-demo', '7 3 * * *', $$select private.refresh_review_demo()$$);
