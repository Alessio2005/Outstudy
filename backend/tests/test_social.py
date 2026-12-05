import uuid
from datetime import date, timedelta

from .conftest import auth, befriend, register


def stats(client, t, days=None, total=None, xp=None, streak=None, tz="Europe/Amsterdam"):
    body = {"timeZone": tz, "days": days, "totalFocusMinutes": total, "xp": xp, "streak": streak}
    return client.put("/v1/me/stats", json=body, headers=auth(t))


def share(client, t, **kw):
    r = client.patch("/v1/me", json={"sharing": kw}, headers=auth(t))
    assert r.status_code == 200, r.text
    return r.json()


def test_friend_request_accept_and_list(client):
    a, b = register(client, "anna"), register(client, "bram")
    r = client.post("/v1/friends/requests", json={"username": "bram"}, headers=auth(a))
    assert r.status_code == 201
    req = r.json()
    assert req["from"]["username"] == "anna" and req["to"]["username"] == "bram"
    assert set(req["from"]) == {"id", "username"}  # geen e-mail of andere PII
    lists = client.get("/v1/friends/requests", headers=auth(b)).json()
    assert [x["id"] for x in lists["incoming"]] == [req["id"]] and lists["outgoing"] == []
    dup = client.post("/v1/friends/requests", json={"username": "bram"}, headers=auth(a))
    assert dup.status_code == 409 and dup.json()["error"]["code"] == "request_exists"
    acc = client.post(f"/v1/friends/requests/{req['id']}/accept", headers=auth(b))
    assert acc.status_code == 200 and acc.json()["user"]["username"] == "anna"
    assert [f["user"]["username"] for f in client.get("/v1/friends", headers=auth(a)).json()["friends"]] == [
        "bram"
    ]
    again = client.post("/v1/friends/requests", json={"username": "bram"}, headers=auth(a))
    assert again.json()["error"]["code"] == "already_friends"


def test_mutual_request_becomes_friendship(client):
    a, b = register(client, "anna"), register(client, "bram")
    client.post("/v1/friends/requests", json={"username": "bram"}, headers=auth(a))
    r = client.post("/v1/friends/requests", json={"username": "anna"}, headers=auth(b))
    assert r.status_code == 200 and r.json()["user"]["username"] == "anna"


def test_no_idor_on_requests(client):
    a, b, c = register(client, "anna"), register(client, "bram"), register(client, "cas")
    req = client.post("/v1/friends/requests", json={"username": "bram"}, headers=auth(a)).json()
    # Derde partij kan het verzoek niet accepteren, weigeren of intrekken.
    for path, method in [
        (f"/v1/friends/requests/{req['id']}/accept", "post"),
        (f"/v1/friends/requests/{req['id']}/decline", "post"),
        (f"/v1/friends/requests/{req['id']}", "delete"),
    ]:
        assert getattr(client, method)(path, headers=auth(c)).status_code == 404
    # Verzender kan zijn eigen verzoek niet accepteren; ontvanger kan het niet "intrekken".
    assert client.post(f"/v1/friends/requests/{req['id']}/accept", headers=auth(a)).status_code == 404
    assert client.delete(f"/v1/friends/requests/{req['id']}", headers=auth(b)).status_code == 404
    assert client.delete(f"/v1/friends/requests/{req['id']}", headers=auth(a)).status_code == 204
    # Geen vriend verwijderen die geen vriend is.
    assert client.delete(f"/v1/friends/{b['user']['id']}", headers=auth(c)).status_code == 404


def test_decline_and_remove(client):
    a, b = register(client, "anna"), register(client, "bram")
    req = client.post("/v1/friends/requests", json={"username": "bram"}, headers=auth(a)).json()
    assert client.post(f"/v1/friends/requests/{req['id']}/decline", headers=auth(b)).status_code == 204
    assert client.get("/v1/friends/requests", headers=auth(a)).json()["outgoing"] == []
    befriend(client, a, b)
    assert client.delete(f"/v1/friends/{a['user']['id']}", headers=auth(b)).status_code == 204
    assert client.get("/v1/friends", headers=auth(a)).json()["friends"] == []


