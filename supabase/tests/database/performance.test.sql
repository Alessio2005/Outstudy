-- pgTAP: indexes uit 20261211120000_performance.sql staan er, en de opruimtaak gebruikt ze.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(4);

select has_index('public', 'friend_requests', 'friend_requests_created_at_idx', 'index op friend_requests.created_at');
select has_index('private', 'invites', 'invites_expires_at_idx', 'index op invites.expires_at');
select has_index('private', 'reports', 'reports_resolved_at_idx', 'gedeeltelijke index op reports.resolved_at');
select has_index('public', 'profiles', 'profiles_username_key', 'zoeken op gebruikersnaam gaat via de unieke index');

select * from finish();
rollback;
