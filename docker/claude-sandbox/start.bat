@echo off
chcp 65001 >nul
set "BAT_FILE=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$c=[System.IO.File]::ReadAllText($env:BAT_FILE,[System.Text.Encoding]::UTF8); $i=$c.LastIndexOf('#__PS_START__'); Invoke-Expression $c.Substring($i)"
exit /b %errorlevel%
#__PS_START__
[Console]::InputEncoding  = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$Host.UI.RawUI.WindowTitle = "Claude 双容器零泄露隔离沙箱 - 一键启动 (CatEacc)"

$workDir = Split-Path -Parent $env:BAT_FILE
Set-Location -LiteralPath $workDir

# Ensure docker CLI is reachable even if PATH has not refreshed after install
if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    $candidates = @(
        "D:\Docker\Program\resources\bin",
        "C:\Program Files\Docker\Docker\resources\bin"
    )
    foreach ($dir in $candidates) {
        if (Test-Path (Join-Path $dir "docker.exe")) {
            $env:PATH = "$dir;$env:PATH"
            break
        }
    }
}

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "  CatEacc · Claude 双容器零泄露隔离沙箱 (Docker Kill Switch)" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    Write-Host "[未检测到 Docker] 请先安装 Docker Desktop（免费）：" -ForegroundColor Red
    Write-Host "  1. 官网下载：https://www.docker.com/products/docker-desktop/"
    Write-Host '  2. 管理员终端安装到 D 盘：'
    Write-Host '     winget install -e --id Docker.DockerDesktop --custom "install --accept-license --installation-dir=D:\Docker\Program --wsl-default-data-root=D:\Docker\Data"'
    Write-Host ""
    Read-Host "按回车键退出"
    exit 1
}

docker info *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Host "[Docker 未运行] 请先打开桌面上的 Docker Desktop，等左下角状态变绿后再双击本脚本。" -ForegroundColor Yellow
    Write-Host ""
    Read-Host "按回车键退出"
    exit 1
}

$envPath = Join-Path $workDir ".env"
$reuseEnv = $false
$updateBrowser = $false
$uiPort = "3000"

