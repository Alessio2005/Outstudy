# Securitytest fase 2 tegen de lokale Supabase-stack (echte Auth, REST en Edge Functions).
# Test tokenrotatie, wachtwoord wijzigen, account verwijderen en foutmeldingen. Nooit tegen productie draaien:
# het script weigert elke API-URL die niet lokaal is.
#
#   supabase start && supabase db reset && supabase functions serve &
#   python3 supabase/tests/security_e2e.py
import json, subprocess, sys, time, urllib.request, urllib.error, uuid

env = dict(l.split('=', 1) for l in subprocess.run(['supabase', 'status', '-o', 'env'], capture_output=True,
                                                    text=True).stdout.split('\n') if '=' in l)
API = env['API_URL'].strip('"')
ANON = (env.get('PUBLISHABLE_KEY') or env['ANON_KEY']).strip('"')
SERVICE = (env.get('SECRET_KEY') or env['SERVICE_ROLE_KEY']).strip('"')
if not (API.startswith('http://127.0.0.1') or API.startswith('http://localhost')):
    sys.exit('Weiger: dit script draait alleen tegen de lokale stack, niet tegen ' + API)

fails = 0


def call(method, path, body=None, tok=None, key=ANON):
    h = {'apikey': key, 'Content-Type': 'application/json'}
    if tok:
        h['Authorization'] = 'Bearer ' + tok
    req = urllib.request.Request(API + path, method=method, headers=h,
                                 data=None if body is None else json.dumps(body).encode())
    try:
        with urllib.request.urlopen(req) as r:
            t = r.read().decode()
            return r.status, (json.loads(t) if t else None)
    except urllib.error.HTTPError as e:
        t = e.read().decode()
        try:
            return e.code, (json.loads(t) if t else None)
        except ValueError:
            return e.code, t


def check(label, ok, detail=''):
    global fails
    print(('OK  ' if ok else 'FOUT'), label, '' if ok else str(detail)[:200])
    if not ok:
        fails += 1


def rpc(tok, fn, body=None):
    return call('POST', '/rest/v1/rpc/' + fn, body or {}, tok)


def password_login(username, pw):
    _, email = rpc(None, 'resolve_login', {'p_username': username})
    return call('POST', '/auth/v1/token?grant_type=password', {'email': email, 'password': pw})


def refresh(rt):
    return call('POST', '/auth/v1/token?grant_type=refresh_token', {'refresh_token': rt})


PW = 'lange zin met paard 42'
PW2 = 'nog een veel langere zin 77'
suffix = uuid.uuid4().hex[:6]
u1, u2 = 'sec_eva_' + suffix, 'sec_tim_' + suffix
for u in (u1, u2):
    s, d = call('POST', '/functions/v1/register',
                {'username': u, 'password': PW, 'isAtLeast16': True, 'acceptedPrivacyVersion': '2026-12'})
    check(f'registreren {u}', s == 201, (s, d))

# --- Publieke signup staat dicht -------------------------------------------------------------
s, d = call('POST', '/auth/v1/signup', {'email': f'x{suffix}@example.com', 'password': PW})
check('directe /auth/v1/signup wordt geweigerd', s >= 400, (s, d))

# --- Tokenrotatie ----------------------------------------------------------------------------
s, d = password_login(u1, PW)
check('inloggen', s == 200, (s, d))
rt1 = d['refresh_token']
s, d = refresh(rt1)
check('refresh geeft een nieuw refresh token', s == 200 and d['refresh_token'] != rt1, (s, d))
rt2 = d['refresh_token']
s, d = refresh(rt1)
# Supabase Auth geeft bij het direct-vorige token bewust het al uitgegeven actieve token terug (antwoord kwijt
# geraakt bij een slechte verbinding). Dat is geen nieuw token, dus geen extra sessie.
check('direct-vorige token geeft hetzelfde actieve token terug (geen nieuwe tak)',
      s == 200 and d['refresh_token'] == rt2, (s, d))
s, d = refresh(rt2)
check('tweede refresh', s == 200, (s, d))
rt3 = d['refresh_token']
time.sleep(12)  # na refresh_token_reuse_interval (10 s)
s, d = refresh(rt1)
check('ouder (al vervangen) token hergebruiken na de reuse-interval: geweigerd', s >= 400, (s, d))
# Intrekken zet updated_at op nu; binnen de reuse-interval van 10 s accepteert Auth een ingetrokken token nog.
time.sleep(12)
s, d = refresh(rt3)
check('hergebruik trekt de hele tokenfamilie in (ook het nieuwste token)', s >= 400, (s, d))

