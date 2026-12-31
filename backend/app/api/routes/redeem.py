from fastapi import APIRouter, Depends, HTTPException

from app.api.deps import UserIdentity, require_user
from app.schemas.redeem import RedeemRequest
from app.services import redeem as redeem_service
from app.services.supabase_rest import SupabaseUnavailable

router = APIRouter(tags=["redeem"])

# reason → (HTTP 状态码, 业务错误码, 用户可读文案)
_ERRORS: dict[str, tuple[int, str, str]] = {
    "not_found": (404, "redeem_not_found", "兑换码不存在，请检查是否输错。"),
    "used": (409, "redeem_used", "这个兑换码已经被使用过了。"),
    "revoked": (410, "redeem_revoked", "这个兑换码已作废，请联系卖家换一个。"),
    "no_user": (400, "redeem_no_profile", "账号状态异常，请重新登录后再试。"),
}


@router.post("/redeem")
async def redeem_code(payload: RedeemRequest, user: UserIdentity = Depends(require_user)):
    """核销兑换码并开通/续期 Pro。同一张码只能成功一次，续期而非覆盖。"""
    try:
        result = await redeem_service.redeem(payload.code, user.id)
    except SupabaseUnavailable as exc:
        raise HTTPException(
            status_code=503,
            detail={"code": "supabase_unavailable", "message": "兑换服务暂时不可用，请稍后重试。"},
        ) from exc

    if not result.get("ok"):
        reason = str(result.get("reason") or "unknown")
        status_code, code, message = _ERRORS.get(
            reason,
            (400, "redeem_failed", "兑换失败，请稍后重试或联系卖家。"),
        )
        raise HTTPException(status_code=status_code, detail={"code": code, "message": message})

    return {
        "plan": result.get("plan", "pro"),
        "days": result.get("days"),
        "expires_at": result.get("expires_at"),
    }
