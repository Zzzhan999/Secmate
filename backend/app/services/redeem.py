"""兑换码核销：走 Supabase RPC redeem_code，单事务内完成校验与续期。

返回结构（由 RPC 决定）：
    {"ok": True, "plan": "pro", "days": 90, "expires_at": "...", "code_id": "..."}
    {"ok": False, "reason": "not_found" | "used" | "revoked" | "no_user"}
"""

from app.services.supabase_rest import rpc


async def redeem(code: str, user_id: str, http_client=None) -> dict:
    """核销兑换码。Supabase 不可用时抛 SupabaseUnavailable，由路由转 503。"""
    raw = await rpc(
        "redeem_code",
        {"p_code": code, "p_user_id": user_id},
        http_client=http_client,
    )
    if isinstance(raw, dict):
        return raw
    # 兜底：函数被误建成 returns table 时会是行数组
    if isinstance(raw, list) and raw and isinstance(raw[0], dict):
        return raw[0]
    return {"ok": False, "reason": "unknown"}
