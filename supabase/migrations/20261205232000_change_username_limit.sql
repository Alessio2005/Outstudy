-- change_username (securitytest fase 2): geen onbeperkt testen meer of een naam bezet is.
-- - Limiet: 10 pogingen per uur per gebruiker (telt geldige namen die je niet al hebt).
-- - username_taken gaat als soft_error terug (409 zonder rollback), zodat de poging blijft meetellen.
create or replace function private.change_username(p_username text)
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
  perform private.hit_rate_limit('change_username:' || v_uid, 10, 3600);
  begin
    update public.profiles p set username = v_name where p.id = v_uid;
  exception when unique_violation then
    return private.soft_error(409, 'username_taken', 'Deze gebruikersnaam is al bezet.');
  end;
  update public.account_settings s set username_changed_at = now() where s.user_id = v_uid;
  return private.me_json(v_uid);
end;
$$;
