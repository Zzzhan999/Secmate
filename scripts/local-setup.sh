#!/usr/bin/env bash
# 本地准备脚本（macOS / Linux）
# 用法：bash scripts/local-setup.sh        [--ai-key sk-xxx]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKEND="$ROOT/backend"
FRONTEND="$ROOT/frontend"

AI_KEY=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --ai-key) AI_KEY="${2:-}"; shift 2 ;;
    *) echo "[SecMate] 未知参数：$1"; exit 1 ;;
  esac
done

say()  { printf '\033[36m[SecMate] %s\033[0m\n' "$1"; }
die()  { printf '\033[31m[SecMate] %s\033[0m\n' "$1"; exit 1; }

# ---------- Node ----------
command -v node >/dev/null 2>&1 || die "没找到 Node.js。先装 Node 20+：https://nodejs.org"
NODE_VER="$(node --version | sed 's/^v//')"
NODE_MAJOR="${NODE_VER%%.*}"
[[ "$NODE_MAJOR" -ge 18 ]] || die "Node 版本太低（v$NODE_VER），需要 18 以上。"
say "Node.js v$NODE_VER OK"

# ---------- Python ----------
PY=""
for candidate in python3.13 python3.12 python3.11 python3.10 python3 python; do
  if command -v "$candidate" >/dev/null 2>&1; then
    if "$candidate" -c 'import sys; sys.exit(0 if sys.version_info >= (3,10) else 1)' 2>/dev/null; then
      PY="$candidate"; break
    fi
  fi
done
[[ -n "$PY" ]] || die "没找到 Python 3.10+。装一下：https://www.python.org/downloads"
say "Python OK（命令：$PY）"

# ---------- 后端虚拟环境 ----------
if [[ ! -x "$BACKEND/.venv/bin/python" ]]; then
  say "创建 Python 虚拟环境（backend/.venv）…"
  "$PY" -m venv "$BACKEND/.venv"
else
  say "虚拟环境已存在，跳过创建"
fi

say "安装后端依赖（约 30 秒）…"
"$BACKEND/.venv/bin/python" -m pip install -q --upgrade pip
"$BACKEND/.venv/bin/python" -m pip install -q -r "$BACKEND/requirements.txt"

# ---------- 后端配置 ----------
if [[ ! -f "$BACKEND/.env" ]]; then
  cp "$BACKEND/.env.example" "$BACKEND/.env"
  say "已生成 backend/.env（待填 AI_API_KEY）"
else
  say "backend/.env 已存在，保留不动"
fi

if [[ -n "$AI_KEY" ]]; then
  if sed --version >/dev/null 2>&1; then
    sed -i "s|^AI_API_KEY=.*|AI_API_KEY=$AI_KEY|" "$BACKEND/.env"          # GNU sed
  else
    sed -i '' "s|^AI_API_KEY=.*|AI_API_KEY=$AI_KEY|" "$BACKEND/.env"       # BSD sed (macOS)
  fi
  say "已把 AI Key 写入 backend/.env"
fi

# ---------- 前端依赖 ----------
if [[ ! -d "$FRONTEND/node_modules" ]]; then
  say "安装前端依赖（约 1~2 分钟）…"
  ( cd "$FRONTEND" && npm ci --no-audit --no-fund ) || ( cd "$FRONTEND" && npm install --no-audit --no-fund )
else
  say "前端依赖已存在，跳过安装"
fi

if [[ ! -f "$FRONTEND/.env.local" ]]; then
  cp "$FRONTEND/.env.local.example" "$FRONTEND/.env.local"
  say "已生成 frontend/.env.local"
fi

echo
if grep -qE '^(AI_API_KEY=\s*|AI_API_KEY=sk-替换为你的密钥\s*)$' "$BACKEND/.env"; then
  printf '\033[33m[SecMate] 还差一步：打开 backend/.env，把 AI_API_KEY 填上自己的 Key。\033[0m\n'
else
  printf '\033[32m[SecMate] 准备完成。\033[0m\n'
fi
printf '\033[32m[SecMate] 下一步：bash scripts/local-start.sh\033[0m\n'
printf '\033[32m[SecMate] 然后打开 http://localhost:3000\033[0m\n'
