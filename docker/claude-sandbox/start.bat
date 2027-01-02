@echo off
chcp 65001 >nul
set "BAT_FILE=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$c=[System.IO.File]::ReadAllText($env:BAT_FILE,[System.Text.Encoding]::UTF8); $i=$c.LastIndexOf('#__PS_START__'); if($i -lt 0){exit 1}; Invoke-Expression $c.Substring($i)"
exit /b %errorlevel%
#__PS_START__
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$Host.UI.RawUI.WindowTitle = "Claude 双容器零泄露隔离沙箱 - 一键启动 (CatEacc)"

$workDir = Split-Path -Parent $env:BAT_FILE
Set-Location -LiteralPath $workDir

foreach ($vName in @("COMPOSE_FILE", "COMPOSE_PROJECT_NAME", "VLESS_URI", "PROXY_HOST", "PROXY_PORT", "SANDBOX_UI_PORT", "SANDBOX_TZ")) {
    Remove-Item "Env:$vName" -ErrorAction SilentlyContinue
}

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
    Write-Host "  $e[1;38;2;57;208;216m猫e/acc (CatEacc)$rs $e[38;2;220;228;238m- ZeroLeak Docker 双容器物理断网锁一键启动$rs $e[1;38;2;245;197;66mv1.1.4$rs"
    Write-Host $hr
    Write-Host "  $e[38;2;121;192;255mGitHub:  $rs$e[38;2;88;166;255mhttps://github.com/CatEacc/ZeroLeak$rs"
    Write-Host "  $e[38;2;121;192;255mChannel: $rs$e[38;2;88;166;255mhttps://t.me/CatCryptoMaster$rs"
    Write-Host $hr
    Write-Host ""
}

try { $Host.UI.RawUI.BackgroundColor = "Black"; Clear-Host } catch {}
Show-CatEaccBanner

function Add-DockerToPath {
    foreach ($dir in @("D:\Docker\Program\resources\bin", "C:\Program Files\Docker\Docker\resources\bin")) {
        if ((Test-Path (Join-Path $dir "docker.exe")) -and ($env:PATH -notlike "*$dir*")) {
            $env:PATH = "$dir;$env:PATH"
        }
    }
}

function Find-DockerDesktopExe {
    $exeCandidates = @(
        "D:\Docker\Program\Docker Desktop.exe",
        "C:\Program Files\Docker\Docker\Docker Desktop.exe",
        (Join-Path $env:ProgramFiles "Docker\Docker\Docker Desktop.exe")
    )
    foreach ($p in $exeCandidates) {
        if ($p -and (Test-Path $p)) { return $p }
    }
    return $null
}

