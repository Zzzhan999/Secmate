#Requires -Version 5.1
<#
    打一个可以发给别人的源码压缩包（Windows）。
    会做的事：
      1. 复制仓库到 dist\SecMate-vX.Y.Z\（排除 node_modules / .venv / .next / .git / .env …）
      2. 扫描密钥（sk-、JWT、service_role 赋值、数据库连接串），有命中就中止
      3. 压缩为 dist\SecMate-vX.Y.Z.zip
    用法：
        pwsh -File .\scripts\package.ps1
        pwsh -File .\scripts\package.ps1 -Version 0.5.0
#>
param(
    [string]$Version = ""
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$dist = Join-Path $root 'dist'

function Write-Step([string]$msg) { Write-Host "[SecMate] $msg" -ForegroundColor Cyan }

if (-not $Version) {
    $cfg = Get-Content -LiteralPath (Join-Path $root 'backend\app\core\config.py') -Raw
    if ($cfg -match 'app_version:\s*str\s*=\s*"([0-9]+\.[0-9]+\.[0-9]+)"') { $Version = $Matches[1] }
    else { $Version = '0.0.0' }
}

$name = "SecMate-v$Version"
$target = Join-Path $dist $name
$zipPath = Join-Path $dist "$name.zip"

Write-Step "版本 $Version → 目标目录 dist\$name"

# ---------- 1. 清理旧产物 ----------
if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Recurse -Force }
if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath $zipPath -Force }
New-Item -ItemType Directory -Path $dist -Force | Out-Null

# ---------- 2. 复制（排除不应分发的目录与文件） ----------
$excludeDirs = @('node_modules', '.git', '.next', '.venv', 'venv', '__pycache__', '.pytest_cache', 'dist', '.idea', '.vscode')
$excludeFiles = @('.env', '.env.local', '*.pyc', '*.log', 'Thumbs.db', '.DS_Store')

Write-Step "复制文件（跳过 node_modules / .venv / .next / .git / .env）…"
$robocopyArgs = @($root, $target, '/E', '/NFL', '/NDL', '/NJH', '/NJS', '/NP', '/R:1', '/W:1')
$robocopyArgs += '/XD'
$robocopyArgs += $excludeDirs
$robocopyArgs += '/XF'
$robocopyArgs += $excludeFiles

& robocopy @robocopyArgs | Out-Null
$code = $LASTEXITCODE
# robocopy：0=无变化 1=有复制 2=有多余 3=1+2，>=8 才是真错误
if ($code -ge 8) { Write-Host "[SecMate] robocopy 失败（exit $code）" -ForegroundColor Red; exit 1 }

# 兜底：确保没有 .env 残留（含子目录）
Get-ChildItem -LiteralPath $target -Recurse -Force -File |
    Where-Object { $_.Name -eq '.env' -or $_.Name -eq '.env.local' } |
    ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force; Write-Step "已移除 $($_.Name)" }

# ---------- 3. 密钥扫描 ----------
Write-Step "扫描密钥…"

$rules = @(
    @{ Name = 'AI Key (sk-)';      Pattern = 'sk-[A-Za-z0-9]{16,}' },
    @{ Name = 'JWT';               Pattern = 'eyJhbGciOiJIUzI1NiIs[A-Za-z0-9_\-]{10,}' },
    @{ Name = 'JWT Secret 赋值';    Pattern = 'SUPABASE_JWT_SECRET\s*=\s*\S{8,}' },
    @{ Name = 'service_role 赋值';  Pattern = 'SERVICE_ROLE_KEY\s*=\s*\S{8,}' },
    @{ Name = '数据库连接串';        Pattern = 'postgres(ql)?://[^\s/@:]+:[^\s/@]+@' },
    @{ Name = 'Supabase secret key'; Pattern = 'sb_secret_[A-Za-z0-9_\-]{10,}' }
)

$findings = @()
$files = Get-ChildItem -LiteralPath $target -Recurse -File -Force |
    Where-Object { $_.Extension -in @('.py', '.ts', '.tsx', '.js', '.json', '.md', '.yml', '.yaml', '.sql', '.sh', '.ps1', '.env', '.txt') }

foreach ($file in $files) {
    $text = Get-Content -LiteralPath $file.FullName -Raw -ErrorAction SilentlyContinue
    if (-not $text) { continue }
    foreach ($rule in $rules) {
        $m = [regex]::Matches($text, $rule.Pattern)
        foreach ($hit in $m) {
            $raw = $hit.Value
            $masked = if ($raw.Length -gt 12) { $raw.Substring(0, 6) + '…' + $raw.Substring($raw.Length - 4) } else { '***' }
            $lineNo = ($text.Substring(0, $hit.Index) -split "`n").Count
            $findings += [pscustomobject]@{
                Rule = $rule.Name
                File = $file.FullName.Replace($target, '').TrimStart('\')
                Line = $lineNo
                Value = $masked
            }
        }
    }
}

if ($findings.Count -gt 0) {
    Write-Host ""
    Write-Host "[SecMate] 发现疑似密钥，已中止打包（值已打码）：" -ForegroundColor Red
    $findings | ForEach-Object { Write-Host ("  {0}  {1}:{2}  {3}" -f $_.Rule, $_.File, $_.Line, $_.Value) -ForegroundColor Yellow }
    Write-Host "[SecMate] 确认这些不是真实密钥后，手动处理再重跑；文件保留在 dist\$name" -ForegroundColor Red
    exit 1
}

Write-Step "扫描通过，没有发现密钥"

# ---------- 4. 压缩 ----------
Write-Step "压缩…"
Compress-Archive -Path $target -DestinationPath $zipPath -CompressionLevel Optimal -Force
$size = [math]::Round((Get-Item -LiteralPath $zipPath).Length / 1MB, 2)

Write-Host ""
Write-Host "[SecMate] 打包完成：dist\$name.zip（$size MB）" -ForegroundColor Green
Write-Host "[SecMate] 对方解压后照着 INSTALL.md 走即可，不需要你的任何 Key" -ForegroundColor Green
