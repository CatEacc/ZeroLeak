@echo off
chcp 65001 >nul
set "BAT_FILE=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$c=[System.IO.File]::ReadAllText($env:BAT_FILE,[System.Text.Encoding]::UTF8); $i=$c.LastIndexOf('#__PS_START__'); if($i -lt 0){exit 1}; Invoke-Expression $c.Substring($i)"
exit /b %errorlevel%
#__PS_START__
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$Host.UI.RawUI.WindowTitle = "Windows PowerShell"
try { $Host.UI.RawUI.BackgroundColor = "Black"; Clear-Host } catch {}

foreach ($vName in @("COMPOSE_FILE", "COMPOSE_PROJECT_NAME", "VLESS_URI", "PROXY_HOST", "PROXY_PORT", "SANDBOX_UI_PORT", "SANDBOX_TZ")) {
    Remove-Item "Env:$vName" -ErrorAction SilentlyContinue
}

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    foreach ($dir in @("D:\Docker\Program\resources\bin", "C:\Program Files\Docker\Docker\resources\bin")) {
        if (Test-Path (Join-Path $dir "docker.exe")) { $env:PATH = "$dir;$env:PATH"; break }
    }
}

function Show-CatEaccBanner {
    $e = [char]27
    $rs = "$e[0m"
    $bd = "$e[1m"
    $stops = @(
        @(0,245,212),  @(0,187,249),  @(155,93,229),
        @(241,91,181), @(255,94,91),  @(255,159,28)
    )
    $lines = @(
        '   ______      __  ______               ',
        '  / ____/___ _/ /_/ ____/___ ___________',
        ' / /   / __ `/ __/ __/ / __ `/ ___/ ___/',
        '/ /___/ /_/ / /_/ /___/ /_/ / /__/ /__  ',
        '\____/\__,_/\__/_____/\__,_/\___/\___/  '
    )
    Write-Host ""
    foreach ($line in $lines) {
        $sb = New-Object System.Text.StringBuilder
        [void]$sb.Append("  $bd")
        for ($j = 0; $j -lt $line.Length; $j++) {
            $ch = $line[$j]
            if ($ch -eq ' ') { [void]$sb.Append(' '); continue }
            $t = [Math]::Min(1.0, $j / 41.0)
            $pos = $t * ($stops.Count - 1)
            $idx = [Math]::Min($stops.Count - 2, [int][Math]::Floor($pos))
            $f = $pos - $idx
            $r = [int][Math]::Round($stops[$idx][0] + ($stops[$idx+1][0] - $stops[$idx][0]) * $f)
            $g = [int][Math]::Round($stops[$idx][1] + ($stops[$idx+1][1] - $stops[$idx][1]) * $f)
            $b = [int][Math]::Round($stops[$idx][2] + ($stops[$idx+1][2] - $stops[$idx][2]) * $f)
            [void]$sb.Append("$e[38;2;$r;$g;${b}m$ch")
        }
        [void]$sb.Append($rs)
        Write-Host $sb.ToString()
    }
    $hr = "  $e[38;2;255;94;168m──────────────────────────────────────────────────────────$rs"
    Write-Host ""
    Write-Host "  $e[1;38;2;57;208;216m猫e/acc (CatEacc)$rs $e[38;2;220;228;238m- ZeroLeak Docker 双容器物理断网锁一键验收$rs $e[1;38;2;245;197;66mv1.1.4$rs"
    Write-Host $hr
    Write-Host "  $e[38;2;121;192;255mGitHub:  $rs$e[38;2;88;166;255mhttps://github.com/CatEacc/ZeroLeak$rs"
    Write-Host "  $e[38;2;121;192;255mChannel: $rs$e[38;2;88;166;255mhttps://t.me/CatCryptoMaster$rs"
    Write-Host $hr
    Write-Host ""
}

Set-Location -LiteralPath (Split-Path -Parent $env:BAT_FILE)
Show-CatEaccBanner
$allOk = $true

Write-Host "  [1/5] 检查双容器运行状态" -ForegroundColor Yellow
$runningSvcs = @(docker compose ps --status running --services 2>$null | ForEach-Object { "$_".Trim() })
if ($runningSvcs -contains "proxy-gate" -and $runningSvcs -contains "claude-box") {
    Write-Host "  [通过] 守门员容器 (proxy-gate) 与隔离浏览器 (claude-box) 均运行中" -ForegroundColor Green
} else {
    Write-Host "  [失败] 容器未启动（请先双击 start.bat 启动沙箱）" -ForegroundColor Red
    $allOk = $false
}
Write-Host ""

Write-Host "  [2/5] 测试物理断网锁（强行绕过代理直连 1.1.1.1）" -ForegroundColor Yellow
docker compose exec -T proxy-gate curl -s --noproxy "*" --max-time 3 https://1.1.1.1 *> $null
$directCode = $LASTEXITCODE
if ($directCode -eq 28 -or $directCode -eq 7) {
    Write-Host "  [通过] 直连请求已被 iptables OUTPUT DROP 物理掐死 (exit $directCode，0 字节泄露)" -ForegroundColor Green
} else {
    Write-Host "  [失败] 直连未被拦截 (exit $directCode)，请检查守门员日志" -ForegroundColor Red
    $allOk = $false
}
Write-Host ""

