# ZeroLeak Windows 一键总控菜单 (CatEacc)
# Usage: irm https://raw.githubusercontent.com/CatEacc/ZeroLeak/main/install.ps1 | iex

$ErrorActionPreference = "Stop"
[Console]::InputEncoding  = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$Version = "v1.0.1"
$RawBase = "https://raw.githubusercontent.com/CatEacc/ZeroLeak/main"
$SandboxDir = Join-Path $HOME "ZeroLeak\claude-sandbox"
$DesktopDir = Join-Path $HOME "ZeroLeak\claude-desktop"
$ExeDesktop = Join-Path $HOME "Desktop\ZeroLeak.exe"

function Show-CatEaccMenuBanner {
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
    try { $Host.UI.RawUI.BackgroundColor = "Black"; Clear-Host } catch {}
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
    Write-Host "  $e[1;38;2;57;208;216m猫e/acc (CatEacc)$rs $e[38;2;220;228;238m· ZeroLeak 零泄露 AI 沙箱一键总控$rs $e[1;38;2;245;197;66m$Version$rs"
    Write-Host $hr
    Write-Host "  $e[38;2;121;192;255mGitHub:  $rs$e[38;2;88;166;255mhttps://github.com/CatEacc/ZeroLeak$rs"
    Write-Host "  $e[38;2;121;192;255mChannel: $rs$e[38;2;88;166;255mhttps://t.me/CatCryptoMaster$rs"
    Write-Host $hr
    $cMode = "$e[1;38;2;57;208;216m"
    $cTool = "$e[1;38;2;121;192;255m"
    $cMain = "$e[38;2;230;237;243m"
    $cDim  = "$e[38;2;139;148;158m"
    $cExit = "$e[38;2;110;118;129m"
    Write-Host ""
    Write-Host "  ${cMode}[1]$rs ${cMain}模式 A：下载/更新并启动 ZeroLeak.exe$rs ${cDim}（桌面单文件 · 6项体检 + 独立浏览器）$rs"
    Write-Host "  ${cMode}[2]$rs ${cMain}模式 B：Docker 轻量纯浏览器$rs ${cDim}（双容器物理断网锁 · 端口 3000 · 省内存）$rs"
    Write-Host "  ${cMode}[3]$rs ${cMain}模式 C：Docker 全能 Linux 桌面$rs ${cDim}（Chrome + 官方 Claude Desktop + Claude Code · 建议 16GB+ 内存）$rs"
    Write-Host ""
    Write-Host "  ${cTool}[4]$rs ${cMain}运行 Docker 断网锁 5 项一键验收$rs ${cDim}（verify.bat）$rs"
    Write-Host "  ${cTool}[5]$rs ${cMain}升级 Docker 隔离内核 / 重建桌面镜像$rs"
    Write-Host "  ${cTool}[6]$rs ${cMain}停止 Docker 沙箱$rs ${cDim}（保留登录 Cookie）$rs"
    Write-Host "  ${cTool}[7]$rs ${cMain}一键多开第 2 套 Docker 沙箱$rs ${cDim}（独立文件夹与端口）$rs"
    Write-Host "  ${cTool}[8]$rs ${cMain}一键同步 / 恢复 Windows 系统时区$rs ${cDim}（美西/美东/台湾/日本/北京时间）$rs"
    Write-Host ""
    Write-Host "  ${cExit}[0] 退出$rs"
    Write-Host ""
}

