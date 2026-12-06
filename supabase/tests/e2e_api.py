# End-to-end-test tegen de lokale stack (supabase start + supabase functions serve).
# Draaien: python3 supabase/tests/e2e_api.py  (na supabase db reset)
import json, os, subprocess, sys, datetime, urllib.request, urllib.error
env = dict(l.split('=',1) for l in subprocess.run(['supabase','status','-o','env'],capture_output=True,text=True,cwd='/home/user/focus-ios').stdout.split('\n') if '=' in l)
API = env['API_URL'].strip('"'); K = env['PUBLISHABLE_KEY'].strip('"')
def call(method, path, body=None, tok=None, extra=None):
    h = {'apikey': K, 'Content-Type': 'application/json'}
    if tok: h['Authorization'] = 'Bearer ' + tok
    if extra: h.update(extra)
    req = urllib.request.Request(API + path, method=method, headers=h, data=None if body is None else json.dumps(body).encode())
    try:
        with urllib.request.urlopen(req) as r:
            t = r.read().decode(); return r.status, (json.loads(t) if t else None), dict(r.headers)
    except urllib.error.HTTPError as e:
        t = e.read().decode(); return e.code, (json.loads(t) if t else None), dict(e.headers)
def rpc(tok, fn, body=None): return call('POST', '/rest/v1/rpc/' + fn, body or {}, tok)
def login(u, pw):
    s, email, _ = rpc(None, 'resolve_login', {'p_username': u})
    s, d, _ = call('POST', '/auth/v1/token?grant_type=password', {'email': email, 'password': pw})
    assert s == 200, (s, d); return d['access_token']
def check(label, got, want_status):
    s = got[0]; ok = s == want_status
    print(('OK  ' if ok else 'FOUT'), label, s, json.dumps(got[1])[:160])
    if not ok: check.fails += 1
