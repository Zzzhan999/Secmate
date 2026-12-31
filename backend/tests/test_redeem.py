import asyncio

import httpx
import pytest
from pydantic import ValidationError

from app.core.config import get_settings
from app.schemas.redeem import RedeemRequest
from app.services.redeem import redeem


def _client(monkeypatch, body):
    """返回 (client, urls)。body: dict 或 "empty"（空响应体，模拟 RPC 无返回）。"""
    monkeypatch.setenv("SUPABASE_URL", "https://xyzcompany.supabase.co")
    monkeypatch.setenv("SUPABASE_SERVICE_ROLE_KEY", "svc-key")
    get_settings.cache_clear()
    urls: list[str] = []

    def handler(request: httpx.Request) -> httpx.Response:
        urls.append(str(request.url))
        if body == "empty":
            return httpx.Response(200, content=b"")
        return httpx.Response(200, json=body)

    return httpx.AsyncClient(transport=httpx.MockTransport(handler)), urls


def test_redeem_success(monkeypatch):
    client, urls = _client(
        monkeypatch,
        {"ok": True, "plan": "pro", "days": 90, "expires_at": "2026-03-31T00:00:00+00:00"},
    )
    result = asyncio.run(redeem("SM-AAAA-1111", "u1", http_client=client))
    assert result["ok"] is True
    assert result["days"] == 90
    assert "/rpc/redeem_code" in urls[0]


def test_redeem_rejects_used_code(monkeypatch):
    client, _ = _client(monkeypatch, {"ok": False, "reason": "used"})
    result = asyncio.run(redeem("SM-AAAA-1111", "u1", http_client=client))
    assert result == {"ok": False, "reason": "used"}


def test_redeem_empty_body_falls_back_to_failure(monkeypatch):
    client, _ = _client(monkeypatch, "empty")
    result = asyncio.run(redeem("SM-AAAA-1111", "u1", http_client=client))
    assert result == {"ok": False, "reason": "unknown"}


def test_redeem_row_array_body_is_unwrapped(monkeypatch):
    client, _ = _client(monkeypatch, [{"ok": True, "plan": "pro", "days": 30}])
    result = asyncio.run(redeem("SM-AAAA-1111", "u1", http_client=client))
    assert result["ok"] is True
    assert result["days"] == 30


def test_request_normalizes_whitespace_and_case():
    req = RedeemRequest(code="  sm-abcd-1234  ")
    assert req.code == "SM-ABCD-1234"


def test_request_rejects_too_short_code():
    with pytest.raises(ValidationError):
        RedeemRequest(code="ab")


def test_request_rejects_blank_code():
    with pytest.raises(ValidationError):
        RedeemRequest(code="    ")