function Sync-DockerSandboxFiles {
    param(
        [string]$TargetDir,
        [switch]$DesktopMode
    )
    $gateDir = Join-Path $TargetDir "proxy-gate"
    $polDir  = Join-Path $TargetDir "chromium-policies"
    New-Item -ItemType Directory -Force -Path $gateDir | Out-Null
    New-Item -ItemType Directory -Force -Path $polDir | Out-Null
    $files = @(
        "start.bat",
        "verify.bat",
        "stop.bat",
        "chromium-policies/managed_policies.json",
        "proxy-gate/Dockerfile",
        "proxy-gate/entrypoint.sh",
        "proxy-gate/vless_to_xray.py"
    )
    if ($DesktopMode) {
        $deskDir = Join-Path $TargetDir "desktop"
        $wsDir   = Join-Path $TargetDir "workspace"
        New-Item -ItemType Directory -Force -Path $deskDir | Out-Null
        New-Item -ItemType Directory -Force -Path $wsDir | Out-Null
        $files += @("desktop/Dockerfile", "desktop/init-desktop.sh")
    } else {
        $files += "docker-compose.yml"
    }
    $label = if ($DesktopMode) { "模式 C（全能 Linux 桌面）" } else { "模式 B（轻量纯浏览器）" }
    Write-Host "  正在拉取最新 ${label} 文件到 $TargetDir ..." -ForegroundColor Cyan
    $ts = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    foreach ($rel in $files) {
        $url = "$RawBase/docker/claude-sandbox/${rel}?t=$ts"
        $dst = Join-Path $TargetDir ($rel -replace '/', '\')
        if ($rel -like "*.bat") {
            $resp = Invoke-WebRequest -Uri $url -UseBasicParsing
            $txt = [System.Text.Encoding]::UTF8.GetString($resp.RawContentStream.ToArray())
            $txt = ($txt -replace "`r`n", "`n") -replace "`n", "`r`n"
            [System.IO.File]::WriteAllText($dst, $txt, (New-Object System.Text.UTF8Encoding($false)))
        } else {
            Invoke-WebRequest -Uri $url -OutFile $dst -UseBasicParsing
        }
    }
    if ($DesktopMode) {
        $composeUrl = "$RawBase/docker/claude-sandbox/docker-compose.desktop.yml?t=$ts"
        Invoke-WebRequest -Uri $composeUrl -OutFile (Join-Path $TargetDir "docker-compose.yml") -UseBasicParsing
    }
    Write-Host "  [完成] 文件已就绪。" -ForegroundColor Green
}

function Select-DeployedDockerDir {
    $hasB = Test-Path (Join-Path $SandboxDir "docker-compose.yml")
    $hasC = Test-Path (Join-Path $DesktopDir "docker-compose.yml")
    if ($hasB -and $hasC) {
        Write-Host "  检测到同时部署了模式 B 和模式 C，请选择目标：" -ForegroundColor Cyan
        Write-Host "    1) 模式 B：轻量纯浏览器 ($SandboxDir)"
        Write-Host "    2) 模式 C：全能 Linux 桌面 ($DesktopDir)"
        $sel = (Read-Host "  请输入编号 [默认 1]").Trim()
        if ($sel -eq "2") { return $DesktopDir }
        return $SandboxDir
    }
    if ($hasC) { return $DesktopDir }
    return $SandboxDir
}

function Invoke-BatScript {
    param([string]$BatPath)
    if (-not (Test-Path $BatPath)) {
        Write-Host "  [错误] 找不到脚本：$BatPath" -ForegroundColor Red
        Read-Host "  按回车返回菜单"
        return
    }
    $prevBat = $env:BAT_FILE
    $env:BAT_FILE = $BatPath
    try {
        $psExe = Join-Path $env:SystemRoot "System32\WindowsPowerShell\v1.0\powershell.exe"
        if (-not (Test-Path $psExe)) { $psExe = "powershell.exe" }
        $cmd = '$c=[System.IO.File]::ReadAllText($env:BAT_FILE,[System.Text.Encoding]::UTF8); $i=$c.LastIndexOf(''#__PS_START__''); Invoke-Expression $c.Substring($i)'
        & $psExe -NoProfile -ExecutionPolicy Bypass -Command $cmd
        if ($LASTEXITCODE -ne 0) {
            Write-Host ""
            Write-Host "  [提示] 脚本已退出 (exit $LASTEXITCODE)" -ForegroundColor Yellow
            Read-Host "  按回车返回菜单"
        }
    } finally {
        $env:BAT_FILE = $prevBat
    }
}

function Invoke-TimeZoneMenu {
    Write-Host ""
    Write-Host "  选择要切换的 Windows 系统时区（会弹一次 UAC 确认）：" -ForegroundColor Cyan
    Write-Host "    1) 美国西部 - 洛杉矶 / 圣何塞 (Pacific Standard Time)"
    Write-Host "    2) 美国东部 - 纽约 / 迈阿密   (Eastern Standard Time)"
    Write-Host "    3) 美国中部 - 达拉斯 / 芝加哥 (Central Standard Time)"
    Write-Host "    4) 中国台湾 - 台北            (Taipei Standard Time)"
    Write-Host "    5) 日本 - 东京                (Tokyo Standard Time)"
    Write-Host "    6) 新加坡                     (Singapore Standard Time)"
    Write-Host "    7) 英国 - 伦敦                (GMT Standard Time)"
    Write-Host "    8) 恢复北京时间               (China Standard Time)"
    Write-Host "    0) 返回"
    $tzMap = @{
        "1" = "Pacific Standard Time"
        "2" = "Eastern Standard Time"
        "3" = "Central Standard Time"
        "4" = "Taipei Standard Time"
        "5" = "Tokyo Standard Time"
        "6" = "Singapore Standard Time"
        "7" = "GMT Standard Time"
        "8" = "China Standard Time"
    }
    $c = (Read-Host "  请输入编号 [0-8]").Trim()
    if (-not $tzMap.ContainsKey($c)) { return }
    $winTz = $tzMap[$c]
    $tzutil = Join-Path $env:SystemRoot "System32\tzutil.exe"
    try {
        $p = Start-Process -FilePath $tzutil -ArgumentList "/s `"$winTz`"" -Verb RunAs -WindowStyle Hidden -PassThru -Wait
        if ($p.ExitCode -eq 0) {
            Write-Host "  [成功] 系统时区已切换为: $winTz" -ForegroundColor Green
        } else {
            Write-Host "  [失败] tzutil 退出码: $($p.ExitCode)" -ForegroundColor Red
        }
    } catch {
        Write-Host "  [已取消或失败] $($_.Exception.Message)" -ForegroundColor Yellow
    }
}

while ($true) {
    Show-CatEaccMenuBanner
    $choice = (Read-Host "  请选择功能 [0-8]").Trim()
    switch ($choice) {
        "1" {
            Write-Host ""
            $running = Get-Process -Name "ZeroLeak" -ErrorAction SilentlyContinue
            if ($running) {
                Write-Host "  检测到旧版 ZeroLeak.exe 正在运行，正在关闭以便更新..." -ForegroundColor Yellow
                $running | Stop-Process -Force -ErrorAction SilentlyContinue
                Start-Sleep -Milliseconds 500
            }
            Write-Host "  正在下载最新 ZeroLeak.exe 到桌面..." -ForegroundColor Cyan
            Invoke-WebRequest -Uri "https://github.com/CatEacc/ZeroLeak/releases/latest/download/ZeroLeak.exe" -OutFile $ExeDesktop -UseBasicParsing
            Write-Host "  [完成] 已保存到 $ExeDesktop，正在启动..." -ForegroundColor Green
            Start-Process -FilePath $ExeDesktop
            Read-Host "  按回车返回菜单"
        }
        "2" {
            Write-Host ""
            Sync-DockerSandboxFiles -TargetDir $SandboxDir
            Invoke-BatScript -BatPath (Join-Path $SandboxDir "start.bat")
        }
        "3" {
            Write-Host ""
            Sync-DockerSandboxFiles -TargetDir $DesktopDir -DesktopMode
            Invoke-BatScript -BatPath (Join-Path $DesktopDir "start.bat")
        }
        "4" {
            Write-Host ""
            $targetDir = Select-DeployedDockerDir
            if (-not (Test-Path (Join-Path $targetDir "verify.bat"))) {
                Sync-DockerSandboxFiles -TargetDir $SandboxDir
                $targetDir = $SandboxDir
            }
            Invoke-BatScript -BatPath (Join-Path $targetDir "verify.bat")
        }
        "5" {
            Write-Host ""
            $targetDir = Select-DeployedDockerDir
            if (-not (Test-Path (Join-Path $targetDir "docker-compose.yml"))) {
                Sync-DockerSandboxFiles -TargetDir $SandboxDir
                $targetDir = $SandboxDir
            }
            Push-Location $targetDir
            if (Test-Path (Join-Path $targetDir "desktop\Dockerfile")) {
                Write-Host "  正在拉取最新底座并重建全能桌面镜像..." -ForegroundColor Cyan
                docker compose build --pull claude-box
            } else {
                Write-Host "  正在拉取最新 Chromium 浏览器内核..." -ForegroundColor Cyan
                docker compose pull claude-box
            }
            docker compose up -d --force-recreate
            Pop-Location
            Read-Host "  按回车返回菜单"
        }
        "6" {
            Write-Host ""
            $targetDir = Select-DeployedDockerDir
            if (Test-Path (Join-Path $targetDir "stop.bat")) {
                Invoke-BatScript -BatPath (Join-Path $targetDir "stop.bat")
            } else {
                Write-Host "  未检测到已部署的 Docker 沙箱目录 ($targetDir)。" -ForegroundColor Yellow
                Read-Host "  按回车返回菜单"
            }
        }
        "7" {
            Write-Host ""
            $idx = 2
            while (Test-Path (Join-Path $HOME "ZeroLeak\claude-sandbox-$idx")) { $idx++ }
            $newDir = Join-Path $HOME "ZeroLeak\claude-sandbox-$idx"
            Sync-DockerSandboxFiles -TargetDir $newDir
            Write-Host "  已创建独立多开目录：$newDir（启动时请选不同端口，例如 $(3000 + $idx - 1)）" -ForegroundColor Green
            Invoke-BatScript -BatPath (Join-Path $newDir "start.bat")
        }
        "8" {
            Invoke-TimeZoneMenu
            Read-Host "  按回车返回菜单"
        }
        "0" {
            break
        }
        default {
            Write-Host "  无效选项，请输入 0-8。" -ForegroundColor Yellow
            Start-Sleep -Seconds 1
        }
    }
    if ($choice -eq "0") { break }
}
