# ZeroLeak Windows 一键总控菜单 (CatEacc)
# Usage: irm https://raw.githubusercontent.com/CatEacc/ZeroLeak/main/install.ps1 | iex

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$Version = "v1.1.4"
$RawBase = "https://raw.githubusercontent.com/CatEacc/ZeroLeak/main"
$SandboxDir = Join-Path $HOME "ZeroLeak\claude-sandbox"
$DesktopDir = Join-Path $HOME "ZeroLeak\claude-desktop"
$DesktopPath = [Environment]::GetFolderPath('Desktop')
if ([string]::IsNullOrWhiteSpace($DesktopPath)) { $DesktopPath = Join-Path $HOME "Desktop" }
$ExeDesktop = Join-Path $DesktopPath "ZeroLeak.exe"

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
    $cGreen  = "$e[38;5;46m"
    $cWhite  = "$e[1;97m"
    $cCyan   = "$e[38;5;51m"
    $cYellow = "$e[38;5;220m"
    $cPink   = "$e[38;5;205m"
    $cOrange = "$e[38;5;208m"
    $cSky    = "$e[38;5;117m"
    $cDim    = "$e[38;5;245m"
    Write-Host ""
    Write-Host "  ${cWhite}请选择部署 / 运维方案：$rs"
    Write-Host "  ${cGreen}[1]$rs ${cWhite}模式 A：ZeroLeak.exe 轻量单文件$rs ${cCyan}* 推荐 · 114KB 免 Docker · 6项体检 + 独立浏览器$rs"
    Write-Host "  ${cGreen}[2]$rs ${cWhite}模式 B：Docker 轻量纯浏览器$rs ${cYellow}· 双容器物理断网锁 · 端口 3000 · 省内存$rs"
    Write-Host "  ${cGreen}[3]$rs ${cWhite}模式 C：Docker 全能 Linux 桌面$rs ${cPink}· Chrome + 官方 Claude Desktop + Claude Code · 建议 16GB+ 内存$rs"
    Write-Host "  ${cGreen}[4]$rs ${cWhite}运行 Docker 断网锁 5 项一键验收$rs ${cCyan}· verify.bat 只读验真$rs"
    Write-Host "  ${cGreen}[5]$rs ${cWhite}升级 Docker 隔离内核 / 重建桌面镜像$rs ${cOrange}· 拉取最新底座与浏览器$rs"
    Write-Host "  ${cGreen}[6]$rs ${cWhite}停止 Docker 沙箱$rs ${cDim}· 释放内存并保留登录 Cookie$rs"
    Write-Host "  ${cGreen}[7]$rs ${cWhite}一键多开第 2 套 Docker 沙箱$rs ${cSky}· 独立文件夹与端口不串号$rs"
    Write-Host "  ${cGreen}[8]$rs ${cWhite}一键同步 / 恢复 Windows 系统时区$rs ${cSky}· 美西/美东/台湾/日本/北京时间$rs"
    Write-Host "  ${cGreen}[9]$rs ${cWhite}封号重生：清空 Docker 浏览器登录卷$rs ${cOrange}· 清除 __Host-ant_trusted_device 防连坐（保留 workspace 代码）$rs"
    Write-Host "  ${cDim}[0] 退出$rs"
    Write-Host ""
}

