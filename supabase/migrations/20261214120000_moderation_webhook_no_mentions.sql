-- Beveiligingstest 2 (B-8): een gebruikersnaam als `everyone` of `here` kon in het moderatiebericht een
-- server-brede @-ping geven. We sturen nu `allowed_mentions: {parse: []}` mee (Discord) en zetten de naam in
-- code-opmaak, zodat Slack en andere ontvangers er geen mention van maken. Verder ongewijzigd.
create or replace function private.notify_moderation()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_url text;
  v_msg text;
begin
  if to_regnamespace('vault') is null or to_regnamespace('net') is null then
    return new;
  end if;
  execute 'select decrypted_secret from vault.decrypted_secrets where name = $1 limit 1'
    into v_url using 'moderation_webhook_url';
  if v_url is null then
    return new;
  end if;
  v_msg := format('FocusBlok: nieuwe melding (%s) over `%s`. Bekijk private.reports, id %s.',
                  new.reason, new.reported_username, new.id);
  execute 'select net.http_post(url := $1, body := $2, headers := $3)'
    using v_url,
          jsonb_build_object('content', v_msg, 'text', v_msg, 'allowed_mentions', jsonb_build_object('parse', '[]'::jsonb)),
          '{"Content-Type": "application/json"}'::jsonb;
  return new;
exception when others then
  raise warning 'focusblok: moderatienotificatie niet verstuurd: %', sqlerrm;
  return new;
end;
$$;

-- B-10: groepsnamen zonder onzichtbare en richting-omkerende tekens (zero-width, bidi-override, BOM).
alter table public.study_groups
  add constraint study_groups_name_visible check (name !~ '[​-‏‪-‮⁠-⁩﻿]');
