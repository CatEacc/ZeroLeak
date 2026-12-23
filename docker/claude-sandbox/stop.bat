@echo off
chcp 65001 >nul
set "BAT_FILE=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$c=[System.IO.File]::ReadAllText($env:BAT_FILE,[System.Text.Encoding]::UTF8); $i=$c.LastIndexOf('#__PS_START__'); Invoke-Expression $c.Substring($i)"
exit /b %errorlevel%
#__PS_START__
[Console]::InputEncoding  = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$Host.UI.RawUI.WindowTitle = "Claude 双容器零泄露隔离沙箱 - 停止服务 (CatEacc)"

$workDir = Split-Path -Parent $env:BAT_FILE
Set-Location -LiteralPath $workDir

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

Write-Host "正在停止并清理 Claude 双容器零泄露沙箱（登录缓存保留在 Docker 命名卷 claude_sandbox_profile 中）..." -ForegroundColor Cyan
docker compose down
Write-Host "已停止。" -ForegroundColor Green
Read-Host "按回车键退出"