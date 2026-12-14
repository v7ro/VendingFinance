"""Тесты API backend: pytest backend/test_backend.py"""
import re
import sqlite3
from datetime import datetime, timezone

import pytest
from fastapi.testclient import TestClient


@pytest.fixture()
def client(tmp_path, monkeypatch):
    monkeypatch.setenv("DB_PATH", str(tmp_path / "test.db"))
    import main

    with TestClient(main.app) as c:
        c.db_file = str(tmp_path / "test.db")
        yield c


def register(client, name="owner-test"):
    r = client.post("/auth/register",
                    json={"username": name, "password": "password123"})
    assert r.status_code == 200, r.text
    return r.json()


def auth(tokens):
    return {"Authorization": f"Bearer {tokens['access_token']}"}


def connect_bank(client, tokens):
    r = client.post("/bank/oauth/start", headers=auth(tokens))
    assert r.status_code == 200
    state = re.search(r"state=([^&]+)", r.json()["url"]).group(1)
    page = client.get("/mock-bank/oauth/authorize", params={"state": state})
    assert page.status_code == 200 and "Разрешить доступ" in page.text
    cb = client.get("/bank/oauth/callback",
                    params={"state": state, "code": "MOCKCODE"})
    assert cb.status_code == 200


def test_health(client):
    assert client.get("/health").json() == {"status": "ok"}


def test_register_and_duplicate(client):
    register(client)
    r = client.post("/auth/register",
                    json={"username": "owner-test", "password": "password123"})
    assert r.status_code == 409


def test_login_ok_and_wrong_password(client):
    register(client)
    ok = client.post("/auth/login",
                     json={"username": "owner-test", "password": "password123"})
    assert ok.status_code == 200 and "access_token" in ok.json()
    bad = client.post("/auth/login",
                      json={"username": "owner-test", "password": "wrong-pass"})
    assert bad.status_code == 401


def test_protected_requires_token(client):
    assert client.get("/bank/status").status_code == 401
    r = client.get("/bank/status", headers={"Authorization": "Bearer garbage"})
    assert r.status_code == 401


def test_refresh_rotates_token(client):
    tokens = register(client)
    r = client.post("/auth/refresh",
                    json={"refresh_token": tokens["refresh_token"]})
    assert r.status_code == 200
    again = client.post("/auth/refresh",
                        json={"refresh_token": tokens["refresh_token"]})
    assert again.status_code == 401  # старый refresh больше не действует


def test_sync_requires_connected_bank(client):
    tokens = register(client)
    r = client.post("/sync", json={"mappings": []}, headers=auth(tokens))
    assert r.status_code == 409


def test_bank_connect_status_and_disconnect(client):
    tokens = register(client)
    assert client.get("/bank/status", headers=auth(tokens)).json() == {"connected": False}
    connect_bank(client, tokens)
    assert client.get("/bank/status", headers=auth(tokens)).json() == {"connected": True}
    assert client.delete("/bank/account", headers=auth(tokens)).status_code == 200
    assert client.get("/bank/status", headers=auth(tokens)).json() == {"connected": False}


def test_oauth_rejects_bad_code_and_state(client):
    tokens = register(client)
    r = client.post("/bank/oauth/start", headers=auth(tokens))
    state = re.search(r"state=([^&]+)", r.json()["url"]).group(1)
    bad = client.get("/bank/oauth/callback", params={"state": state, "code": "NOPE"})
    assert bad.status_code == 400
    unknown = client.get("/bank/oauth/callback",
                         params={"state": "unknown", "code": "MOCKCODE"})
    assert unknown.status_code == 400


def test_sync_maps_terminals_to_machines(client):
    tokens = register(client)
    connect_bank(client, tokens)
    r = client.post("/sync", headers=auth(tokens), json={
        "mappings": [{"terminal_id": "T-1001", "machine_id": 7}]})
    assert r.status_code == 200
    txs = r.json()["transactions"]
    assert len(txs) > 0
    for t in txs:
        if t["terminal_id"] == "T-1001":
            assert t["machine_id"] == 7
        else:
            assert t["machine_id"] is None
    assert {t["terminal_id"] for t in txs} == {"T-1001", "T-1002", "T-1003"}


def test_sync_is_idempotent(client):
    tokens = register(client)
    connect_bank(client, tokens)
    first = client.post("/sync", headers=auth(tokens), json={"mappings": []}).json()
    second = client.post("/sync", headers=auth(tokens), json={"mappings": []}).json()
    ids1 = [t["external_id"] for t in first["transactions"]]
    ids2 = [t["external_id"] for t in second["transactions"]]
    assert len(ids1) == len(set(ids1))          # нет дублей внутри ответа
    assert sorted(ids1) == sorted(ids2)         # повторный вызов ничего не добавил

    with sqlite3.connect(client.db_file) as conn:
        total = conn.execute("SELECT COUNT(*) FROM bank_transactions").fetchone()[0]
    assert total == len(ids1)


def test_bank_tokens_are_stored_encrypted(client):
    tokens = register(client)
    connect_bank(client, tokens)
    with sqlite3.connect(client.db_file) as conn:
        access, refresh = conn.execute(
            "SELECT access_token_encrypted, refresh_token_encrypted FROM bank_accounts"
        ).fetchone()
    assert "mock-access" not in access
    assert "mock-refresh" not in refresh


def test_amounts_are_integer_kopecks(client):
    tokens = register(client)
    connect_bank(client, tokens)
    txs = client.post("/sync", headers=auth(tokens),
                      json={"mappings": []}).json()["transactions"]
    assert all(isinstance(t["amount"], int) for t in txs)


def test_mock_bank_is_deterministic():
    import main

    now = datetime(2026, 12, 14, 12, 0, tzinfo=timezone.utc)
    a = main.MockBank().transactions("mock-access-x", now)
    b = main.MockBank().transactions("mock-access-y", now)
    assert a == b
    assert all(datetime.fromisoformat(t["operation_date"]) <= now for t in a)