# --- Wachtwoord wijzigen -------------------------------------------------------------------
s, d = password_login(u1, PW)
at, rt = d['access_token'], d['refresh_token']
s, d = call('POST', '/functions/v1/change-password', {'currentPassword': 'fout fout fout 1', 'newPassword': PW2}, at)
check('wachtwoord wijzigen met fout huidig wachtwoord: 401', s == 401, (s, d))
s, d = call('POST', '/functions/v1/change-password', {'currentPassword': PW, 'newPassword': '123456789012'}, at)
check('zwak nieuw wachtwoord: 400', s == 400, (s, d))
s, d = call('POST', '/functions/v1/change-password', {'currentPassword': PW, 'newPassword': PW2}, at)
check('wachtwoord wijzigen: 200', s == 200, (s, d))
s, d = refresh(rt)
check('na wachtwoordwijziging werkt het oude refresh token niet meer', s >= 400, (s, d))
check('oud wachtwoord werkt niet meer', password_login(u1, PW)[0] >= 400)
s, d = password_login(u1, PW2)
check('nieuw wachtwoord werkt', s == 200, (s, d))
at = d['access_token']

# --- Wachtwoord vergeten --------------------------------------------------------------------
s, d = call('POST', '/auth/v1/recover', {'email': f'{uuid.uuid4()}@users.focusblok.invalid'})
check('/auth/v1/recover verstuurt niets naar .invalid-adressen (geen 5xx)', s < 500, (s, d))

# --- Account verwijderen --------------------------------------------------------------------
s, d = password_login(u2, PW)
at_tim, rt_tim = d['access_token'], d['refresh_token']
tim_id = rpc(at_tim, 'get_me')[1]['id']
rpc(at_tim, 'send_friend_request', {'p_username': u1})
rpc(at_tim, 'create_invite')
s, d = call('POST', '/functions/v1/delete-account', {'password': 'fout fout fout 1'}, at_tim)
check('verwijderen met fout wachtwoord: 401', s == 401, (s, d))
s, d = call('POST', '/functions/v1/delete-account', {}, at)
check('verwijderen zonder wachtwoord: 401', s == 401, (s, d))
s, d = call('POST', '/functions/v1/delete-account', {'password': PW}, None)
check('verwijderen zonder token: 401', s == 401, (s, d))
s, d = call('POST', '/functions/v1/delete-account', {'password': PW}, at_tim)
check('account verwijderen: 204', s == 204, (s, d))
check('inloggen na verwijderen: geweigerd', password_login(u2, PW)[0] >= 400)
check('refresh na verwijderen: geweigerd', refresh(rt_tim)[0] >= 400)
s, d = call('GET', f'/auth/v1/admin/users/{tim_id}', tok=SERVICE, key=SERVICE)
check('gebruiker is weg uit auth.users', s == 404, (s, d))
for table, col in [('profiles', 'id'), ('account_settings', 'user_id'), ('user_stats', 'user_id'),
                   ('friend_requests', 'from_user'), ('blocks', 'blocker')]:
    s, d = call('GET', f'/rest/v1/{table}?{col}=eq.{tim_id}&select=*', tok=SERVICE, key=SERVICE)
    check(f'{table} bevat niets meer van het verwijderde account', s == 200 and d == [], (s, d))
s, d = rpc(at_tim, 'get_leaderboard')
check('oud access token kan na verwijderen niets meer opvragen', s >= 400, (s, d))
s, d = rpc(at, 'get_friend_requests')
check('openstaand verzoek van verwijderd account is weg bij de ontvanger', s == 200 and d['incoming'] == [], (s, d))

# --- Foutmeldingen lekken niets ---------------------------------------------------------------
s, d = rpc(at, 'accept_friend_request', {'p_request_id': 'geen-uuid'})
check('ongeldige invoer geeft 4xx', 400 <= s < 500, (s, d))
s, d = call('POST', '/functions/v1/register', 'geen json')
check('register met kapotte body: 400 zonder stacktrace', s == 400 and 'stack' not in json.dumps(d), (s, d))
s, d = call('POST', '/functions/v1/change-password', {'currentPassword': PW2, 'newPassword': PW}, 'nep.token.hier')
check('change-password met nep-token: 401', s == 401, (s, d))

print(f'\n{fails} fout(en)')
sys.exit(1 if fails else 0)