Add-DockerToPath
if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    Write-Host "[未检测到 Docker Desktop] 本模式需要免费的 Docker Desktop 运行环境。" -ForegroundColor Yellow
    $hasD = Test-Path "D:\"
    $installHint = if ($hasD) { "D:\Docker（不占 C 盘）" } else { "C:\Program Files\Docker" }
    $ans = (Read-Host "是否现在一键自动下载并安装到 $installHint？[回车确认 / 输入 n 取消]").Trim().ToLower()
    if ($ans -eq "n" -or $ans -eq "no") {
        Write-Host "已取消自动安装。可随时到 https://www.docker.com/products/docker-desktop/ 手动下载。" -ForegroundColor Gray
        Read-Host "按回车键退出"
        exit 1
    }
    $customArgs = if ($hasD) {
        'install --accept-license --installation-dir=D:\Docker\Program --wsl-default-data-root=D:\Docker\Data'
    } else {
        'install --accept-license'
    }
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        Write-Host "[自动安装] 正在调用 winget 安装 Docker Desktop（会弹一次 UAC 授权，请点是）..." -ForegroundColor Cyan
        $wArgs = "install -e --id Docker.DockerDesktop --accept-package-agreements --accept-source-agreements --custom `"$customArgs`""
        try {
            $wp = Start-Process -FilePath "winget.exe" -ArgumentList $wArgs -Verb RunAs -PassThru -Wait
        } catch {
            Write-Host "[已取消 UAC 或调用失败] $($_.Exception.Message)" -ForegroundColor Red
            Read-Host "按回车键退出"
            exit 1
        }
    } else {
        $installer = Join-Path $env:TEMP "DockerDesktopInstaller.exe"
        Write-Host "[自动下载] 正在下载官方 Docker Desktop 安装包..." -ForegroundColor Cyan
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -Uri "https://desktop.docker.com/win/main/amd64/Docker%20Desktop%20Installer.exe" -OutFile $installer -UseBasicParsing
        Write-Host "[自动安装] 正在运行官方安装程序（请按提示点是）..." -ForegroundColor Cyan
        Start-Process -FilePath $installer -ArgumentList $customArgs -Verb RunAs -Wait
    }
    Add-DockerToPath
    if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
        Write-Host "[提示] Docker Desktop 已安装完成。如首次启用了 WSL2，请重启电脑后再运行一次本脚本即可秒开。" -ForegroundColor Yellow
        Read-Host "按回车键退出"
        exit 0
    }
    Write-Host "[完成] Docker Desktop 安装成功！" -ForegroundColor Green
}

if (-not (Get-Service -Name "vmcompute" -ErrorAction SilentlyContinue)) {
    Write-Host "[未启用虚拟机平台] Docker Desktop 依赖 Windows 虚拟机平台 (WSL2)，当前电脑尚未开启。" -ForegroundColor Yellow
    $vAns = (Read-Host "是否现在一键自动开启 WSL2 与虚拟机平台（会弹一次 UAC 授权，完成后需重启电脑）？[回车确认 / 输入 n 取消]").Trim().ToLower()
    if ($vAns -ne "n" -and $vAns -ne "no") {
        Write-Host "[自动开启] 正在启用 Microsoft-Windows-Subsystem-Linux 与 VirtualMachinePlatform..." -ForegroundColor Cyan
        $enableCmd = 'dism.exe /online /enable-feature /featurename:Microsoft-Windows-Subsystem-Linux /all /norestart; dism.exe /online /enable-feature /featurename:VirtualMachinePlatform /all /norestart; exit $LASTEXITCODE'
        try {
            $ep = Start-Process -FilePath "powershell.exe" -ArgumentList "-NoProfile -ExecutionPolicy Bypass -Command `"$enableCmd`"" -Verb RunAs -PassThru -Wait
            if ($ep.ExitCode -eq 0 -or $ep.ExitCode -eq 3010) {
                Write-Host ""
                Write-Host "[完成] 已成功开启 WSL2 与虚拟机平台！" -ForegroundColor Green
                Write-Host "请先重启一次电脑使系统功能生效，重启后再运行一键菜单选 [2] 即可自动启动 Docker。" -ForegroundColor Yellow
            } else {
                Write-Host "[提示] 系统返回码 $($ep.ExitCode)，如已开启请重启电脑，或在 BIOS 中确认已开启 CPU 虚拟化 (VT-x / SVM)。" -ForegroundColor Yellow
            }
        } catch {
            Write-Host "[已取消或失败] $($_.Exception.Message)" -ForegroundColor Red
        }
        Read-Host "按回车键退出"
        exit 0
    }
}

Write-Host "正在检测 Docker 引擎状态..." -ForegroundColor DarkGray
$null = (docker info 2>&1)
if ($LASTEXITCODE -ne 0) {
    $ddExe = Find-DockerDesktopExe
    if ($ddExe) {
        Write-Host "[自动启动] 检测到 Docker 未运行，正在为你自动拉起 Docker Desktop..." -ForegroundColor Cyan
        Start-Process -FilePath $ddExe
        $ready = $false
        for ($sec = 3; $sec -le 90; $sec += 3) {
            Start-Sleep -Seconds 3
            $null = (docker info 2>&1)
            if ($LASTEXITCODE -eq 0) {
                $ready = $true
                break
            }
            Write-Host ("  正在等待 Docker 引擎就绪... ({0}s / 90s)" -f $sec) -ForegroundColor DarkGray
        }
        if (-not $ready) {
            Write-Host "[超时] 等待 90 秒后 Docker 仍未就绪，请检查 Docker Desktop 窗口是否弹出首次协议或提示重启。" -ForegroundColor Yellow
            Read-Host "按回车键退出"
            exit 1
        }
        Write-Host "[就绪] Docker 引擎已启动，继续部署沙箱！" -ForegroundColor Green
        Write-Host ""
    } else {
        Write-Host "[Docker 未运行] 请先打开桌面上的 Docker Desktop，等左下角状态变绿后再运行。" -ForegroundColor Yellow
        Read-Host "按回车键退出"
        exit 1
    }
}