def test_lookup_exact_only_and_unknown_is_404(client):
    a = register(client, "anna")
    register(client, "bram_b")
    assert (
        client.get("/v1/users/lookup", params={"username": "bram_b"}, headers=auth(a)).json()["username"]
        == "bram_b"
    )
    assert client.get("/v1/users/lookup", params={"username": "bra"}, headers=auth(a)).status_code == 404
    assert client.get("/v1/users/lookup", params={"username": "anna"}, headers=auth(a)).status_code == 404


def test_block_hides_everything_and_looks_like_unknown(client):
    a, b = register(client, "anna"), register(client, "bram")
    befriend(client, a, b)
    client.post("/v1/friends/requests", json={"username": "anna"}, headers=auth(b))
    assert client.post("/v1/blocks", json={"userId": b["user"]["id"]}, headers=auth(a)).status_code == 204
    assert client.get("/v1/friends", headers=auth(a)).json()["friends"] == []
    assert client.get("/v1/friends", headers=auth(b)).json()["friends"] == []
    # bram ziet geen verschil tussen "geblokkeerd" en "bestaat niet".
    blocked = client.post("/v1/friends/requests", json={"username": "anna"}, headers=auth(b))
    unknown = client.post("/v1/friends/requests", json={"username": "niemand"}, headers=auth(b))
    assert blocked.status_code == unknown.status_code == 404 and blocked.json() == unknown.json()
    assert client.get("/v1/users/lookup", params={"username": "anna"}, headers=auth(b)).status_code == 404
    assert [u["username"] for u in client.get("/v1/blocks", headers=auth(a)).json()["blocked"]] == ["bram"]
    assert client.delete(f"/v1/blocks/{b['user']['id']}", headers=auth(a)).status_code == 204
    assert client.post("/v1/friends/requests", json={"username": "anna"}, headers=auth(b)).status_code == 201


def test_invite_code(client):
    a, b, c = register(client, "anna"), register(client, "bram"), register(client, "cas")
    inv = client.post("/v1/me/invite", headers=auth(a)).json()
    assert len(inv["code"]) == 9 and inv["code"][4] == "-" and inv["url"].startswith("https://api.test/i/")
    r = client.post("/v1/friends/requests", json={"inviteCode": inv["code"].lower()}, headers=auth(b))
    assert r.status_code == 200 and r.json()["user"]["username"] == "anna"
    assert (
        client.post("/v1/friends/requests", json={"inviteCode": inv["code"]}, headers=auth(a)).status_code
        == 404
    )  # eigen code
    # Nieuwe code maakt de oude ongeldig.
    client.post("/v1/me/invite", headers=auth(a))
    assert (
        client.post("/v1/friends/requests", json={"inviteCode": inv["code"]}, headers=auth(c)).status_code
        == 404
    )
    assert (
        client.post("/v1/friends/requests", json={"inviteCode": "ZZZZ-ZZZZ"}, headers=auth(c)).status_code
        == 404
    )
    assert (
        client.post(
            "/v1/friends/requests", json={"username": "x", "inviteCode": "ZZZZZZZZ"}, headers=auth(c)
        ).status_code
        == 400
    )
    page = client.get("/i/ABCD2345")
    assert page.status_code == 200 and "ABCD2345" in page.text


def test_report(client):
    a, b = register(client, "anna"), register(client, "bram")
    r = client.post(
        "/v1/reports",
        json={"userId": b["user"]["id"], "reason": "username", "details": "x" * 500},
        headers=auth(a),
    )
    assert r.status_code == 202
    assert (
        client.post(
            "/v1/reports", json={"userId": b["user"]["id"], "reason": "spam"}, headers=auth(a)
        ).status_code
        == 400
    )
    assert (
        client.post(
            "/v1/reports", json={"userId": str(uuid.uuid4()), "reason": "other"}, headers=auth(a)
        ).status_code
        == 404
    )
    assert (
        client.post(
            "/v1/reports",
            json={"userId": b["user"]["id"], "reason": "other", "details": "x" * 501},
            headers=auth(a),
        ).status_code
        == 400
    )