Write-Host "  [3/5] 测试内置 DNS 断网锁（直查 127.0.0.11:53，必须被掐死）" -ForegroundColor Yellow
$dnsOut = (docker compose exec -T proxy-gate dig +time=2 +tries=1 "@127.0.0.11" example.com +short 2>&1) -join "`n"
$dnsCode = $LASTEXITCODE
if ($dnsCode -eq 9 -or ($dnsCode -ne 0 -and $dnsOut -match 'timed out|no servers could be reached|connection refused|communications error|unreachable|not permitted')) {
    Write-Host "  [通过] Docker 内置 DNS 已被 iptables 物理拦截 (0 域名泄露)" -ForegroundColor Green
} elseif ($dnsCode -eq 0 -and -not [string]::IsNullOrWhiteSpace($dnsOut)) {
    Write-Host "  [失败] 检测到内置 DNS 泄露响应: $dnsOut" -ForegroundColor Red
    $allOk = $false
} else {
    Write-Host "  [失败] DNS 断网锁探测异常 (exit $dnsCode): $dnsOut" -ForegroundColor Red
    $allOk = $false
}
Write-Host ""

Write-Host "  [4/5] 检测沙箱海外代理出口与运营商" -ForegroundColor Yellow
$ipInfoRaw = (docker compose exec -T proxy-gate curl -fsS --proxy http://127.0.0.1:10809 --max-time 10 https://ipinfo.io/json 2>$null)
if ($ipInfoRaw) {
    try {
        $ipObj = $ipInfoRaw | ConvertFrom-Json
        if ([string]::IsNullOrWhiteSpace($ipObj.ip) -or [string]::IsNullOrWhiteSpace($ipObj.country)) {
            Write-Host "  [失败] 出口返回内容缺少 IP 或地区字段，请检查节点链接是否有效" -ForegroundColor Red
            $allOk = $false
        } elseif ($ipObj.country -eq "CN") {
            Write-Host "  [失败] 检测到出口落在中国大陆 ($($ipObj.ip) / $($ipObj.org))！模式 [2] 请切全局或改用模式 [1]" -ForegroundColor Red
            $allOk = $false
        } else {
            Write-Host "  [通过] 出口 IP：$($ipObj.ip) | 地区：$($ipObj.country) | 运营商：$($ipObj.org)" -ForegroundColor Green
        }
    } catch {
        Write-Host "  [失败] 出口返回内容异常，请检查节点链接是否有效" -ForegroundColor Red
        $allOk = $false
    }
} else {
    Write-Host "  [失败] 无法通过容器内代理访问海外网络，请检查节点链接是否有效" -ForegroundColor Red
    $allOk = $false
}
Write-Host ""

Write-Host "  [5/5] 检测国内测速站视角（验证国内网站同样 0 泄露）" -ForegroundColor Yellow
$cnProbe = (docker compose exec -T proxy-gate curl -fsS --proxy http://127.0.0.1:10809 --max-time 10 https://myip.ipip.net 2>$null)
if ($cnProbe) {
    if ($cnProbe -match '中国' -and $cnProbe -notmatch '香港|澳门|台湾') {
        Write-Host "  [失败] 国内探针命中大陆 IP：$cnProbe（模式 [2] 请将宿主机代理切为全局或改用模式 [1]）" -ForegroundColor Red
        $allOk = $false
    } else {
        Write-Host "  [通过] $cnProbe" -ForegroundColor Green
    }
} else {
    Write-Host "  [提示] 国内探针超时，不影响海外使用" -ForegroundColor Yellow
}
Write-Host ""

$uiPort = "3000"
$envFile = Join-Path (Split-Path -Parent $env:BAT_FILE) ".env"
if (Test-Path $envFile) {
    $pLine = (Get-Content -LiteralPath $envFile -Encoding UTF8 | Where-Object { $_ -match '^SANDBOX_UI_PORT=' } | Select-Object -First 1)
    if ($pLine) {
        $parsed = ($pLine -replace '^SANDBOX_UI_PORT=', '').Trim().Trim("'").Trim('"')
        if ($parsed -match '^\d+$') { $uiPort = $parsed }
    }
}

Write-Host "  === 综合验收结论 ===" -ForegroundColor Yellow
Write-Host "  ──────────────────────────────────────────────────────────" -ForegroundColor Green
if ($allOk) {
    Write-Host "  [通过] 物理断网锁与零泄露全部生效！打开 http://127.0.0.1:$uiPort 安心使用" -ForegroundColor Green
} else {
    Write-Host "  [失败] 存在未通过项，请先排查上方红色提示再登录高价值账号" -ForegroundColor Red
}
Write-Host ""
Write-Host "  本工具由 猫e/acc (CatEacc) 维护提供" -ForegroundColor Cyan
Write-Host "  TG 频道: https://t.me/CatCryptoMaster" -ForegroundColor Cyan
Write-Host ""
Read-Host "  按回车键关闭窗口"
if (-not $allOk) { exit 1 }