$envPath = Join-Path $workDir ".env"
$hasBaseCompose = Test-Path (Join-Path $workDir "docker-compose.yml")
$hasDesktopCompose = Test-Path (Join-Path $workDir "docker-compose.desktop.yml")
$bothCompose = $hasBaseCompose -and $hasDesktopCompose
$existingLines = @()
$existingComposeFile = ""
if (Test-Path $envPath) {
    $existingLines = @(Get-Content -LiteralPath $envPath -Encoding UTF8)
    $cfLine = $existingLines | Where-Object { $_ -match '^COMPOSE_FILE=' } | Select-Object -First 1
    if ($cfLine) {
        $existingComposeFile = ($cfLine -replace '^COMPOSE_FILE=', '').Trim().Trim("'").Trim('"')
    }
}

function Select-SandboxTier([string]$DefaultChoice = "1") {
    Write-Host "请选择要启动的隔离沙箱形态：" -ForegroundColor White
    Write-Host "  [1] 模式 B：轻量纯浏览器 (默认推荐，端口 3000)"
    Write-Host "  [2] 模式 C：全能 Linux 桌面 (端口 3001，建议 16GB+ 内存)"
    $sel = $DefaultChoice
    if ([Environment]::UserInteractive -and -not [Console]::IsInputRedirected) {
        $inVal = Read-Host "请输入编号 (直接回车默认 $DefaultChoice)"
        if (-not [string]::IsNullOrWhiteSpace($inVal)) { $sel = $inVal.Trim() }
    }
    Write-Host ""
    return ($sel -eq "2")
}

$isDesktop = $false
$composeFileVal = "docker-compose.yml"
$tierPrompted = $false

if ($bothCompose) {
    if ($existingComposeFile -eq "docker-compose.desktop.yml") {
        $isDesktop = $true
        $composeFileVal = "docker-compose.desktop.yml"
    } elseif ($existingComposeFile -eq "docker-compose.yml") {
        $isDesktop = $false
        $composeFileVal = "docker-compose.yml"
    } else {
        $isDesktop = Select-SandboxTier "1"
        $composeFileVal = if ($isDesktop) { "docker-compose.desktop.yml" } else { "docker-compose.yml" }
        $tierPrompted = $true
    }
} else {
    $isDesktop = Test-Path (Join-Path $workDir "desktop\Dockerfile")
    $composeFileVal = if ($hasBaseCompose) { "docker-compose.yml" } else { "docker-compose.desktop.yml" }
}

$defaultPort = if ($isDesktop) { "3001" } else { "3000" }
$reuseEnv = $false
$updateBrowser = $false
$uiPort = $defaultPort

$baseImg = if ($isDesktop) { "lscr.io/linuxserver/webtop:ubuntu-xfce" } else { "lscr.io/linuxserver/chromium:latest" }
$imgCreatedRaw = (docker image inspect $baseImg --format "{{.Created}}" 2>$null)
$imgAgeDays = -1
if ($imgCreatedRaw) {
    try {
        $createdUtc = [DateTime]::Parse($imgCreatedRaw.Trim(), [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::AdjustToUniversal)
        $imgAgeDays = [int][Math]::Floor(([DateTime]::UtcNow - $createdUtc).TotalDays)
    } catch {}
}

if (Test-Path $envPath) {
    $existingPortLine = $existingLines | Where-Object { $_ -match '^SANDBOX_UI_PORT=' } | Select-Object -First 1
    if ($existingPortLine) {
        $parsedPort = ($existingPortLine -replace '^SANDBOX_UI_PORT=', '').Trim().Trim("'").Trim('"')
        if ($parsedPort -match '^\d+$') { $uiPort = $parsedPort }
    }
    $tierLabel = if ($isDesktop) { "模式 C 全能桌面" } else { "模式 B 轻量浏览器" }
    Write-Host "检测到本目录已有 .env 配置（$tierLabel | 本地入口端口: $uiPort）。" -ForegroundColor Green
    if ($imgAgeDays -ge 30) {
        Write-Host "[提醒] 浏览器内核镜像已 $imgAgeDays 天未更新，建议输入 u 回车更新最新内核。" -ForegroundColor Yellow
    }
    $reuseChoice = ""
    if ([Environment]::UserInteractive -and -not [Console]::IsInputRedirected) {
        $reuseChoice = (Read-Host "直接回车秒开，输入 r 重新配置，输入 u 更新浏览器内核并启动").Trim().ToLower()
    }
    if ($reuseChoice -eq 'u') {
        $reuseEnv = $true
        $updateBrowser = $true
    } elseif ($reuseChoice -ne 'r') {
        $reuseEnv = $true
    }
    Write-Host ""
    if ($reuseEnv -and -not $existingComposeFile) {
        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        $updatedEnv = (@("COMPOSE_FILE=$composeFileVal") + ($existingLines | Where-Object { $_ -notmatch '^COMPOSE_FILE=' })) -join "`n"
        [System.IO.File]::WriteAllText($envPath, $updatedEnv.TrimEnd() + "`n", $utf8NoBom)
    }
}

if (-not $reuseEnv) {
    if ($bothCompose -and -not $tierPrompted) {
        $defTier = if ($isDesktop) { "2" } else { "1" }
        $isDesktop = Select-SandboxTier $defTier
        $composeFileVal = if ($isDesktop) { "docker-compose.desktop.yml" } else { "docker-compose.yml" }
        $defaultPort = if ($isDesktop) { "3001" } else { "3000" }
    }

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

    $portInput = (Read-Host "请输入本地访问网页端口 (直接回车默认 $defaultPort)").Trim()
    $uiPort = if ([string]::IsNullOrWhiteSpace($portInput)) { $defaultPort } else { $portInput }

    $tzInput = (Read-Host "请输入隔离容器锁定时区 (直接回车默认 America/Los_Angeles)").Trim()
    $sbTz = if ([string]::IsNullOrWhiteSpace($tzInput)) { "America/Los_Angeles" } else { $tzInput }

    $dirSlug = ((Split-Path -Leaf $workDir).ToLower() -replace '[^a-z0-9_-]', '-').Trim('-')
    if ([string]::IsNullOrWhiteSpace($dirSlug)) { $dirSlug = "sandbox" }
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $pathHash = ([System.BitConverter]::ToString($sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($workDir.ToLower()))).Replace("-", "").ToLower()).Substring(0, 6)
    $modeTag = if ($isDesktop) { "c" } else { "b" }
    $projName = "zeroleak-$modeTag-$dirSlug-$pathHash"

    $safeUri = $vUri.Replace("'", "")
    $envContent = @(
        "COMPOSE_FILE=$composeFileVal"
        "COMPOSE_PROJECT_NAME=$projName"
        "VLESS_URI='$safeUri'"
        "PROXY_HOST=host.docker.internal"
        "PROXY_PORT=$pPort"
        "SANDBOX_UI_PORT=$uiPort"
        "SANDBOX_TZ=$sbTz"
    ) -join "`n"
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($envPath, $envContent + "`n", $utf8NoBom)
}

