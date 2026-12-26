$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$csc = "C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if (-not (Test-Path $csc)) { throw "Missing .NET Framework 4.8 csc.exe at $csc" }

$dist = Join-Path $root "dist"
New-Item -ItemType Directory -Force -Path $dist | Out-Null

# 1. Syntax check embedded UI JavaScript with node --check (if node available)
$uiPath = Join-Path $root "src\ui\index.html"
if (Get-Command node -ErrorAction SilentlyContinue) {
    $html = Get-Content $uiPath -Raw -Encoding UTF8
    if ($html -match '(?s)<script>(.*?)</script>') {
        $tmpJs = Join-Path $dist "_check_ui.js"
        [IO.File]::WriteAllText($tmpJs, $Matches[1], (New-Object Text.UTF8Encoding($false)))
        & node --check $tmpJs
        $nodeRc = $LASTEXITCODE
        Remove-Item $tmpJs -Force
        if ($nodeRc -ne 0) { throw "UI JavaScript syntax check failed with exit code $nodeRc" }
        Write-Host "[OK] UI JavaScript syntax check passed (node --check)" -ForegroundColor Green
    }
}

# 2. Compile single-file native ZeroLeak.exe
$outExe = Join-Path $dist "ZeroLeak.exe"
$srcCs = Join-Path $root "src\ZeroLeak.cs"
$icoPath = Join-Path $root "src\zeroleak.ico"
$cscArgs = @(
    "/nologo",
    "/target:winexe",
    "/platform:x64",
    "/optimize+",
    "/utf8output",
    "/out:$outExe",
    "/resource:$uiPath,index.html",
    "/r:System.dll",
    "/r:System.Drawing.dll",
    "/r:System.Windows.Forms.dll",
    "/r:System.Web.Extensions.dll"
)
if (Test-Path $icoPath) {
    $cscArgs += "/win32icon:$icoPath"
}
$cscArgs += $srcCs
& $csc @cscArgs
if ($LASTEXITCODE -ne 0) { throw "csc.exe build failed with exit code $LASTEXITCODE" }

$hash = (Get-FileHash $outExe -Algorithm SHA256).Hash
$kb = [math]::Round((Get-Item $outExe).Length / 1KB, 1)
Write-Host "[OK] Built $outExe ($kb KB)" -ForegroundColor Green
Write-Host "     SHA256: $hash" -ForegroundColor Cyan
