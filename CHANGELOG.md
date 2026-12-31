# Changelog

本项目遵循 [语义化版本](https://semver.org/lang/zh-CN/)。日期为发布日。

## [v0.5.0] — 2026-12-31

### 新增

- **本地分发包**：让拿到源码的人在自己电脑上 5 分钟跑起来
  - `INSTALL.md`：三种模式（极简 / 带 Supabase 的完整版 / Ollama 全离线）+ 常见报错
  - `scripts/local-setup.ps1` / `.sh`：建虚拟环境、装依赖、生成配置模板，缺 Node / Python 时给出人话提示
  - `scripts/local-start.ps1` / `.sh`：同时拉起前后端，**端口被占用自动顺延**并同步 `BACKEND_API_URL`，关窗即停
  - `scripts/package.ps1`：打干净 zip（排除 `node_modules` / `.venv` / `.next` / `.git` / `.env`），并扫描密钥，命中即中止打包

### 修复

- **未填 AI Key 时报错不可读**：`.env` 占位符含中文会让 HTTP 头编码失败，被上层包成"未知异常"。现在提前检测非 ASCII 密钥并返回可读提示
- `.env.example` 的 `AI_API_KEY` 占位符改为空值，附带申请说明

## [v0.4.0] — 2026-12-31

### 新增

- **兑换码开通 Pro**：`redeem_codes` 表 + `redeem_code()` RPC + `POST /api/v1/redeem` + 定价页兑换表单
  - 单事务内完成「行锁 → 标记已用 → 续期订阅 → 升级档案」，同一张码只能成功核销一次
  - 续期而非覆盖：已有有效期未过期时，新天数在原到期时间上叠加
  - 兑换码表不开任何 RLS policy，前端无法枚举"码是否存在"，只能由服务端核销
  - `database/migrations/2026-12-31_redeem_codes.sql` 幂等，可对已有库直接执行
- **定价页兑换区块**（`/pricing#redeem`）：未登录给出登录提示，成功后刷新配额徽章
- **用户菜单**新增「兑换码」入口
- **API 文档**：README 补全接口一览

### 变更

- **Pro 每日上限 200 → 50**（`app/services/plans.py` 的 `PLAN_LIMITS`）
  - 单次分析成本约 1~3 分钱，200 次/天被打满时月成本会超过订阅价；50 次/天覆盖绝大多数学习场景
  - Free 仍为 5 次/天
- **付费档不再挂"即将上线"**：Pro 月付 / 年付 / 学生 Pro 的 CTA 统一改为「用兑换码开通」，`coming_soon` 全部置为 `false`
- `app_version` 0.1.0 → 0.4.0

### 修复

- 无（本版无缺陷修复）

### 文档

- 新增 `CONTRIBUTING.md`、`.github/ISSUE_TEMPLATE/*`、`.github/PULL_REQUEST_TEMPLATE.md`
- `database/README.md` 补充增量迁移说明

## [v0.3.0] — 2026-09-05

### 新增

- 阶段 4 商业化：邮箱注册登录（Supabase Auth + JWT 本地验签）、个人配额（RPC 原子扣减）、分析历史（列表 + 详情）、定价页四档方案（`GET /api/v1/plans`）
- 匿名分析保持可用：IP 限流兜底，Supabase 未配置时全链路降级

## [v0.2.0] — 2026-09-05

### 新增

- 阶段 3 MVP：首页、分析页、`POST /api/v1/analysis`（SSE 流式）
- 六类输入自动识别与对应 system prompt
- 安全护栏：输入侧拦截未授权攻击诉求

## [v0.1.0] — 2026-09-05

### 新增

- 阶段 1~2：需求分析、项目结构（frontend / backend / database / docs）
- 健康检查接口 `/api/v1/health`
