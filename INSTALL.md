# 本地运行手册（给拿到源码的人）

这个项目完全可以在自己电脑上跑起来，不需要服务器、不需要域名、不需要买任何东西。
**唯一的必需品是一个 AI 模型的 Key**（想完全免费也可以用 Ollama 本地模型，见模式三）。

- 会复制粘贴命令就能跑通，全程约 5 分钟
- 数据全部留在自己机器上（不配 Supabase 时，连数据库都没有）
- 只用于授权环境（靶场、CTF、自有资产、课程实验）的学习

---

## 先选一种模式

| 模式 | 需要什么 | 有什么功能 | 适合谁 |
|---|---|---|---|
| **一 · 极简**（推荐先跑这个） | 一个 AI Key | 分析、流式输出、定价页 | 只想先看看效果 |
| **二 · 完整** | AI Key + Supabase 项目（免费） | 再加：注册登录、每日配额、分析历史、兑换码 | 想长期用 |
| **三 · 离线** | Ollama（本机跑模型） | 同模式一，但不用联网、不花钱 | 内网 / 不想用云 API |

---

## 模式一 · 极简（Windows）

**1. 装两个东西**

- Node.js 20 或更高：<https://nodejs.org>（选 LTS）
- Python 3.11 或更高：<https://www.python.org/downloads>
  ⚠️ 安装时勾选 **Add Python to PATH**，否则后面会提示找不到 python

装完关掉所有命令行窗口，重新打开一个，验证：

```powershell
node --version
python --version
```

**2. 进目录，跑准备脚本**

```powershell
cd 解压后的目录\Secmate
pwsh -File .\scripts\local-setup.ps1
```

它会自动：建 Python 虚拟环境 → 装后端依赖 → 复制配置文件 → 装前端依赖（约 1~2 分钟）。

**3. 填 AI Key**

用记事本打开 `backend\.env`，把这一行改成你自己的 Key：

```
AI_API_KEY=sk-你的密钥
```

Key 从哪来：
- **DeepSeek**（最便宜，中文好）：<https://platform.deepseek.com> 注册后创建 API Key，充 10 块钱能用很久
- 其他兼容 OpenAI 协议的都行，改 `AI_BASE_URL` 和 `AI_MODEL` 即可

> 没填 Key 也能启动，但点分析会提示"AI 服务暂时不可用"。

**4. 启动**

```powershell
.\scripts\local-start.ps1
```

看到下面这类输出就成功了，浏览器打开 <http://localhost:3000>：

```
[SecMate] 后端已就绪 http://127.0.0.1:8000/api/v1/health
[SecMate] 前端启动中… 打开 http://localhost:3000
```

**5. 验证能用**

在首页贴一段报错（比如随便一个 `ModuleNotFoundError`），点分析，看到文字逐个流出来就算通了。

关掉这个窗口，前后端一起停。

---

## 模式二 · 完整（带登录、配额、历史）

在模式一跑通之后，再加一个 Supabase 项目（免费额度足够）：

1. <https://supabase.com> 注册，新建 project（区域选 Singapore 或 Tokyo 快一点）
2. 左侧 **SQL Editor**，依次执行仓库里的两个文件（整段复制粘贴，点 Run）：
   - `database/schema.sql`
   - `database/seed_prompts.sql`
3. **Authentication → Sign In / Providers → Email**，把 **Confirm email** 关掉（本地开发省去收邮件）
4. **Project Settings → API** 里复制三个值，分别填到：

   `backend\.env`：
   ```
   SUPABASE_URL=https://xxxx.supabase.co
   SUPABASE_SERVICE_ROLE_KEY=复制 service_role 那个（不是 anon）
   SUPABASE_JWT_SECRET=复制 JWT Secret
   ```

   `frontend\.env.local`：
   ```
   NEXT_PUBLIC_SUPABASE_URL=https://xxxx.supabase.co
   NEXT_PUBLIC_SUPABASE_ANON_KEY=复制 anon public 那个
   ```

5. 重启（`.\scripts\local-start.ps1`），右上角出现登录按钮，注册一个账号就是 5 次/天的 Free 用户

> ⚠️ `SUPABASE_SERVICE_ROLE_KEY` 权限极大（绕过所有权限控制），只放在后端 `.env` 里，永远不要写进前端代码、不要发到聊天软件里。
> 如果不小心泄露了，去 Supabase 后台 Rotate 一次即可。

**想要 Pro（50 次/天）**：在 Supabase SQL Editor 跑 `database/migrations/` 里的迁移，然后自己生成兑换码：

```sql
insert into public.redeem_codes (code, days, note)
values ('SM-TEST-0001', 90, '自用测试');
```

登录后到 `/pricing#redeem` 输入 `SM-TEST-0001` 兑换即可。

---

## 模式三 · 完全离线（Ollama）

不想用云 API、不花钱、不联网，可以用本机模型：

1. 装 Ollama：<https://ollama.com/download>
2. 拉一个模型（推荐 7B，8G 内存能跑）：
   ```powershell
   ollama pull qwen2.5:7b
   ```
3. 改 `backend\.env`：
   ```
   AI_BASE_URL=http://localhost:11434/v1
   AI_API_KEY=ollama
   AI_MODEL=qwen2.5:7b
   ```
4. 启动方式同上

缺点很实在：7B 模型的讲解质量明显不如云端模型，速度也慢（首字可能等 3~10 秒）。**建议先用云端把流程跑通，再决定是否换本地。**

---

## macOS / Linux

同样的两步，脚本换成 `.sh`：

```bash
cd Secmate
bash scripts/local-setup.sh
# 编辑 backend/.env 填 AI_API_KEY
bash scripts/local-start.sh
```

依赖同样是 Node 20+、Python 3.11+。

---

## 常见问题

**Q：提示 "python 不是内部或外部命令"**
Python 没加进 PATH。重装并勾选 Add Python to PATH，或改用 `py -3` 手动建虚拟环境。

**Q：8000 或 3000 端口被占用**
```powershell
.\scripts\local-start.ps1 -BackendPort 8001 -FrontendPort 3001
```
脚本会自动把 `BACKEND_API_URL` 指到新端口；如果你手动改过 `.env.local`，记得同步改回来。

**Q：前端起来了，但点分析报 "请求失败（HTTP 500）"**
九成是后端没起来或端口不一致。先直接访问 <http://127.0.0.1:8000/api/v1/health>，能返回 `{"status":"ok"}` 才说明后端正常。

**Q：分析报 "AI 提供商返回 401"**
Key 填错或余额用完了。`backend\.env` 里不要有多余空格和引号。

**Q：`npm ci` 很慢或失败**
公司网络 / 代理问题的话，先 `npm config set registry https://registry.npmmirror.com` 再重跑准备脚本。

**Q：改了代码不生效**
后端 uvicorn 的 `--reload` 只认 `.py` 文件；前端改 `.env.local` 必须重启。

**Q：能不能不装 Python，只用 Docker**
可以，但本仓库目前只提供后端 Dockerfile，前端和编排还没做。需要的话自己加，或者直接用模式一。

---

## 别把这些发给别人

拿到源码后，如果要把自己的版本再分给别人，先删掉这些（里面有你的密钥和你自己的数据）：

- `backend\.env`、`frontend\.env.local`
- `backend\.venv\`、`frontend\node_modules\`、`frontend\.next\`
- 任何 Supabase 导出的用户数据

仓库根目录的 `.gitignore` 已经挡了这些，打 git 包或 zip 前再自己看一眼。
