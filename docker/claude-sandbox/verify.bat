@echo off
chcp 65001 >nul
set "BAT_FILE=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$c=[System.IO.File]::ReadAllText($env:BAT_FILE,[System.Text.Encoding]::UTF8); $i=$c.LastIndexOf('#__PS_START__'); Invoke-Expression $c.Substring($i)"
exit /b %errorlevel%
#__PS_START__
[Console]::InputEncoding  = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$Host.UI.RawUI.WindowTitle = "ZeroLeak · 双容器物理断网锁 一键中文验收 (CatEacc)"

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    foreach ($dir in @("D:\Docker\Program\resources\bin", "C:\Program Files\Docker\Docker\resources\bin")) {
        if (Test-Path (Join-Path $dir "docker.exe")) { $env:PATH = "$dir;$env:PATH"; break }
    }
}

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "  ZeroLeak · Docker 双容器物理断网锁 一键防漏验收" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

$allOk = $true

# 1. 双容器状态
Write-Host "[1/4] 检查双容器运行状态..." -ForegroundColor White
$gateStatus = (docker inspect -f "{{.State.Status}}" claude-proxy-gate 2>$null)
$boxStatus  = (docker inspect -f "{{.State.Status}}" claude-sandbox-browser 2>$null)
if ($gateStatus -eq "running" -and $boxStatus -eq "running") {
    Write-Host "  [通过] 守门员容器 (claude-proxy-gate) 与隔离浏览器 (claude-sandbox-browser) 均运行中" -ForegroundColor Green
} else {
    Write-Host "  [失败] 容器未启动（请先双击 start.bat 启动沙箱）" -ForegroundColor Red
    $allOk = $false
}
Write-Host ""

# 2. 物理断网锁测试
Write-Host "[2/4] 测试物理断网锁（强行绕过代理直连 1.1.1.1，必须被掐死）..." -ForegroundColor White
docker exec claude-proxy-gate curl -s --noproxy "*" --max-time 3 https://1.1.1.1 *> $null
$directCode = $LASTEXITCODE
if ($directCode -eq 28 -or $directCode -eq 7) {
    Write-Host "  [通过] 直连请求已被 iptables OUTPUT DROP 物理掐死 (exit $directCode，0 字节泄露)" -ForegroundColor Green
} else {
    Write-Host "  [失败] 直连未被拦截 (exit $directCode)，请检查守门员日志" -ForegroundColor Red
    $allOk = $false
}
Write-Host ""

# 3. 海外代理出口检测
Write-Host "[3/4] 检测沙箱出口 IP 与运营商..." -ForegroundColor White
$org = (docker exec claude-proxy-gate curl -s --proxy http://127.0.0.1:10809 --max-time 10 https://ipinfo.io/org 2>$null)
if ($org) {
    Write-Host "  [通过] 出口运营商：$org" -ForegroundColor Green
} else {
    Write-Host "  [失败] 无法通过容器内代理访问海外网络，请检查节点链接是否有效" -ForegroundColor Red
    $allOk = $false
}
Write-Host ""

# 4. 国内探针检测
Write-Host "[4/4] 检测国内测速站视角（验证国内网站也看不到真实宽带）..." -ForegroundColor White
$cnProbe = (docker exec claude-proxy-gate curl -s --proxy http://127.0.0.1:10809 --max-time 10 https://myip.ipip.net 2>$null)
if ($cnProbe) {
    Write-Host "  [通过] $cnProbe" -ForegroundColor Green
} else {
    Write-Host "  [提示] 国内探针超时，不影响海外使用" -ForegroundColor Yellow
}
Write-Host ""

if ($allOk) {
    Write-Host "============================================================" -ForegroundColor Green
    Write-Host "  全部验收通过！断网锁已生效，打开 http://127.0.0.1:3000 安心使用" -ForegroundColor Green
    Write-Host "============================================================" -ForegroundColor Green
} else {
    Write-Host "============================================================" -ForegroundColor Red
    Write-Host "  存在未通过项，请先排查上方红色提示再登录高价值账号" -ForegroundColor Red
    Write-Host "============================================================" -ForegroundColor Red
}
Write-Host ""
Read-Host "按回车键关闭窗口"
