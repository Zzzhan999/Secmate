# 贡献指南

先谢谢愿意花时间的人。为了让 PR 能被顺利合并，请先看完这一页。

## 提 PR 之前

1. **先开 Issue**。哪怕是改一行文案，也先说清楚"为什么要改"。方向没对齐的 PR 大概率会被关掉，不是不礼貌，是避免双方白做。
2. **一个 PR 只做一件事**。修 bug 和加功能混在一起，review 会变得很难受。
3. 大改动（新增路由、改数据库 schema、引入新依赖）先在 Issue 里给出方案，确认后再动手。

## 本地开发

```bash
# 后端
cd backend
python -m venv .venv
source .venv/Scripts/activate      # Windows；macOS/Linux 用 source .venv/bin/activate
pip install -r requirements-dev.txt

# 前端
cd frontend
npm install
```

## 提交前必须跑的检查

```bash
cd backend && pytest -q
cd frontend && npm run test && npm run lint
```

PR 打回来最常见的原因就是"测试没过"或"没跑 lint"。

## 代码约定

- **后端**：路由只做参数校验与状态码映射，业务逻辑放 `app/services/`；任何 Supabase 调用失败都统一转 `SupabaseUnavailable`，由路由层转 503，不允许把上游异常原样抛给前端。
- **新增 Supabase 表**：必须在 `database/schema.sql`（新库）和 `database/migrations/`（已有库）同时提供，迁移文件要幂等，可重复执行。
- **配额 / 权限相关**：只走 RPC 原子操作，不允许"先查再写"。
- **前端**：所有后端请求走 `/api/*` 代理，浏览器不直连后端；错误统一转成 `ApiError(code, message)`。
- **测试**：修 bug 要带回归测试；新接口至少覆盖成功、参数错误、未登录、上游不可用四条路径。

## 不要提交的东西

- 真实目标的扫描结果、抓包原文、他人隐私数据、未授权的样本或载荷
- `.env`、密钥、Supabase service_role key
- `node_modules/`、`.venv/`、`.next/`

## 提交信息

用一句话说清做了什么，可参考 `feat: 兑换码核销接口`、`fix: 配额并发超发`、`docs: 补全部署说明`。

## 免责

贡献内容同样受项目定位约束：**仅用于授权环境的学习与防御**。涉及攻击载荷生成、未授权利用的功能不会被合并。
