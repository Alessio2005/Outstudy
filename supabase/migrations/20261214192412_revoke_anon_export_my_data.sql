-- Anonieme clients mogen private.export_my_data() niet uitvoeren (hij vereist toch een ingelogde gebruiker).
revoke execute on function private.export_my_data() from public, anon;
grant execute on function private.export_my_data() to authenticated;
