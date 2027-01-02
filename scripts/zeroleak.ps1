<#
.SYNOPSIS
  ZeroLeak CLI (Windows) - 6-point pre-launch IP purity check + isolated native Chrome/Edge or AI CLI terminal.
.EXAMPLE
  .\zeroleak.ps1 -Name claude_main -Proxy socks5://127.0.0.1:10808
  .\zeroleak.ps1 -Name claude_main -Proxy http://127.0.0.1:7897 -Mode terminal
#>
param(
    [string]$Name = "claude_main",
    [string]$Proxy = "socks5://127.0.0.1:10808",
    [ValidateSet("browser","terminal","check")]
    [string]$Mode = "browser",
    [string]$Url = "https://claude.ai"
)

$ErrorActionPreference = "Stop"
if ($Name -notmatch '^[a-zA-Z0-9_-]{1,40}$') { throw "Invalid profile name: $Name" }
if ($Proxy -notmatch '^(http|https|socks5|socks5h)://([^/@\s]+@)?[a-zA-Z0-9.\[\]:-]+$') { throw "Invalid proxy format: $Proxy" }
if ($Mode -eq "browser" -and $Proxy -match '@') {
    throw "Chrome/Edge --proxy-server 不支持带账号密码的代理链接，请先在 v2rayN / Clash 本地转一层无认证端口，或改用 -Mode terminal / check。"
}

$curlProxy = if ($Proxy -match '^socks5://') { $Proxy -replace '^socks5://', 'socks5h://' } else { $Proxy }
$u = [Uri]$Proxy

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
    Write-Host "  $e[1;38;2;57;208;216m猫e/acc (CatEacc)$rs $e[38;2;220;228;238m· ZeroLeak CLI 6 项防漏与家宽纯净度体检$rs $e[1;38;2;245;197;66mv1.1.3$rs"
    Write-Host $hr
    Write-Host "  $e[38;2;121;192;255mProfile:$rs $Name  |  $e[38;2;121;192;255mProxy:$rs $Proxy"
    Write-Host $hr
}

Show-CatEaccBanner

# 1. Proxy Port Alive
$tc = New-Object System.Net.Sockets.TcpClient
$ar = $tc.BeginConnect($u.Host, $u.Port, $null, $null)
$ok = $ar.AsyncWaitHandle.WaitOne(1500, $false) -and $tc.Connected
$tc.Close()
if (-not $ok) {
    Write-Host "[FAIL] 1. 代理端口离线 ($($u.Host):$($u.Port))，已拦截启动防止裸连暴露 IP！" -ForegroundColor Red
    exit 1
}
Write-Host "[PASS] 1. 代理端口在线: $($u.Host):$($u.Port)" -ForegroundColor Green

# Helper: clear inherited NO_PROXY/no_proxy only during curl.exe invocation, then restore
function Invoke-CurlProxied([string[]]$CurlArgs) {
    $hadUpper = Test-Path Env:NO_PROXY
    $hadLower = Test-Path Env:no_proxy
    $origUpper = $env:NO_PROXY
    $origLower = $env:no_proxy
    try {
        Remove-Item Env:NO_PROXY,Env:no_proxy -ErrorAction SilentlyContinue
        return (& curl.exe -q @CurlArgs)
    } finally {
        if ($hadUpper) { $env:NO_PROXY = $origUpper } else { Remove-Item Env:NO_PROXY -ErrorAction SilentlyContinue }
        if ($hadLower) { $env:no_proxy = $origLower } else { Remove-Item Env:no_proxy -ErrorAction SilentlyContinue }
    }
}

# 2. Exit IP Purity (ip-api.com + ipapi.is dual-DB cross-check) & Timezone
$info = $null
try {
    $raw = (Invoke-CurlProxied @("-sS", "--max-time", "8", "--proxy", $curlProxy, "http://ip-api.com/json/?fields=status,country,countryCode,city,timezone,offset,isp,hosting,proxy,query")) -join "`n"
    if ($raw -and $raw.Trim().StartsWith("{")) {
        $info = $raw | ConvertFrom-Json
    }
} catch {}