def test_stats_only_stored_when_shared(client):
    a = register(client, "anna")
    today = date.today().isoformat()
    assert (
        stats(client, a, days=[{"date": today, "focusMinutes": 50}], total=50, xp=10, streak=2).status_code
        == 204
    )
    exp = client.get("/v1/me/export", headers=auth(a)).json()["stats"]
    assert exp == {
        "totalFocusMinutes": None,
        "xp": None,
        "streak": None,
        "updatedAt": exp["updatedAt"],
        "days": [],
    }
    share(client, a, focusMinutes=True, streak=True)
    stats(client, a, days=[{"date": today, "focusMinutes": 50}], total=500, xp=10, streak=2)
    exp = client.get("/v1/me/export", headers=auth(a)).json()["stats"]
    assert exp["totalFocusMinutes"] == 500 and exp["streak"] == 2 and exp["xp"] is None
    assert exp["days"] == [{"date": today, "focusMinutes": 50}]
    # Uitzetten wist de cijfers echt.
    share(client, a, focusMinutes=False)
    exp = client.get("/v1/me/export", headers=auth(a)).json()["stats"]
    assert exp["totalFocusMinutes"] is None and exp["days"] == [] and exp["streak"] == 2


def test_stats_validation(client):
    a = register(client, "anna")
    share(client, a, focusMinutes=True)
    today = date.today()
    cases = [
        {"days": [{"date": (today + timedelta(days=3)).isoformat(), "focusMinutes": 5}]},
        {"days": [{"date": (today - timedelta(days=100)).isoformat(), "focusMinutes": 5}]},
        {"days": [{"date": today.isoformat(), "focusMinutes": 1441}]},
        {
            "days": [
                {"date": today.isoformat(), "focusMinutes": 5},
                {"date": today.isoformat(), "focusMinutes": 6},
            ]
        },
        {"days": [{"date": today.isoformat(), "focusMinutes": 100}], "total": 50},
        {"tz": "Mars/Olympus"},
        {"streak": -1},
    ]
    for c in cases:
        r = stats(client, a, **c)
        assert r.status_code == 400, c


def test_leaderboard_friends_only_and_sharing(client):
    a, b, c, stranger = (register(client, n) for n in ("anna", "bram", "cas", "vreemd"))
    befriend(client, a, b)
    befriend(client, a, c)
    today = date.today().isoformat()
    for t, mins, xp in ((a, 100, 5), (b, 300, 50), (c, 100, 7), (stranger, 999, 999)):
        share(client, t, focusMinutes=True, xp=(t is not c))
        stats(client, t, days=[{"date": today, "focusMinutes": mins}], total=mins * 10, xp=xp)
    lb = client.get("/v1/leaderboard", params={"period": "week"}, headers=auth(a)).json()
    assert [(e["rank"], e["user"]["username"], e["value"], e["isMe"]) for e in lb["entries"]] == [
        (1, "bram", 300, False),
        (2, "anna", 100, True),
        (2, "cas", 100, False),
    ]
    assert lb["startsOn"] <= today
    lb_all = client.get("/v1/leaderboard", params={"period": "all"}, headers=auth(a)).json()
    assert lb_all["startsOn"] is None and lb_all["entries"][0]["value"] == 3000
    xp = client.get("/v1/leaderboard", params={"metric": "xp"}, headers=auth(a)).json()
    assert [e["user"]["username"] for e in xp["entries"]] == ["bram", "anna"]  # cas deelt geen XP
    # Vreemde ziet alleen zichzelf.
    own = client.get("/v1/leaderboard", headers=auth(stranger)).json()
    assert [e["user"]["username"] for e in own["entries"]] == ["vreemd"]
    assert client.get("/v1/leaderboard", params={"metric": "secret"}, headers=auth(a)).status_code == 400


def test_leaderboard_excludes_blocked(client):
    a, b = register(client, "anna"), register(client, "bram")
    befriend(client, a, b)
    share(client, b, streak=True)
    stats(client, b, streak=4)
    assert (
        len(client.get("/v1/leaderboard", params={"metric": "streak"}, headers=auth(a)).json()["entries"])
        == 1
    )
    client.post("/v1/blocks", json={"userId": a["user"]["id"]}, headers=auth(b))
    assert client.get("/v1/leaderboard", params={"metric": "streak"}, headers=auth(a)).json()["entries"] == []


def test_friend_request_rate_limit(client):
    a = register(client, "anna")
    codes = [
        client.post("/v1/friends/requests", json={"username": f"x{i:03d}"}, headers=auth(a)).status_code
        for i in range(31)
    ]
    assert codes[-1] == 429 and set(codes[:-1]) == {404}
