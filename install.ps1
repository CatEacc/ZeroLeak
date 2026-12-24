# ZeroLeak Windows One-Line Launcher (CatEacc) - Pure ASCII UTF-8 bootstrap for PowerShell 5.1+
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$wc = New-Object System.Net.WebClient
$wc.Encoding = [System.Text.Encoding]::UTF8
$ts = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
Invoke-Expression ($wc.DownloadString("https://raw.githubusercontent.com/CatEacc/ZeroLeak/main/scripts/menu.ps1?t=$ts"))