if (-not $info -or $info.status -ne "success") {
    Write-Host "[WARN] 2. 出口 IP 体检超时，请检查代理节点是否通外网" -ForegroundColor Yellow
    $tz = "America/Los_Angeles"
    $lang = "en-US"
    Write-Host "[WARN] 3. 时区兜底默认: $tz (出口 IP 查询失败)" -ForegroundColor Yellow
    Write-Host "[WARN] 4. 语言兜底默认: $lang (出口 IP 查询失败)" -ForegroundColor Yellow
} else {
    $isRes1 = (-not $info.hosting) -and (-not $info.proxy)
    $isRes = $isRes1
    $dbNote = "ip-api"
    try {
        $raw2 = (Invoke-CurlProxied @("-sS", "--max-time", "6", "--proxy", $curlProxy, "https://api.ipapi.is/?q=$($info.query)")) -join "`n"
        if ($raw2 -and $raw2.Trim().StartsWith("{")) {
            $info2 = $raw2 | ConvertFrom-Json
            if ($null -ne $info2.is_datacenter -or $null -ne $info2.is_proxy -or $null -ne $info2.is_vpn) {
                $isRes2 = (-not $info2.is_datacenter) -and (-not $info2.is_proxy) -and (-not $info2.is_vpn)
                $isRes = $isRes1 -and $isRes2
                $dbNote = "ip-api+ipapi.is"
            }
        }
    } catch {}
    $tag = if ($isRes) { "原生住宅/ISP ($dbNote)" } else { "机房/代理段 ($dbNote)" }
    $color = if ($isRes) { "Green" } else { "Yellow" }
    Write-Host "[$(if($isRes){'PASS'}else{'WARN'})] 2. 出口 IP: $($info.query) | $tag | $($info.country) $($info.city) | $($info.isp)" -ForegroundColor $color
    $tz = $info.timezone
    $langMap = @{ US='en-US'; GB='en-GB'; CA='en-CA'; AU='en-AU'; JP='ja-JP'; TW='zh-TW'; HK='zh-HK'; SG='en-SG'; KR='ko-KR'; DE='de-DE'; FR='fr-FR' }
    $lang = if ($langMap.ContainsKey($info.countryCode)) { $langMap[$info.countryCode] } else { 'en-US' }
    $localOff = [int][TimeZoneInfo]::Local.GetUtcOffset([DateTime]::UtcNow).TotalSeconds
    $exitOff = if ($null -ne $info.offset) { [int]$info.offset } else { $localOff }
    if ($localOff -eq $exitOff) {
        Write-Host "[PASS] 3. 时区一致: $tz (与本机 Windows 时区匹配)" -ForegroundColor Green
    } else {
        Write-Host "[WARN] 3. 时区不一致: 出口 $tz (Windows Chrome 不读 TZ 变量，请改系统时区或用模式 B Docker 沙箱)" -ForegroundColor Yellow
    }
    Write-Host "[PASS] 4. 语言对齐: $lang (原生浏览器内核，不魔改硬件指纹)" -ForegroundColor Green
}

Write-Host "[INFO] 5. WebRTC 防漏（启动浏览器时应用）: 强制 disable_non_proxied_udp + 禁 QUIC" -ForegroundColor Cyan

# 6. AI Reachability
$cCode = (Invoke-CurlProxied @("-sS", "-o", "NUL", "-w", "%{http_code}", "--max-time", "6", "--proxy", $curlProxy, "https://claude.ai/")) -join ""
$gCode = (Invoke-CurlProxied @("-sS", "-o", "NUL", "-w", "%{http_code}", "--max-time", "6", "--proxy", $curlProxy, "https://chatgpt.com/")) -join ""
$cOk = $cCode -in @("200","301","302","403")
$gOk = $gCode -in @("200","301","302","403")
Write-Host "[$(if($cOk -and $gOk){'PASS'}else{'WARN'})] 6. AI 官网可达: Claude=$cCode | ChatGPT=$gCode" -ForegroundColor $(if($cOk -and $gOk){'Green'}else{'Yellow'})

if ($Mode -eq "check") {
    if (-not $info -or $info.status -ne "success") {
        Write-Host "[FAIL] 出口 IP 体检未获取到有效结果，请先排查代理节点。" -ForegroundColor Red
        exit 1
    }
    exit 0
}

if ($Mode -eq "terminal") {
    $httpProxy = if ($Proxy -match '^socks5h?://') { $Proxy -replace '^socks5h?://', 'http://' } else { $Proxy }
    $null = Invoke-CurlProxied @("-sS", "--max-time", "4", "-o", "NUL", "--proxy", $httpProxy, "https://claude.ai/") 2>$null
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[FAIL] 当前端口不支持 HTTP 代理 ($httpProxy)。Claude Code 仅支持 HTTP 代理，请使用 v2rayN (10808) 或 Clash (7897) 混合端口。" -ForegroundColor Red
        exit 1
    }
    $env:HTTP_PROXY = $httpProxy
    $env:HTTPS_PROXY = $httpProxy
    $env:ALL_PROXY = $curlProxy
    $env:http_proxy = $httpProxy
    $env:https_proxy = $httpProxy
    $env:all_proxy = $curlProxy
    $env:NODE_USE_ENV_PROXY = "1"
    $env:TZ = $tz
    $env:LANG = "$lang.UTF-8"
    Write-Host "`n已注入隔离 HTTP 代理 ($httpProxy) + NODE_USE_ENV_PROXY=1 与时区变量（仅当前终端有效），可直接运行 claude / codex / gemini。" -ForegroundColor Cyan
    exit 0
}

# Launch isolated native browser
$candidates = @(
    "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
    "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
    "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe",
    "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
    "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe"
)
$exe = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $exe) { throw "未找到系统 Chrome 或 Edge 浏览器" }

$profileDir = Join-Path $env:LOCALAPPDATA "ZeroLeak\profiles\$Name"
New-Item -ItemType Directory -Force -Path $profileDir | Out-Null

$chromeProxy = if ($Proxy -match '^socks5h://') { $Proxy -replace '^socks5h://', 'socks5://' } else { $Proxy }
$proxyHost = try { ([Uri]$chromeProxy).Host } catch { "127.0.0.1" }
if (-not $proxyHost) { $proxyHost = "127.0.0.1" }
$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = $exe
$psi.Arguments = "--user-data-dir=`"$profileDir`" --proxy-server=`"$chromeProxy`" --host-resolver-rules=`"MAP * ~NOTFOUND , EXCLUDE $proxyHost`" --lang=$lang --force-webrtc-ip-handling-policy=disable_non_proxied_udp --disable-quic --no-first-run --no-default-browser-check `"$Url`""
$psi.UseShellExecute = $false
$psi.EnvironmentVariables["TZ"] = $tz
[System.Diagnostics.Process]::Start($psi) | Out-Null
Write-Host "`n已启动隔离浏览器 ($Name) -> $Url" -ForegroundColor Green
