-- Tabellen in het niet-exposed schema `private` zijn alleen voor SECURITY DEFINER-functies en de beheerder.
-- Expliciete weigerpolicies voor de app-rollen maken dat zichtbaar (en lossen advisor 0008 op).
create policy "Geen toegang voor app-rollen" on private.invites as restrictive for all to anon, authenticated using (false) with check (false);
create policy "Geen toegang voor app-rollen" on private.reports as restrictive for all to anon, authenticated using (false) with check (false);
create policy "Geen toegang voor app-rollen" on private.rate_limits as restrictive for all to anon, authenticated using (false) with check (false);
create policy "Geen toegang voor app-rollen" on private.blocked_words as restrictive for all to anon, authenticated using (false) with check (false);
create policy "Geen toegang voor app-rollen" on private.reserved_usernames as restrictive for all to anon, authenticated using (false) with check (false);
create policy "Geen toegang voor app-rollen" on private.protected_usernames as restrictive for all to anon, authenticated using (false) with check (false);
