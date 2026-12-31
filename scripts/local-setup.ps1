#Requires -Version 5.1
<#
    本地准备脚本（Windows）：建虚拟环境、装依赖、复制配置模板。
    用法：
        pwsh -File .\scripts\local-setup.ps1
        pwsh -File .\scripts\local-setup.ps1 -AiKey "sk-xxx"     # 顺手把 Key 写进 backend\.env
#>
param(
    [string]$AiKey = "",
    [string]$AiBaseUrl = "https://api.deepseek.com/v1",
    [string]$AiModel = "deepseek-chat"
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$backend = Join-Path $root 'backend'
$frontend = Join-Path $root 'frontend'

function Write-Step([string]$msg) { Write-Host "[SecMate] $msg" -ForegroundColor Cyan }
function Stop-With([string]$msg) { Write-Host "[SecMate] $msg" -ForegroundColor Red; exit 1 }

# ---------- 1. 检查 Node ----------
$node = Get-Command node -ErrorAction SilentlyContinue
if (-not $node) {
    Stop-With "没找到 Node.js。先装 Node.js 20+：https://nodejs.org （装完重开一个命令行窗口）"
}
$nodeVer = (node --version) -replace '^v', ''
$nodeMajor = [int]($nodeVer -split '\.')[0]
if ($nodeMajor -lt 18) {
    Stop-With "Node.js 版本太低（当前 v$nodeVer），需要 18 以上，推荐 20 LTS。"
}
Write-Step "Node.js v$nodeVer OK"

# ---------- 2. 检查 Python ----------
$py = $null
foreach ($candidate in @('python', 'py')) {
    $cmd = Get-Command $candidate -ErrorAction SilentlyContinue
    if (-not $cmd) { continue }
    try {
        $v = & $candidate --version 2>&1
        if ($v -match 'Python (\d+)\.(\d+)') {
            if ([int]$Matches[1] -ge 3 -and [int]$Matches[2] -ge 10) { $py = $candidate; break }
        }
    } catch { continue }
}
if (-not $py) {
    Stop-With "没找到 Python 3.10+。先装 Python：https://www.python.org/downloads（安装时勾选 Add Python to PATH）"
}
Write-Step "Python OK（命令：$py）"

# ---------- 3. 后端虚拟环境 ----------
$venv = Join-Path $backend '.venv'
$pyExe = Join-Path $venv 'Scripts\python.exe'
if (-not (Test-Path -LiteralPath $pyExe)) {
    Write-Step "创建 Python 虚拟环境（backend\.venv）…"
    if ($py -eq 'py') { & py -3 -m venv $venv } else { & python -m venv $venv }
    if (-not (Test-Path -LiteralPath $pyExe)) { Stop-With "虚拟环境创建失败，请检查 Python 安装是否完整。" }
} else {
    Write-Step "虚拟环境已存在，跳过创建"
}

Write-Step "安装后端依赖（约 30 秒）…"
& $pyExe -m pip install -q --upgrade pip
& $pyExe -m pip install -q -r (Join-Path $backend 'requirements.txt')
if ($LASTEXITCODE -ne 0) { Stop-With "后端依赖安装失败，检查网络或代理。" }

# ---------- 4. 后端配置 ----------
$envFile = Join-Path $backend '.env'
if (-not (Test-Path -LiteralPath $envFile)) {
    Copy-Item -LiteralPath (Join-Path $backend '.env.example') -Destination $envFile
    Write-Step "已生成 backend\.env（待填 AI_API_KEY）"
} else {
    Write-Step "backend\.env 已存在，保留不动"
}

if ($AiKey) {
    $content = Get-Content -LiteralPath $envFile -Raw
    $content = [regex]::Replace($content, '(?m)^AI_API_KEY=.*$', "AI_API_KEY=$AiKey")
    $content = [regex]::Replace($content, '(?m)^AI_BASE_URL=.*$', "AI_BASE_URL=$AiBaseUrl")
    $content = [regex]::Replace($content, '(?m)^AI_MODEL=.*$', "AI_MODEL=$AiModel")
    Set-Content -LiteralPath $envFile -Value $content -Encoding utf8 -NoNewline
    Write-Step "已把 AI Key 写入 backend\.env"
}

# ---------- 5. 前端依赖 ----------
$nodeModules = Join-Path $frontend 'node_modules'
if (-not (Test-Path -LiteralPath $nodeModules)) {
    Write-Step "安装前端依赖（约 1~2 分钟，慢是正常的）…"
    Push-Location $frontend
    try {
        npm ci --no-audit --no-fund
        if ($LASTEXITCODE -ne 0) {
            Write-Step "npm ci 失败，改用 npm install 重试…"
            npm install --no-audit --no-fund
            if ($LASTEXITCODE -ne 0) { Stop-With "前端依赖安装失败。可先执行 npm config set registry https://registry.npmmirror.com 再重试。" }
        }
    } finally { Pop-Location }
} else {
    Write-Step "前端依赖已存在，跳过安装"
}

$envLocal = Join-Path $frontend '.env.local'
if (-not (Test-Path -LiteralPath $envLocal)) {
    Copy-Item -LiteralPath (Join-Path $frontend '.env.local.example') -Destination $envLocal
    Write-Step "已生成 frontend\.env.local"
}

# ---------- 6. 收尾提示 ----------
Write-Host ""
$keyMissing = ((Get-Content -LiteralPath $envFile -Raw) -match '(?m)^AI_API_KEY=\s*$|^AI_API_KEY=sk-替换为你的密钥\s*$')
if ($keyMissing) {
    Write-Host "[SecMate] 还差一步：打开 backend\.env，把 AI_API_KEY 填上自己的 Key。" -ForegroundColor Yellow
} else {
    Write-Host "[SecMate] 准备完成。" -ForegroundColor Green
}
Write-Host "[SecMate] 下一步：pwsh -File .\scripts\local-start.ps1" -ForegroundColor Green
Write-Host "[SecMate] 然后打开 http://localhost:3000" -ForegroundColor Green
