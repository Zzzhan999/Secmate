#Requires -Version 5.1
<#
    本地启动脚本（Windows）：同时拉起后端 FastAPI 与前端 Next.js。
    端口被占用时会自动往后找一个空闲端口，不需要手动改配置。
    用法：
        pwsh -File .\scripts\local-start.ps1
        pwsh -File .\scripts\local-start.ps1 -BackendPort 8001 -FrontendPort 3001
    关掉窗口（或 Ctrl+C）时两个进程会一起退出。
#>
param(
    [int]$BackendPort = 8000,
    [int]$FrontendPort = 3000
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$backend = Join-Path $root 'backend'
$frontend = Join-Path $root 'frontend'
$pyExe = Join-Path $backend '.venv\Scripts\python.exe'

function Write-Step([string]$msg) { Write-Host "[SecMate] $msg" -ForegroundColor Cyan }
function Write-Warn([string]$msg) { Write-Host "[SecMate] $msg" -ForegroundColor Yellow }
function Stop-With([string]$msg) { Write-Host "[SecMate] $msg" -ForegroundColor Red; exit 1 }

function Test-PortFree([int]$port) {
    $conn = Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue
    return ($null -eq $conn)
}

function Find-FreePort([int]$start, [int]$span = 20) {
    for ($p = $start; $p -lt ($start + $span); $p++) {
        if (Test-PortFree $p) { return $p }
    }
    return 0
}

if (-not (Test-Path -LiteralPath $pyExe)) {
    Stop-With "还没准备环境。先运行：pwsh -File .\scripts\local-setup.ps1"
}
if (-not (Test-Path -LiteralPath (Join-Path $frontend 'node_modules'))) {
    Stop-With "前端依赖没装。先运行：pwsh -File .\scripts\local-setup.ps1"
}
if (-not (Test-Path -LiteralPath (Join-Path $backend '.env'))) {
    Stop-With "缺少 backend\.env。先运行：pwsh -File .\scripts\local-setup.ps1"
}

# 端口自愈：被占用就顺延
$wantBackend = $BackendPort
$BackendPort = Find-FreePort $BackendPort
if ($BackendPort -eq 0) { Stop-With "8000~8019 全被占用了，先用 -BackendPort 指定一个空闲端口。" }
if ($BackendPort -ne $wantBackend) { Write-Warn "后端端口 $wantBackend 被占用，改用 $BackendPort" }

$wantFrontend = $FrontendPort
$FrontendPort = Find-FreePort $FrontendPort
if ($FrontendPort -eq 0) { Stop-With "3000~3019 全被占用了，先用 -FrontendPort 指定一个空闲端口。" }
if ($FrontendPort -ne $wantFrontend) { Write-Warn "前端端口 $wantFrontend 被占用，改用 $FrontendPort" }

# 让前端代理指向实际后端端口
$envLocal = Join-Path $frontend '.env.local'
if (-not (Test-Path -LiteralPath $envLocal)) {
    Copy-Item -LiteralPath (Join-Path $frontend '.env.local.example') -Destination $envLocal
    Write-Step "已生成 frontend\.env.local"
}
$wanted = "BACKEND_API_URL=http://127.0.0.1:$BackendPort"
$current = Get-Content -LiteralPath $envLocal -Raw
if ($current -notmatch "(?m)^BACKEND_API_URL=http://(127\.0\.0\.1|localhost):$BackendPort\s*$") {
    if ($current -match '(?m)^BACKEND_API_URL=.*$') {
        $current = [regex]::Replace($current, '(?m)^BACKEND_API_URL=.*$', $wanted)
    } else {
        $current = $current.TrimEnd() + "`n" + $wanted + "`n"
    }
    Set-Content -LiteralPath $envLocal -Value $current -Encoding utf8 -NoNewline
    Write-Step "已把 frontend\.env.local 的 BACKEND_API_URL 指向 $BackendPort"
}

Write-Step "启动后端 http://127.0.0.1:$BackendPort …"
$backendProc = Start-Process -FilePath $pyExe `
    -ArgumentList @('-m', 'uvicorn', 'app.main:app', '--host', '127.0.0.1', '--port', "$BackendPort", '--reload') `
    -WorkingDirectory $backend -PassThru -WindowStyle Hidden

try {
    $ready = $false
    for ($i = 0; $i -lt 30; $i++) {
        Start-Sleep -Seconds 1
        if ($backendProc.HasExited) {
            Stop-With ("后端启动失败（进程已退出）。手动跑一次看完整报错：`n    cd backend`n    .venv\Scripts\python.exe -m uvicorn app.main:app --port {0}" -f $BackendPort)
        }
        try {
            $resp = Invoke-WebRequest -Uri "http://127.0.0.1:$BackendPort/api/v1/health" -TimeoutSec 2 -UseBasicParsing
            if ($resp.StatusCode -eq 200) { $ready = $true; break }
        } catch { }
    }
    if (-not $ready) { Stop-With "后端 30 秒内没有就绪，检查 backend\.env 是否配置正确。" }
    Write-Step "后端已就绪 http://127.0.0.1:$BackendPort/api/v1/health"

    Write-Host ""
    Write-Host "==================================================" -ForegroundColor Green
    Write-Host "  打开 http://localhost:$FrontendPort" -ForegroundColor Green
    Write-Host "  （首次编译需要 10~30 秒，页面出来就能用）" -ForegroundColor Green
    Write-Host "  关掉这个窗口即可停止全部服务" -ForegroundColor Green
    Write-Host "==================================================" -ForegroundColor Green
    Write-Host ""

    Push-Location $frontend
    try {
        npm run dev -- -p $FrontendPort
    } finally {
        Pop-Location
    }
} finally {
    if ($backendProc -and -not $backendProc.HasExited) {
        Write-Step "正在关闭后端…"
        Stop-Process -Id $backendProc.Id -Force -ErrorAction SilentlyContinue
    }
}
