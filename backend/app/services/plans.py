"""套餐配置：配额上限与定价页数据（/api/v1/plans 单一数据源）。

Pro 每日上限按单次分析约 1~3 分钱的成本定：50 次/天足以覆盖 99% 的学习场景，
又能把重度刷量的成本压到订阅价以内。真要放开，改这里的数字即可（改完无需前端发版）。
"""

PLAN_LIMITS = {"free": 5, "pro": 50}

PRICING_PLANS = [
    {
        "id": "free",
        "name": "Free",
        "price": 0,
        "price_unit": "永久免费",
        "description": "入门学习，无需注册",
        "features": ["每日 5 次完整分析", "六类输入自动识别", "流式 Markdown + 代码高亮", "匿名使用"],
        "highlighted": False,
        "cta_text": "当前方案",
        "coming_soon": False,
    },
    {
        "id": "pro_monthly",
        "name": "Pro 月付",
        "price": 19,
        "price_unit": "元/月",
        "description": "备考冲刺、高频练习",
        "features": ["每日 50 次分析上限", "完整分析历史记录", "更强模型优先队列", "学习笔记整理（阶段5）"],
        "highlighted": True,
        "cta_text": "用兑换码开通",
        "coming_soon": False,
    },
    {
        "id": "pro_yearly",
        "name": "Pro 年付",
        "price": 168,
        "price_unit": "元/年（省 60 元）",
        "description": "长期学习最划算",
        "features": ["含 Pro 月付全部权益", "年付优惠价", "多张兑换码可叠加续期"],
        "highlighted": False,
        "cta_text": "用兑换码开通",
        "coming_soon": False,
    },
    {
        "id": "pro_student",
        "name": "学生 Pro",
        "price": 9.9,
        "price_unit": "元/月",
        "description": "在校学生专属",
        "features": ["含 Pro 月付全部权益", "edu 邮箱验证（后续开放）"],
        "highlighted": False,
        "cta_text": "用兑换码开通",
        "coming_soon": False,
    },
]
