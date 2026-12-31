#!/usr/bin/env bash
# 本地启动脚本（macOS / Linux）：同时拉起后端与前端，Ctrl+C 一起退出
# 端口被占用时自动顺延，不需要手改配置
# 用法：bash scripts/local-start.sh [--backend-port 8000] [--frontend-port 3000]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKEND="$ROOT/backend"
FRONTEND="$ROOT/frontend"
BACKEND_PORT=8000
FRONTEND_PORT=3000

while [[ $# -gt 0 ]]; do
  case "$1" in
    --backend-port)  BACKEND_PORT="${2:-8000}"; shift 2 ;;
    --frontend-port) FRONTEND_PORT="${2:-3000}"; shift 2 ;;
    *) echo "[SecMate] 未知参数：$1"; exit 1 ;;
  esac
done

say()  { printf '\033[36m[SecMate] %s\033[0m\n' "$1"; }
warn() { printf '\033[33m[SecMate] %s\033[0m\n' "$1"; }
die()  { printf '\033[31m[SecMate] %s\033[0m\n' "$1"; exit 1; }

[[ -x "$BACKEND/.venv/bin/python" ]] || die "还没准备环境。先运行：bash scripts/local-setup.sh"
[[ -d "$FRONTEND/node_modules" ]]   || die "前端依赖没装。先运行：bash scripts/local-setup.sh"
[[ -f "$BACKEND/.env" ]]            || die "缺少 backend/.env。先运行：bash scripts/local-setup.sh"

port_free() {
  "$BACKEND/.venv/bin/python" - "$1" <<'PY' >/dev/null 2>&1
import socket, sys
port = int(sys.argv[1])
s = socket.socket()
s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
try:
    s.bind(("127.0.0.1", port))
except OSError:
    sys.exit(1)
finally:
    s.close()
PY
}

find_free_port() {
  local start="$1" span=20 p
  for ((p = start; p < start + span; p++)); do
    if port_free "$p"; then echo "$p"; return 0; fi
  done
  return 1
}

want_backend=$BACKEND_PORT
BACKEND_PORT="$(find_free_port "$BACKEND_PORT")" || die "8000~8019 全被占用，用 --backend-port 指定一个空闲端口。"
[[ "$BACKEND_PORT" == "$want_backend" ]] || warn "后端端口 $want_backend 被占用，改用 $BACKEND_PORT"

want_frontend=$FRONTEND_PORT
FRONTEND_PORT="$(find_free_port "$FRONTEND_PORT")" || die "3000~3019 全被占用，用 --frontend-port 指定一个空闲端口。"
[[ "$FRONTEND_PORT" == "$want_frontend" ]] || warn "前端端口 $want_frontend 被占用，改用 $FRONTEND_PORT"

# 让前端代理指向实际后端端口
env_local="$FRONTEND/.env.local"
if [[ ! -f "$env_local" ]]; then
  cp "$FRONTEND/.env.local.example" "$env_local"
  say "已生成 frontend/.env.local"
fi
if sed --version >/dev/null 2>&1; then SED_INPLACE=(sed -i); else SED_INPLACE=(sed -i ''); fi
if grep -qE '^BACKEND_API_URL=http://(127\.0\.0\.1|localhost):'"$BACKEND_PORT"'$' "$env_local"; then
  :
elif grep -q '^BACKEND_API_URL=' "$env_local"; then
  "${SED_INPLACE[@]}" "s|^BACKEND_API_URL=.*|BACKEND_API_URL=http://127.0.0.1:$BACKEND_PORT|" "$env_local"
  say "已把 BACKEND_API_URL 指向 $BACKEND_PORT"
else
  echo "BACKEND_API_URL=http://127.0.0.1:$BACKEND_PORT" >> "$env_local"
fi

say "启动后端 http://127.0.0.1:$BACKEND_PORT …"
( cd "$BACKEND" && exec .venv/bin/python -m uvicorn app.main:app --host 127.0.0.1 --port "$BACKEND_PORT" --reload ) &
BACKEND_PID=$!

cleanup() {
  say "正在关闭后端…"
  kill "$BACKEND_PID" 2>/dev/null || true
}
trap cleanup EXIT INT TERM

READY=0
i=0
while [[ $i -lt 30 ]]; do
  i=$((i + 1))
  sleep 1
  if ! kill -0 "$BACKEND_PID" 2>/dev/null; then
    die "后端启动失败。手动跑一次看完整报错：cd backend && .venv/bin/python -m uvicorn app.main:app --port $BACKEND_PORT"
  fi
  if curl -fsS "http://127.0.0.1:$BACKEND_PORT/api/v1/health" >/dev/null 2>&1; then
    READY=1
    break
  fi
done
[[ "$READY" -eq 1 ]] || die "后端 30 秒内没有就绪，检查 backend/.env。"

say "后端已就绪 http://127.0.0.1:$BACKEND_PORT/api/v1/health"
printf '\033[32m==================================================\n'
printf '  打开 http://localhost:%s\n' "$FRONTEND_PORT"
printf '  （首次编译需要 10~30 秒）\n'
printf '  Ctrl+C 停止全部服务\n'
printf '==================================================\033[0m\n'

cd "$FRONTEND"
npm run dev -- -p "$FRONTEND_PORT"