if ($isDesktop) {
    New-Item -ItemType Directory -Force -Path (Join-Path $workDir "workspace") | Out-Null
}

foreach ($vName in @("COMPOSE_FILE", "COMPOSE_PROJECT_NAME", "VLESS_URI", "PROXY_HOST", "PROXY_PORT", "SANDBOX_UI_PORT", "SANDBOX_TZ")) {
    Remove-Item "Env:$vName" -ErrorAction SilentlyContinue
}

if ($updateBrowser) {
    if ($isDesktop) {
        Write-Host "[0/2] 正在拉取最新底座并重建全能桌面镜像 (claude-box)..." -ForegroundColor Cyan
        docker compose build --pull claude-box
        if ($LASTEXITCODE -ne 0) {
            Write-Host "[提示] 重建失败（可能未配置 Docker 代理），继续使用本地镜像启动..." -ForegroundColor Yellow
        }
    } else {
        Write-Host "[0/2] 正在拉取最新浏览器内核镜像 (claude-box)..." -ForegroundColor Cyan
        docker compose pull claude-box
        if ($LASTEXITCODE -ne 0) {
            Write-Host "[提示] 镜像拉取失败（可能未配置 Docker 代理），继续使用本地镜像启动..." -ForegroundColor Yellow
        }
    }
}

Write-Host ""
if ($isDesktop) {
    Write-Host "[提示] 模式 C（全能桌面）首次构建约需 5~7 分钟（镜像约 5~6 GB，建议 16 GB+ 内存），后续启动秒开。" -ForegroundColor Yellow
}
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

$appBrowser = @(
    (Join-Path $env:ProgramFiles "Google\Chrome\Application\chrome.exe"),
    (Join-Path ${env:ProgramFiles(x86)} "Google\Chrome\Application\chrome.exe"),
    (Join-Path $env:LOCALAPPDATA "Google\Chrome\Application\chrome.exe"),
    (Join-Path ${env:ProgramFiles(x86)} "Microsoft\Edge\Application\msedge.exe"),
    (Join-Path $env:ProgramFiles "Microsoft\Edge\Application\msedge.exe")
) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1

if ($appBrowser) {
    Start-Process -FilePath $appBrowser -ArgumentList "--app=$targetUrl"
} else {
    Start-Process $targetUrl
}
Read-Host "沙箱已在后台运行，按回车键关闭本窗口"
