from types import SimpleNamespace

import pytest
from fastapi.testclient import TestClient

import app.api.routes.redeem as redeem_route
from app.api.deps import UserIdentity, require_user
from app.main import app
from app.services.supabase_rest import SupabaseUnavailable

client = TestClient(app)


@pytest.fixture
def logged_in():
    app.dependency_overrides[require_user] = lambda: UserIdentity(id="u1", email="a@b.c")
    yield
    app.dependency_overrides.clear()


def _stub(monkeypatch, result):
    async def fake(code, user_id):
        return result

    monkeypatch.setattr(redeem_route, "redeem_service", SimpleNamespace(redeem=fake))


def test_redeem_success(logged_in, monkeypatch):
    _stub(monkeypatch, {"ok": True, "plan": "pro", "days": 90, "expires_at": "2026-03-31T00:00:00+00:00"})

    resp = client.post("/api/v1/redeem", json={"code": "SM-AAAA-1111"})
    assert resp.status_code == 200
    assert resp.json() == {
        "plan": "pro",
        "days": 90,
        "expires_at": "2026-03-31T00:00:00+00:00",
    }


def test_redeem_not_found_returns_404(logged_in, monkeypatch):
    _stub(monkeypatch, {"ok": False, "reason": "not_found"})

    resp = client.post("/api/v1/redeem", json={"code": "SM-NOPE-0000"})
    assert resp.status_code == 404
    assert resp.json()["detail"]["code"] == "redeem_not_found"


def test_redeem_used_returns_409(logged_in, monkeypatch):
    _stub(monkeypatch, {"ok": False, "reason": "used"})

    resp = client.post("/api/v1/redeem", json={"code": "SM-AAAA-1111"})
    assert resp.status_code == 409
    assert resp.json()["detail"]["code"] == "redeem_used"


def test_redeem_revoked_returns_410(logged_in, monkeypatch):
    _stub(monkeypatch, {"ok": False, "reason": "revoked"})

    resp = client.post("/api/v1/redeem", json={"code": "SM-AAAA-1111"})
    assert resp.status_code == 410
    assert resp.json()["detail"]["code"] == "redeem_revoked"


def test_redeem_unknown_reason_returns_400(logged_in, monkeypatch):
    _stub(monkeypatch, {"ok": False, "reason": "unknown"})

    resp = client.post("/api/v1/redeem", json={"code": "SM-AAAA-1111"})
    assert resp.status_code == 400
    assert resp.json()["detail"]["code"] == "redeem_failed"


def test_redeem_supabase_down_returns_503(logged_in, monkeypatch):
    async def boom(code, user_id):
        raise SupabaseUnavailable("down")

    monkeypatch.setattr(redeem_route, "redeem_service", SimpleNamespace(redeem=boom))

    resp = client.post("/api/v1/redeem", json={"code": "SM-AAAA-1111"})
    assert resp.status_code == 503
    assert resp.json()["detail"]["code"] == "supabase_unavailable"


def test_redeem_requires_login():
    resp = client.post("/api/v1/redeem", json={"code": "SM-AAAA-1111"})
    assert resp.status_code == 401
    assert resp.json()["detail"]["code"] == "unauthorized"


def test_redeem_rejects_too_short_code(logged_in):
    resp = client.post("/api/v1/redeem", json={"code": "ab"})
    assert resp.status_code == 422
