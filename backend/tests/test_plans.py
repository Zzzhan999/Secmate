from app.services.plans import PLAN_LIMITS, PRICING_PLANS


def test_plan_limits():
    assert PLAN_LIMITS == {"free": 5, "pro": 50}


def test_pricing_has_four_plans():
    assert len(PRICING_PLANS) == 4
    ids = [p["id"] for p in PRICING_PLANS]
    assert ids == ["free", "pro_monthly", "pro_yearly", "pro_student"]


def test_only_free_is_current_plan():
    free = next(p for p in PRICING_PLANS if p["id"] == "free")
    assert free["coming_soon"] is False
    assert free["cta_text"] == "当前方案"


def test_pro_plans_open_via_redeem_code():
    """阶段4 后半：付费档不再挂"即将上线"，统一走兑换码开通。"""
    for plan in PRICING_PLANS:
        if plan["id"] == "free":
            continue
        assert plan["coming_soon"] is False
        assert plan["cta_text"] == "用兑换码开通"


def test_pro_monthly_features_state_current_limit():
    monthly = next(p for p in PRICING_PLANS if p["id"] == "pro_monthly")
    assert f"每日 {PLAN_LIMITS['pro']} 次分析上限" in monthly["features"]
