-- Account-export: gekoppelde Apple- of Google-identiteit (inzagerecht).
-- De export krijgt `signInMethod` en `linkedIdentity` (aanbieder en koppeldatum). Bewust NIET: het `subject` van de
-- aanbieder en `apple_refresh_token` (een geheim). Gedrag en rechten van andere functies veranderen niet.
-- Terugdraaien: `alter function private.export_my_data() rename to ...; alter function private.export_my_data_v2()
-- rename to export_my_data;` (de tabel verandert niet).

alter function private.export_my_data() rename to export_my_data_v2;

create function private.export_my_data()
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
  return private.export_my_data_v2() || jsonb_build_object(
    'signInMethod', coalesce((select i.provider from private.social_identities i where i.user_id = v_uid), 'password'),
    'linkedIdentity', (select jsonb_build_object('provider', i.provider, 'linkedAt', i.created_at)
                       from private.social_identities i where i.user_id = v_uid));
end;
$$;

revoke execute on function private.export_my_data_v2() from public, anon, authenticated;
grant execute on function private.export_my_data() to authenticated;