$imgCreatedRaw = (docker image inspect lscr.io/linuxserver/chromium:latest --format "{{.Created}}" 2>$null)
$imgAgeDays = -1
if ($imgCreatedRaw) {
    try {
        $createdUtc = [DateTime]::Parse($imgCreatedRaw.Trim(), [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::AdjustToUniversal)
        $imgAgeDays = [int][Math]::Floor(([DateTime]::UtcNow - $createdUtc).TotalDays)
    } catch {}
}

if (Test-Path $envPath) {
    $existingLines = Get-Content -LiteralPath $envPath -Encoding UTF8
    $existingPortLine = $existingLines | Where-Object { $_ -match '^SANDBOX_UI_PORT=' } | Select-Object -First 1
    if ($existingPortLine) {
        $parsedPort = ($existingPortLine -replace '^SANDBOX_UI_PORT=', '').Trim()
        if ($parsedPort -match '^\d+$') { $uiPort = $parsedPort }
    }
    Write-Host "检测到本目录已有 .env 配置（本地入口端口: $uiPort）。" -ForegroundColor Green
    if ($imgAgeDays -ge 30) {
        Write-Host "[提醒] 浏览器内核镜像已 $imgAgeDays 天未更新，建议输入 u 回车更新最新内核。" -ForegroundColor Yellow
    }
    $reuseChoice = (Read-Host "直接回车秒开，输入 r 重新配置，输入 u 更新浏览器内核并启动").Trim().ToLower()
    if ($reuseChoice -eq 'u') {
        $reuseEnv = $true
        $updateBrowser = $true
    } elseif ($reuseChoice -ne 'r') {
        $reuseEnv = $true
    }
    Write-Host ""
}

if (-not $reuseEnv) {
    Write-Host "请选择沙箱联网模式：" -ForegroundColor White
    Write-Host "  [1] 粘贴一条 vless:// 节点链接（强烈推荐！内置 Xray 100% 纯全局走海外，彻底脱离本机分流）"
    Write-Host "  [2] 连接本机代理软件端口（如 v2rayN 10808 / Clash 7890）"
    Write-Host ""

    $mode = (Read-Host "请输入模式编号 (直接回车默认 1)").Trim()
    if ([string]::IsNullOrWhiteSpace($mode)) { $mode = "1" }

    $vUri  = ""
    $pPort = "10808"

    if ($mode -eq "1") {
        $vUri = (Read-Host "请粘贴 vless:// 节点链接并回车").Trim()
        if (-not $vUri.StartsWith("vless://")) {
            Write-Host "[错误] 模式 [1] 仅支持单条 vless:// 节点链接（不支持订阅链接）。请重新运行并粘贴完整 vless:// 链接。" -ForegroundColor Red
            Read-Host "按回车键退出"
            exit 1
        }
    } else {
        Write-Host "[注意] 模式 [2] 会继承宿主机代理软件的分流规则，请务必先切为全局模式；否则强烈建议选模式 [1]！" -ForegroundColor Yellow
        $pInput = (Read-Host "请输入本机代理混合端口 (v2rayN 默认 10808 / Clash 默认 7890，回车默认 10808)").Trim()
        if (-not [string]::IsNullOrWhiteSpace($pInput)) { $pPort = $pInput }
    }

    $portInput = (Read-Host "请输入本地访问网页端口 (直接回车默认 3000)").Trim()
    $uiPort = if ([string]::IsNullOrWhiteSpace($portInput)) { "3000" } else { $portInput }

    $tzInput = (Read-Host "请输入隔离容器锁定时区 (直接回车默认 America/Los_Angeles)").Trim()
    $sbTz = if ([string]::IsNullOrWhiteSpace($tzInput)) { "America/Los_Angeles" } else { $tzInput }

    $safeUri = $vUri.Replace("'", "")
    $envContent = @(
        "VLESS_URI='$safeUri'"
        "PROXY_HOST=host.docker.internal"
        "PROXY_PORT=$pPort"
        "SANDBOX_UI_PORT=$uiPort"
        "SANDBOX_TZ=$sbTz"
    ) -join "`n"
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($envPath, $envContent + "`n", $utf8NoBom)
}

if ($updateBrowser) {
    Write-Host "[0/2] 正在拉取最新浏览器内核镜像 (claude-box)..." -ForegroundColor Cyan
    docker compose pull claude-box
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[提示] 镜像拉取失败（可能未配置 Docker 代理），继续使用本地镜像启动..." -ForegroundColor Yellow
    }
}

Write-Host ""
Write-Host "[1/2] 正在构建并启动双容器零泄露沙箱..." -ForegroundColor Cyan
docker compose up -d --build --force-recreate
if ($LASTEXITCODE -ne 0) {
    Write-Host ""
    Write-Host "[启动失败] 最近 20 行守门员容器日志：" -ForegroundColor Red
    docker compose logs --tail 20 proxy-gate 2>$null
    Write-Host ""
    Write-Host "请检查上方报错信息，或确认 Docker Desktop 处于运行状态。" -ForegroundColor Yellow
    Read-Host "按回车键退出"
    exit 1
}

$targetUrl = "http://127.0.0.1:$uiPort"
Write-Host ""
Write-Host "[2/2] 启动成功！" -ForegroundColor Green
Write-Host "      本地安全入口：$targetUrl" -ForegroundColor White
Write-Host "      防漏自检页面：https://cateacc.github.io/check.html" -ForegroundColor Gray
Write-Host "      单出口 IP 验证：https://myip.ipip.net" -ForegroundColor Gray
Write-Host ""

Start-Process $targetUrl
Read-Host "沙箱已在后台运行，按回车键关闭本窗口"