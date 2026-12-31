# SecMate · AI 网络安全学习助手

> 把看不懂的**报错、HTTP 请求、命令输出、CTF 题目**，变成讲得清原理、给得出方向、指得明练习环境的学习材料。

<p>
  <img alt="license" src="https://img.shields.io/badge/license-MIT-green">
  <img alt="nextjs" src="https://img.shields.io/badge/Next.js-14-black">
  <img alt="fastapi" src="https://img.shields.io/badge/FastAPI-Python-009688">
  <img alt="supabase" src="https://img.shields.io/badge/Supabase-Auth%20%2B%20Postgres-3ECF8E">
  <img alt="deploy" src="https://img.shields.io/badge/deploy-Vercel%20%2B%20DigitalOcean-000">
  <img alt="PRs" src="https://img.shields.io/badge/PRs-welcome-blue">
</p>

<!-- ===== 首屏截图位：部署后放真实截图，顺序＝首页 → 分析页 → 历史页。没有截图就先保持注释，别放坏链接 =====
![SecMate 首页](docs/images/home.png)
![SecMate 分析页](docs/images/analyze.png)
-->

> **在线体验**：部署完成后把地址填在这里（部署步骤见 [`docs/deploy.md`](docs/deploy.md)）。
> **想在自己电脑上跑**（不需要服务器、不需要域名）：看 [`INSTALL.md`](INSTALL.md)，Windows 两条命令搞定。

---

## 这是什么

学安全最卡的三个点：**报错看不懂、请求读不明白、题目没思路**。搜索引擎给你碎片，视频教程给你流程但不给你这一题。

SecMate 把这几类输入直接喂给 AI，输出的是**结构化的学习结果**，而不是一句"试试 SQL 注入"：

| 你贴进去 | 它还给你 |
|---|---|
| 一段报错 / 异常栈 | 这个报错在说什么、常见成因、按可能性排序的排查路径 |
| 一段 HTTP 请求（Burp / devtools 复制） | 每个头、每个参数在干什么、哪些是它关注的可疑点、涉及什么原理 |
| 一段命令与输出 | 每条命令的作用、输出里的关键行、下一步建议 |
| 一道 CTF 题目 | 考点判定、思路分支、对应的练习环境与知识点 |

所有分析都带**原理说明 + 学习方向 + 练习建议**，目标是让你下次自己会看，而不是复制答案。

## 功能

- **六类输入自动识别**：http / error / code / ctf / linux / protocol，各自走不同的 system prompt
- **流式输出**：SSE 逐字返回，Markdown + 代码高亮
- **账号体系**：邮箱注册登录（Supabase Auth，JWT 后端本地验签，支持 HS256 与 JWKS），GitHub OAuth 已预留
- **配额管理**：Free 5 次/天，Pro 50 次/天，Postgres RPC 原子扣减，并发下也不会超发
- **兑换码开通 Pro**：`POST /api/v1/redeem` 核销，单事务内完成「锁码 → 标记已用 → 续期订阅 → 升级档案」，续期而不是覆盖
- **分析历史**：列表 + 详情，仅本人可见，可回看自己的学习轨迹
- **匿名可用**：不注册也能试，IP 限流兜底；Supabase 未配置时全链路降级
- **安全护栏**：输入侧拦截未授权攻击诉求，登录与匿名一视同仁
- **定价页**：四档方案由接口下发（`GET /api/v1/plans`），改价不用前端发版

## 适合谁

- 刚接触 CTF、看不懂题目考什么的新手
- 上 Web 安全课、实验课卡在报错和抓包上的学生
- 想从"复制 payload"进阶到"理解原理"的转行者
- 带实验课、需要统一讲解口径的老师与助教

## 架构

```
┌──────────────┐        ┌──────────────────┐        ┌──────────────┐
│  Next.js 14  │  HTTPS │   FastAPI 后端    │        │  Supabase    │
│  TS+Tailwind │ ─────► │   AI 适配层       │ ─────► │  Auth        │
│  shadcn/ui   │        │   配额 / 限流     │        │  Postgres    │
│  (Vercel)    │ ◄───── │ (DigitalOcean)   │ ◄───── │  RLS         │
└──────────────┘        └────────┬─────────┘        └──────────────┘
                                 │
                                 ▼
                         ┌───────────────┐
                         │  LLM Provider │  DeepSeek / 兼容 OpenAI 协议
                         │  (可替换)      │
                         └───────────────┘
```

