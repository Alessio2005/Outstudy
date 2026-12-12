# Voorstel: gekoppelde Apple-/Google-identiteit in de account-export

**Status: voorstel, niet toegepast.** Dit is een Supabase-wijziging (nieuwe migratie). Die maak of pas ik niet op eigen
initiatief toe; wacht op akkoord van Alessio. Staat bewust niet in `supabase/migrations/`.

## Probleem
`private.export_my_data()` (huidige versie: `20261207180000_samen_study_groups.sql`) neemt `private.social_identities`
niet mee. Aanbieder en `sub` zijn accountgegevens die bij een inzageverzoek horen.

## Wat de export wel en niet krijgt
- Wel: `signInMethod` (`apple`, `google` of `password`) en `linkedIdentity: { provider, linkedAt }`.
- Niet: het `subject` (de `sub` is een vaste ID van de aanbieder en voegt voor de gebruiker niets begrijpelijks toe;
  op verzoek kan hij alsnog), en nooit `apple_refresh_token`, access tokens of andere geheimen.

## Voorgestelde migratie (zelfde patroon als de studiegroepen-uitbreiding)
```sql
alter function private.export_my_data() rename to export_my_data_v2;

create function private.export_my_data()
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare v_uid uuid := auth.uid();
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
```
Test (`supabase/tests`): een Apple-account exporteert `provider` en `linkedAt`, en de export bevat de teksten
`apple_refresh_token`, `appleRefreshToken` en het `subject` niet; een wachtwoordaccount krijgt `linkedIdentity: null`.
Terugdraaien: hernoem `export_my_data_v2` terug (de tabel verandert niet).

## Accountverwijdering: wat ik vond (code gelezen, niet uitgevoerd)
- `delete-account` eist een verse login bij dezelfde aanbieder (`sub` moet kloppen), logt overal uit en verwijdert de
  gebruiker; `social_identities` verdwijnt via `on delete cascade`. Apple-toegang wordt daarna ingetrokken met het
  bewaarde refresh token.
- Google: er wordt geen token bewaard, dus er is niets in te trekken; de gebruiker beheert de koppeling zelf in zijn Google-account.
- Aandachtspunt (P2): faalt `appleRevoke` (netwerk/Apple), dan wordt dat alleen gelogd en is het token door de
  verwijdering weg, dus er is geen herkansing. Optie: eerst intrekken, en pas bij succes (of bij ontbrekend token) de
  gebruiker verwijderen, of de fout aan de app teruggeven. Dit verandert de Edge Function; ook dat eerst met akkoord.
- Niet te verifiëren zonder live Apple-sleutels: dat het intrekken bij Apple echt slaagt. Handmatig testen in een staging-project.