function Sync-DockerSandboxFiles {
    param(
        [string]$TargetDir,
        [switch]$DesktopMode
    )
    $syncTmp = "$TargetDir.sync_tmp"
    if (Test-Path -LiteralPath $syncTmp) {
        Remove-Item -LiteralPath $syncTmp -Recurse -Force -ErrorAction SilentlyContinue
    }
    $files = @(
        "start.bat",
        "verify.bat",
        "stop.bat",
        "assets/favicon.ico",
        "assets/icon.png",
        "chromium-policies/managed_policies.json",
        "proxy-gate/Dockerfile",
        "proxy-gate/entrypoint.sh",
        "proxy-gate/vless_to_xray.py"
    )
    if ($DesktopMode) {
        $files += @("desktop/Dockerfile", "desktop/init-desktop.sh")
    } else {
        $files += "docker-compose.yml"
    }
    $label = if ($DesktopMode) { "模式 C（全能 Linux 桌面）" } else { "模式 B（轻量纯浏览器）" }
    Write-Host "  正在拉取最新 ${label} 文件到 $TargetDir ..." -ForegroundColor Cyan
    $ts = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    try {
        foreach ($sub in @("proxy-gate", "chromium-policies", "assets")) {
            New-Item -ItemType Directory -Force -Path (Join-Path $syncTmp $sub) | Out-Null
        }
        if ($DesktopMode) {
            New-Item -ItemType Directory -Force -Path (Join-Path $syncTmp "desktop") | Out-Null
        }
        foreach ($rel in $files) {
            $url = "$RawBase/docker/claude-sandbox/${rel}?t=$ts"
            $tmpDst = Join-Path $syncTmp ($rel -replace '/', '\')
            if ($rel -like "*.bat") {
                $resp = Invoke-WebRequest -Uri $url -TimeoutSec 30 -UseBasicParsing
                $txt = [System.Text.Encoding]::UTF8.GetString($resp.RawContentStream.ToArray())
                $txt = ($txt -replace "`r`n", "`n") -replace "`n", "`r`n"
                [System.IO.File]::WriteAllText($tmpDst, $txt, (New-Object System.Text.UTF8Encoding($false)))
            } else {
                Invoke-WebRequest -Uri $url -OutFile $tmpDst -TimeoutSec 30 -UseBasicParsing
            }
        }
        if ($DesktopMode) {
            $composeUrl = "$RawBase/docker/claude-sandbox/docker-compose.desktop.yml?t=$ts"
            Invoke-WebRequest -Uri $composeUrl -OutFile (Join-Path $syncTmp "docker-compose.yml") -TimeoutSec 30 -UseBasicParsing
        }

        foreach ($sub in @("proxy-gate", "chromium-policies", "assets")) {
            New-Item -ItemType Directory -Force -Path (Join-Path $TargetDir $sub) | Out-Null
        }
        if ($DesktopMode) {
            New-Item -ItemType Directory -Force -Path (Join-Path $TargetDir "desktop") | Out-Null
            New-Item -ItemType Directory -Force -Path (Join-Path $TargetDir "workspace") | Out-Null
        }
        $copyList = @($files)
        if ($DesktopMode) { $copyList += "docker-compose.yml" }
        foreach ($rel in $copyList) {
            $relWin = $rel -replace '/', '\'
            Copy-Item -LiteralPath (Join-Path $syncTmp $relWin) -Destination (Join-Path $TargetDir $relWin) -Force
        }
        Write-Host "  [完成] 文件已就绪。" -ForegroundColor Green
    } finally {
        if (Test-Path -LiteralPath $syncTmp) {
            Remove-Item -LiteralPath $syncTmp -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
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
    $rawContent = [System.IO.File]::ReadAllText($BatPath, [System.Text.Encoding]::UTF8)
    if ($rawContent.LastIndexOf('#__PS_START__') -lt 0) {
        Write-Host "  [错误] 脚本格式损坏（未找到 #__PS_START__ 入口标记）：$BatPath" -ForegroundColor Red
        Write-Host "  请重新运行菜单同步最新沙箱文件后再试。" -ForegroundColor Yellow
        Read-Host "  按回车返回菜单"
        return
    }
    $prevBat = $env:BAT_FILE
    $env:BAT_FILE = $BatPath
    try {
        $psExe = Join-Path $env:SystemRoot "System32\WindowsPowerShell\v1.0\powershell.exe"
        if (-not (Test-Path $psExe)) { $psExe = "powershell.exe" }
        $cmd = '$c=[System.IO.File]::ReadAllText($env:BAT_FILE,[System.Text.Encoding]::UTF8); $i=$c.LastIndexOf(''#__PS_START__''); if ($i -lt 0) { Write-Host ''  [错误] 脚本缺少 #__PS_START__ 标记'' -ForegroundColor Red; exit 1 }; Invoke-Expression $c.Substring($i)'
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
    $choice = (Read-Host "  请选择功能 [0-9]").Trim()
    switch ($choice) {
        "1" {
            Write-Host ""
            $running = Get-Process -Name "ZeroLeak" -ErrorAction SilentlyContinue
            if ($running) {
                Write-Host "  检测到旧版 ZeroLeak.exe 正在运行，正在关闭以便更新..." -ForegroundColor Yellow
                $running | Stop-Process -Force -ErrorAction SilentlyContinue
                $running | Wait-Process -Timeout 5 -ErrorAction SilentlyContinue
                Start-Sleep -Milliseconds 300
            }
            Write-Host "  正在下载最新 ZeroLeak.exe 到桌面..." -ForegroundColor Cyan
            $tmpExe = "$ExeDesktop.tmp"
            $bakExe = "$ExeDesktop.bak"
            try {
                Invoke-WebRequest -Uri "https://github.com/CatEacc/ZeroLeak/releases/latest/download/ZeroLeak.exe" -OutFile $tmpExe -TimeoutSec 60 -UseBasicParsing
                $resp = Invoke-WebRequest -Uri "https://github.com/CatEacc/ZeroLeak/releases/latest/download/SHA256SUMS.txt" -TimeoutSec 30 -UseBasicParsing
                $sums = [System.Text.Encoding]::UTF8.GetString($resp.RawContentStream.ToArray())
                $expectedHash = ""
                foreach ($line in ($sums -split "`r?`n")) {
                    if ($line -match '^\s*([0-9a-fA-F]{64})\s+\*?ZeroLeak\.exe\s*$') { $expectedHash = $Matches[1].ToLowerInvariant(); break }
                }
                if (-not $expectedHash) { throw "无法在 SHA256SUMS.txt 中解析 ZeroLeak.exe 校验值" }
                $actualHash = (Get-FileHash -Path $tmpExe -Algorithm SHA256).Hash.ToLowerInvariant()
                if ($actualHash -ne $expectedHash) { throw "SHA256 校验失败 (期望 $expectedHash，实际 $actualHash)" }

                $replaced = $false
                $replaceErr = $null
                for ($attempt = 1; $attempt -le 5; $attempt++) {
                    try {
                        if (Test-Path -LiteralPath $ExeDesktop) {
                            [System.IO.File]::Replace($tmpExe, $ExeDesktop, $bakExe, $true)
                            if (Test-Path -LiteralPath $bakExe) {
                                Remove-Item -LiteralPath $bakExe -Force -ErrorAction SilentlyContinue
                            }
                        } else {
                            Move-Item -LiteralPath $tmpExe -Destination $ExeDesktop -Force
                        }
                        $replaced = $true
                        break
                    } catch {
                        $replaceErr = $_
                        Start-Sleep -Milliseconds 400
                    }
                }
                if (-not $replaced) {
                    throw "无法写入桌面 ZeroLeak.exe（已保留旧版文件，可能被实时扫描或旧进程占用）: $($replaceErr.Exception.Message)"
                }
                Write-Host "  [完成] SHA256 校验通过，已保存到 $ExeDesktop，正在启动..." -ForegroundColor Green
                Start-Process -FilePath $ExeDesktop
            } catch {
                if (Test-Path -LiteralPath $tmpExe) { Remove-Item -LiteralPath $tmpExe -Force -ErrorAction SilentlyContinue }
                if (Test-Path -LiteralPath $bakExe) { Remove-Item -LiteralPath $bakExe -Force -ErrorAction SilentlyContinue }
                Write-Host "  [失败] 下载或校验 ZeroLeak.exe 出错: $($_.Exception.Message)" -ForegroundColor Red
            }
            Read-Host "  按回车返回菜单"
        }
        "2" {
            Write-Host ""
            try {
                Sync-DockerSandboxFiles -TargetDir $SandboxDir
                Invoke-BatScript -BatPath (Join-Path $SandboxDir "start.bat")
            } catch {
                Write-Host "  [失败] 拉取模式 B 沙箱文件出错: $($_.Exception.Message)" -ForegroundColor Red
                Read-Host "  按回车返回菜单"
            }
        }
        "3" {
            Write-Host ""
            try {
                Sync-DockerSandboxFiles -TargetDir $DesktopDir -DesktopMode
                Invoke-BatScript -BatPath (Join-Path $DesktopDir "start.bat")
            } catch {
                Write-Host "  [失败] 拉取模式 C 桌面沙箱文件出错: $($_.Exception.Message)" -ForegroundColor Red
                Read-Host "  按回车返回菜单"
            }
        }
        "4" {
            Write-Host ""
            $targetDir = Select-DeployedDockerDir
            try {
                if (-not (Test-Path (Join-Path $targetDir "verify.bat"))) {
                    if ($targetDir -eq $DesktopDir) {
                        Sync-DockerSandboxFiles -TargetDir $DesktopDir -DesktopMode
                    } else {
                        Sync-DockerSandboxFiles -TargetDir $targetDir
                    }
                }
                Invoke-BatScript -BatPath (Join-Path $targetDir "verify.bat")
            } catch {
                Write-Host "  [失败] 同步验收脚本出错: $($_.Exception.Message)" -ForegroundColor Red
                Read-Host "  按回车返回菜单"
            }
        }
        "5" {
            Write-Host ""
            $targetDir = Select-DeployedDockerDir
            try {
                if (-not (Test-Path (Join-Path $targetDir "docker-compose.yml"))) {
                    if ($targetDir -eq $DesktopDir) {
                        Sync-DockerSandboxFiles -TargetDir $DesktopDir -DesktopMode
                    } else {
                        Sync-DockerSandboxFiles -TargetDir $targetDir
                    }
                }
            } catch {
                Write-Host "  [失败] 同步沙箱文件出错: $($_.Exception.Message)" -ForegroundColor Red
                Read-Host "  按回车返回菜单"
                continue
            }
            Push-Location $targetDir
            foreach ($vName in @("COMPOSE_FILE", "COMPOSE_PROJECT_NAME", "VLESS_URI", "PROXY_HOST", "PROXY_PORT", "SANDBOX_UI_PORT", "SANDBOX_TZ")) {
                Remove-Item "Env:$vName" -ErrorAction SilentlyContinue
            }
            $updateOk = $true
            if (Test-Path (Join-Path $targetDir "desktop\Dockerfile")) {
                Write-Host "  正在拉取最新底座并重建全能桌面镜像..." -ForegroundColor Cyan
                docker compose build --pull claude-box
                if ($LASTEXITCODE -ne 0) {
                    Write-Host "  [失败] 全能桌面镜像构建失败 (exit $LASTEXITCODE)，已中止重建。" -ForegroundColor Red
                    $updateOk = $false
                }
            } else {
                Write-Host "  正在拉取最新 Chromium 浏览器内核..." -ForegroundColor Cyan
                docker compose pull claude-box
                if ($LASTEXITCODE -ne 0) {
                    Write-Host "  [失败] Chromium 镜像拉取失败 (exit $LASTEXITCODE)，已中止重建。" -ForegroundColor Red
                    $updateOk = $false
                }
            }
            if ($updateOk) {
                docker compose up -d --force-recreate
                if ($LASTEXITCODE -ne 0) {
                    Write-Host "  [失败] 容器重建启动失败 (exit $LASTEXITCODE)。" -ForegroundColor Red
                }
            }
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
            try {
                Sync-DockerSandboxFiles -TargetDir $newDir
                Write-Host "  已创建独立多开目录：$newDir（启动时请选不同端口，例如 $(3000 + $idx - 1)）" -ForegroundColor Green
                Invoke-BatScript -BatPath (Join-Path $newDir "start.bat")
            } catch {
                Write-Host "  [失败] 拉取多开目录文件出错: $($_.Exception.Message)" -ForegroundColor Red
                Read-Host "  按回车返回菜单"
            }
        }
        "8" {
            Invoke-TimeZoneMenu
            Read-Host "  按回车返回菜单"
        }
        "9" {
            Write-Host ""
            $targetDir = Select-DeployedDockerDir
            $composePath = Join-Path $targetDir "docker-compose.yml"
            if (-not (Test-Path $composePath)) {
                Write-Host "  未检测到已部署的 Docker 沙箱目录 ($targetDir)。" -ForegroundColor Yellow
                Read-Host "  按回车返回菜单"
                continue
            }
            if (Select-String -Path $composePath -Pattern "zeroleak_desktop_profile" -Quiet -ErrorAction SilentlyContinue) {
                Write-Host "  [拦截] 检测到 $targetDir 为模式 C（完整 Linux 桌面），其命名卷挂载了整个 /config（含桌面文件与个人配置）。" -ForegroundColor Yellow
                Write-Host "  为防止误删桌面个人文件，已禁止通过此入口执行整卷清空（docker compose down -v）。" -ForegroundColor Yellow
                Write-Host "  如需仅清浏览器登录态，请进入桌面后手动清理 Chrome 配置目录，或先备份个人文件后再自行重置卷。" -ForegroundColor Gray
                Read-Host "  按回车返回菜单"
                continue
            }
            Write-Host "  [提示] 将清除 $targetDir 的 Docker 浏览器登录卷（含 Cookie / __Host-ant_trusted_device / 缓存），本地 workspace 代码目录完全保留。" -ForegroundColor Yellow
            $confirm = (Read-Host "  确认清空请输 YES 回车（其他键取消）").Trim()
            if ($confirm -eq "YES") {
                Push-Location $targetDir
                foreach ($vName in @("COMPOSE_FILE", "COMPOSE_PROJECT_NAME", "VLESS_URI", "PROXY_HOST", "PROXY_PORT", "SANDBOX_UI_PORT", "SANDBOX_TZ")) {
                    Remove-Item "Env:$vName" -ErrorAction SilentlyContinue
                }
                docker compose down -v
                if ($LASTEXITCODE -eq 0) {
                    Write-Host "  [完成] 浏览器登录卷已彻底清空，下次启动即为全新零留痕环境。" -ForegroundColor Green
                } else {
                    Write-Host "  [失败] 清空失败 (exit $LASTEXITCODE)，请确认 Docker Desktop 正在运行。" -ForegroundColor Red
                }
                Pop-Location
            } else {
                Write-Host "  已取消操作。" -ForegroundColor Gray
            }
            Read-Host "  按回车返回菜单"
        }
        "0" {
            break
        }
        default {
            Write-Host "  无效选项，请输入 0-9。" -ForegroundColor Yellow
            Start-Sleep -Seconds 1
        }
    }
    if ($choice -eq "0") { break }
}