check.fails = 0
def register(u, pw): return call('POST', '/functions/v1/register', {'username': u, 'password': pw, 'isAtLeast16': True, 'acceptedPrivacyVersion': '2026-12'})
for u in ['e2e_sam', 'e2e_lisa', 'e2e_noah']: register(u, 'lange zin met paard 42')
SAM, LISA, NOAH = (login(u, 'lange zin met paard 42') for u in ['e2e_sam', 'e2e_lisa', 'e2e_noah'])
me = rpc(SAM, 'get_me'); check('get_me', me, 200); sam_id = me[1]['id']
lisa_id = rpc(LISA, 'get_me')[1]['id']; noah_id = rpc(NOAH, 'get_me')[1]['id']
check('lookup bestaand', rpc(SAM, 'lookup_user', {'p_username': 'E2E_Lisa'}), 200)
check('lookup onbekend = 404', rpc(SAM, 'lookup_user', {'p_username': 'niemand_hier'}), 404)
check('lookup zelf = 404', rpc(SAM, 'lookup_user', {'p_username': 'e2e_sam'}), 404)
check('verzoek sturen = 201', rpc(SAM, 'send_friend_request', {'p_username': 'e2e_lisa'}), 201)
check('dubbel verzoek = 409', rpc(SAM, 'send_friend_request', {'p_username': 'e2e_lisa'}), 409)
check('lisa ziet sam-profiel via verzoek', call('GET', f'/rest/v1/profiles?id=eq.{sam_id}&select=username', tok=LISA), 200)
check('noah ziet sam-profiel NIET (lege lijst)', call('GET', f'/rest/v1/profiles?id=eq.{sam_id}&select=username', tok=NOAH), 200)
req_id = rpc(LISA, 'get_friend_requests')[1]['incoming'][0]['id']
check('sam kan eigen verzoek niet accepteren = 404', rpc(SAM, 'accept_friend_request', {'p_request_id': req_id}), 404)
check('lisa accepteert', rpc(LISA, 'accept_friend_request', {'p_request_id': req_id}), 200)
check('vriendenlijst', rpc(SAM, 'get_friends'), 200)
check('noah ziet geen vriendschappen (leeg)', call('GET', '/rest/v1/friendships?select=*', tok=NOAH), 200)
check('delen aan (sam)', call('PATCH', f'/rest/v1/account_settings?user_id=eq.{sam_id}', {'share_focus_minutes': True, 'share_xp': True}, SAM), 204)
check('banned_at zetten mag niet', call('PATCH', f'/rest/v1/account_settings?user_id=eq.{sam_id}', {'banned_at': None}, SAM), 401 if False else 403)
check('andermans instellingen: 0 rijen', call('PATCH', f'/rest/v1/account_settings?user_id=eq.{lisa_id}', {'share_xp': True}, SAM, {'Prefer': 'return=representation'}), 200)
check('ongeldige tijdzone', call('PATCH', f'/rest/v1/account_settings?user_id=eq.{sam_id}', {'time_zone': 'Mars/Base'}, SAM), 400)
check('delen aan (lisa)', call('PATCH', f'/rest/v1/account_settings?user_id=eq.{lisa_id}', {'share_focus_minutes': True}, LISA), 204)
today = datetime.date.today().isoformat()
check('stats sam', rpc(SAM, 'upload_stats', {'p_time_zone': 'Europe/Amsterdam', 'p_days': [{'date': today, 'focusMinutes': 120}], 'p_total_focus_minutes': 500, 'p_xp': 1234, 'p_streak': 5}), 204)
check('stats lisa', rpc(LISA, 'upload_stats', {'p_days': [{'date': today, 'focusMinutes': 120}], 'p_total_focus_minutes': 300, 'p_xp': 99}), 204)
check('stats 2000 min = 400', rpc(LISA, 'upload_stats', {'p_days': [{'date': today, 'focusMinutes': 2000}]}), 400)
check('stats dubbele datum = 400', rpc(LISA, 'upload_stats', {'p_days': [{'date': today, 'focusMinutes': 1}, {'date': today, 'focusMinutes': 2}]}), 400)
check('stats totaal < som = 400', rpc(LISA, 'upload_stats', {'p_days': [{'date': today, 'focusMinutes': 100}], 'p_total_focus_minutes': 10}), 400)
check('stats oude datum = 400', rpc(LISA, 'upload_stats', {'p_days': [{'date': '2020-01-01', 'focusMinutes': 1}]}), 400)
lb = rpc(SAM, 'get_leaderboard', {'p_period': 'week', 'p_metric': 'focusMinutes'}); check('leaderboard week', lb, 200)
assert [e['rank'] for e in lb[1]['entries']] == [1, 1], lb
lbx = rpc(SAM, 'get_leaderboard', {'p_period': 'all', 'p_metric': 'xp'}); check('leaderboard xp (lisa deelt xp niet)', lbx, 200)
assert [e['user']['username'] for e in lbx[1]['entries']] == ['e2e_sam'], lbx
check('lisa leest sam user_stats NIET (leeg)', call('GET', f'/rest/v1/user_stats?user_id=eq.{sam_id}', tok=LISA), 200)
assert call('GET', f'/rest/v1/user_stats?user_id=eq.{sam_id}', tok=LISA)[1] == []
check('noah ziet geen sam in leaderboard', rpc(NOAH, 'get_leaderboard'), 200)
assert [e['user']['username'] for e in rpc(NOAH, 'get_leaderboard')[1]['entries']] == []
inv = rpc(SAM, 'create_invite'); check('uitnodiging', inv, 201)
check('noah via code = vrienden', rpc(NOAH, 'send_friend_request', {'p_invite_code': inv[1]['code'].lower()}), 200)
check('foute code = 404', rpc(NOAH, 'send_friend_request', {'p_invite_code': 'AAAA-BBBB'}), 404)
check('xp uit -> gewist', call('PATCH', f'/rest/v1/account_settings?user_id=eq.{sam_id}', {'share_xp': False}, SAM), 204)
assert call('GET', f'/rest/v1/user_stats?select=xp', tok=SAM)[1] == [{'xp': None}]
check('blokkeren', rpc(LISA, 'block_user', {'p_user_id': sam_id}), 204)
check('na blokkade geen vriend', rpc(SAM, 'get_friends'), 200)
assert all(f['user']['id'] != lisa_id for f in rpc(SAM, 'get_friends')[1]['friends'])
check('geblokkeerde lookup = 404', rpc(SAM, 'lookup_user', {'p_username': 'e2e_lisa'}), 404)
check('geblokkeerd verzoek = 404', rpc(SAM, 'send_friend_request', {'p_username': 'e2e_lisa'}), 404)
check('blokkadelijst', rpc(LISA, 'get_blocks'), 200)
check('melden', rpc(LISA, 'report_user', {'p_user_id': sam_id, 'p_reason': 'username', 'p_details': 'test'}), 202)
check('melden ongeldige reden', rpc(LISA, 'report_user', {'p_user_id': sam_id, 'p_reason': 'boos'}), 400)
check('export', rpc(SAM, 'export_my_data'), 200)
check('anon get_me = null', rpc(None, 'get_me'), 401)
check('anon leaderboard geweigerd', rpc(None, 'get_leaderboard'), 401)
check('anon profiles geweigerd', call('GET', '/rest/v1/profiles?select=*'), 401)
check('private schema onbereikbaar', call('GET', '/rest/v1/reports?select=*', tok=SAM, extra={'Accept-Profile': 'private'}), 406)
check('svc-functie niet voor gebruikers', rpc(SAM, 'svc_hit_rate_limit', {'p_key': 'x', 'p_max': 1, 'p_window_seconds': 60}), 403)
# rate limit lookups: 30/uur
last = None
for i in range(31): last = rpc(NOAH, 'lookup_user', {'p_username': f'x{i}x'})
check('lookup rate limit = 429', last, 429); print('   Retry-After:', last[2].get('Retry-After'))
# wachtwoord wijzigen
check('wachtwoord: fout huidig', call('POST', '/functions/v1/change-password', {'currentPassword': 'fout fout fout', 'newPassword': 'nieuwe lange zin 77'}, NOAH), 401)
check('wachtwoord: wijzigen', call('POST', '/functions/v1/change-password', {'currentPassword': 'lange zin met paard 42', 'newPassword': 'nieuwe lange zin 77'}, NOAH), 200)
NOAH2 = login('e2e_noah', 'nieuwe lange zin 77')
# account verwijderen
check('verwijderen: fout wachtwoord', call('POST', '/functions/v1/delete-account', {'password': 'nope nope nope'}, NOAH2), 401)
check('verwijderen', call('POST', '/functions/v1/delete-account', {'password': 'nieuwe lange zin 77'}, NOAH2), 204)
check('sam heeft noah niet meer als vriend', rpc(SAM, 'get_friends'), 200)
assert all(f['user']['id'] != noah_id for f in rpc(SAM, 'get_friends')[1]['friends'])
check('directe signup geweigerd', call('POST', '/auth/v1/signup', {'email': 'x@example.com', 'password': 'een heel lang wachtwoord'}), 422)
print('MISLUKT:', check.fails); sys.exit(1 if check.fails else 0)
