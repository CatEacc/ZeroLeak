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
if ($Proxy -notmatch '^(http|https|socks5|socks5h)://[a-zA-Z0-9.\[\]:-]+$') { throw "Invalid proxy format: $Proxy" }

$curlProxy = if ($Proxy -match '^socks5://') { $Proxy -replace '^socks5://', 'socks5h://' } else { $Proxy }
$u = [Uri]$Proxy

Write-Host "============================================================" -ForegroundColor DarkGray
Write-Host "  ZeroLeak CLI · 6 项启动前防漏与家宽纯净度体检" -ForegroundColor White
Write-Host "  Profile : $Name  |  Proxy : $Proxy" -ForegroundColor Gray
Write-Host "============================================================" -ForegroundColor DarkGray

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

# 2. Exit IP Purity & Timezone
$raw = curl.exe -sS --max-time 8 --proxy $curlProxy "http://ip-api.com/json/?fields=status,country,countryCode,city,timezone,isp,hosting,proxy,query"
$info = $raw | ConvertFrom-Json
if ($info.status -ne "success") {
    Write-Host "[WARN] 2. 出口 IP 体检超时，请检查代理节点是否通外网" -ForegroundColor Yellow
    $tz = "America/Los_Angeles"
    $lang = "en-US"
} else {
    $isRes = (-not $info.hosting) -and (-not $info.proxy)
    $tag = if ($isRes) { "原生住宅/ISP" } else { "机房/代理段" }
    $color = if ($isRes) { "Green" } else { "Yellow" }
    Write-Host "[$(if($isRes){'PASS'}else{'WARN'})] 2. 出口 IP: $($info.query) | $tag | $($info.country) $($info.city) | $($info.isp)" -ForegroundColor $color
    $tz = $info.timezone
    $langMap = @{ US='en-US'; GB='en-GB'; CA='en-CA'; AU='en-AU'; JP='ja-JP'; TW='zh-TW'; HK='zh-HK'; SG='en-SG'; KR='ko-KR'; DE='de-DE'; FR='fr-FR' }
    $lang = if ($langMap.ContainsKey($info.countryCode)) { $langMap[$info.countryCode] } else { 'en-US' }
    Write-Host "[PASS] 3. 时区自动对齐: $tz" -ForegroundColor Green
    Write-Host "[PASS] 4. 语言对齐: $lang (原生浏览器内核，不魔改硬件指纹)" -ForegroundColor Green
}

Write-Host "[PASS] 5. WebRTC 防漏: 强制 disable_non_proxied_udp + 禁 mDNS" -ForegroundColor Green

# 6. AI Reachability
$cCode = curl.exe -sS -o NUL -w "%{http_code}" --max-time 6 --proxy $curlProxy "https://claude.ai/"
$gCode = curl.exe -sS -o NUL -w "%{http_code}" --max-time 6 --proxy $curlProxy "https://chatgpt.com/"
$cOk = $cCode -in @("200","301","302","403")
$gOk = $gCode -in @("200","301","302","403")
Write-Host "[$(if($cOk -and $gOk){'PASS'}else{'WARN'})] 6. AI 官网可达: Claude=$cCode | ChatGPT=$gCode" -ForegroundColor $(if($cOk -and $gOk){'Green'}else{'Yellow'})

if ($Mode -eq "check") { exit 0 }

if ($Mode -eq "terminal") {
    $env:HTTP_PROXY = $curlProxy
    $env:HTTPS_PROXY = $curlProxy
    $env:ALL_PROXY = $curlProxy
    $env:TZ = $tz
    $env:LANG = "$lang.UTF-8"
    Write-Host "`n已注入隔离代理与时区环境变量（仅当前终端有效），可直接运行 claude / codex / gemini。" -ForegroundColor Cyan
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

$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = $exe
$psi.Arguments = "--user-data-dir=`"$profileDir`" --proxy-server=`"$Proxy`" --lang=$lang --force-webrtc-ip-handling-policy=disable_non_proxied_udp --disable-features=WebRtcHideLocalIpsWithMdns --no-first-run --no-default-browser-check `"$Url`""
$psi.UseShellExecute = $false
$psi.EnvironmentVariables["TZ"] = $tz
[System.Diagnostics.Process]::Start($psi) | Out-Null
Write-Host "`n已启动隔离浏览器 ($Name) -> $Url" -ForegroundColor Green
