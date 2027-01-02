@echo off
chcp 65001 >nul
set "BAT_FILE=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$c=[System.IO.File]::ReadAllText($env:BAT_FILE,[System.Text.Encoding]::UTF8); $i=$c.LastIndexOf('#__PS_START__'); if($i -lt 0){exit 1}; Invoke-Expression $c.Substring($i)"
exit /b %errorlevel%
#__PS_START__
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$Host.UI.RawUI.WindowTitle = "Claude 双容器零泄露隔离沙箱 - 停止服务 (CatEacc)"

$workDir = Split-Path -Parent $env:BAT_FILE
Set-Location -LiteralPath $workDir

foreach ($vName in @("COMPOSE_FILE", "COMPOSE_PROJECT_NAME", "VLESS_URI", "PROXY_HOST", "PROXY_PORT", "SANDBOX_UI_PORT", "SANDBOX_TZ")) {
    Remove-Item "Env:$vName" -ErrorAction SilentlyContinue
}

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

Write-Host "正在停止双容器零泄露沙箱（登录缓存保留在 Docker 持久化数据卷中）..." -ForegroundColor Cyan
docker compose down
if ($LASTEXITCODE -ne 0) {
    Write-Host "[失败] 停止沙箱失败 (exit $LASTEXITCODE)，请确认 Docker Desktop 处于运行状态。" -ForegroundColor Red
    Read-Host "按回车键退出"
    exit $LASTEXITCODE
}
Write-Host "已停止。" -ForegroundColor Green
Read-Host "按回车键退出"