- `frontend/` Next.js 14 + TypeScript + Tailwind + shadcn/ui，部署 Vercel；`/api/*` 是后端代理，浏览器不直接接触后端地址
- `backend/` Python FastAPI，AI 供应商走适配层（`app/providers/`），换模型只改一处
- `database/` Supabase Postgres schema、种子数据、增量迁移

## 快速开始

### 前端

```bash
cd frontend
npm install
cp .env.local.example .env.local
npm run dev        # http://localhost:3000
```

### 后端

```bash
cd backend
python -m venv .venv
source .venv/Scripts/activate     # Windows Git Bash；PowerShell 用 .venv\Scripts\Activate.ps1
pip install -r requirements-dev.txt
cp .env.example .env              # 填入 AI_API_KEY（DeepSeek 等）
uvicorn app.main:app --reload     # http://localhost:8000/api/v1/health
```

端口被占用时：`uvicorn app.main:app --reload --port 8001`，并把 `frontend/.env.local` 里的
`BACKEND_API_URL` 改成 `http://localhost:8001`。

### 数据库

1. 建一个 Supabase 项目（免费额度够用）
2. SQL Editor 依次执行 `database/schema.sql`、`database/seed_prompts.sql`
3. Authentication → Email → 关闭 **Confirm email**（本地开发免收验证邮件）

**已有环境升级**：按 `database/migrations/` 下的文件顺序执行，每个文件都可重复执行。

### 环境变量

| 位置 | 变量 | 说明 |
|---|---|---|
| backend | `AI_API_KEY` / `AI_BASE_URL` / `AI_MODEL` | LLM 密钥与模型 |
| backend | `SUPABASE_URL` / `SUPABASE_SERVICE_ROLE_KEY` / `SUPABASE_JWT_SECRET` | 鉴权、配额、历史、兑换 |
| backend | `RATE_LIMIT_PER_MINUTE` | 匿名每 IP 每分钟请求数 |
| frontend | `NEXT_PUBLIC_SUPABASE_URL` / `NEXT_PUBLIC_SUPABASE_ANON_KEY` | 前端会话 |
| frontend | `BACKEND_API_URL` | 后端地址（代理用） |

完整部署（Supabase / DigitalOcean / Caddy / Vercel）见 [`docs/deploy.md`](docs/deploy.md)；
设计文档与各阶段实施计划见 `docs/superpowers/`。

## API 概览

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `/api/v1/health` | 健康检查 |
| POST | `/api/v1/analysis` | 分析（SSE 流式），登录走个人配额，匿名走 IP 限流 |
| GET | `/api/v1/plans` | 定价与配额配置 |
| GET | `/api/v1/user/profile` | 当前用户套餐、今日已用、剩余 |
| GET | `/api/v1/history`、`/api/v1/history/{id}` | 分析历史（仅本人） |
| POST | `/api/v1/redeem` | 兑换码核销并开通 / 续期 Pro |

## 测试

```bash
cd backend && pytest -q
cd frontend && npm run test
```

## Roadmap

| 阶段 | 内容 | 状态 |
|---|---|---|
| 1 | 需求分析 | ✅ |
| 2 | 项目结构 | ✅ |
| 3 | MVP（首页 / 分析页 / AI 分析 API） | ✅ |
| 4 | 商业化（用户 / 配额 / 历史 / 兑换码） | ✅ |
| 5 | 优化（收藏 / 分享 / SEO / 统计） | 进行中 |
| 6 | 在线支付（微信 / 支付宝 / Stripe）与团队版 | 计划中 |

## 本地部署给其他人用

- `INSTALL.md` — 三种模式（极简 / Supabase 完整版 / Ollama 离线）+ 常见报错
- `scripts/local-setup.ps1`、`scripts/local-start.ps1` — Windows 一键准备与启动（macOS/Linux 用同名 `.sh`）
- `scripts/package.ps1` — 打可分发 zip，自动排除密钥并做一次密钥扫描

## 贡献

Issue / PR 都欢迎，见 [`CONTRIBUTING.md`](CONTRIBUTING.md)。提 PR 前请先开 Issue 对齐方向；不要把真实目标的扫描结果、他人隐私数据、未授权样本提交进仓库。

## 免责声明

本项目定位**教育与防御**：仅用于授权环境（靶场、CTF、自有资产、课程实验）。作者不对任何未授权使用承担责任。AI 输出可能出错，请以原理和官方文档为准。

## License

MIT
