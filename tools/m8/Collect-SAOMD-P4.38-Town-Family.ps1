param(
 [string]$Serial="127.0.0.1:5595",
 [string]$Adb="C:\\Users\\chio1\\Downloads\\SAOMD-ADB-20260924-175149\\platform-tools\\adb.exe",
 [int]$Seconds=120,
 [string]$Output=("SAOMD-P4.38-Town-Family-"+(Get-Date -Format "yyyyMMdd-HHmmss")+".log")
)
$ErrorActionPreference="Stop"
function StopNow([string]$m){Write-Host "STOP: $m";exit 1}
if(!(Test-Path $Adb)){StopNow "ADB not found: $Adb"}
$state=(& $Adb -s $Serial get-state 2>$null|Out-String).Trim()
if($state-ne"device"){StopNow "BlueStacks $Serial is not connected"}
& $Adb -s $Serial logcat -c
Write-Host "PASS: logcat cleared. P4.38 collector is READ-ONLY."
Write-Host "ACTION: Open SAOMD, enter Town, walk left/right, leave Town once, return, then walk again."
Start-Sleep -Seconds $Seconds
$raw=& $Adb -s $Serial logcat -d -v threadtime
$lines=@($raw|Where-Object{$_ -match "SAOMD_TOWN_P438"})
$lines|Set-Content -Encoding UTF8 $Output
if($lines.Count-lt 2){StopNow "No useful P4.38 evidence captured. File kept: $Output"}
if(@($lines|Where-Object{$_ -match "town-family-probe-armed"}).Count-lt 1){StopNow "P4.38 probe did not arm. File kept: $Output"}
$hits=@($lines|Where-Object{$_ -match "town-family-hit"}).Count
if($hits-lt 1){StopNow "Probe armed but no Town family hit was captured. File kept: $Output"}
Write-Host "PASS: P4.38 read-only Town-family evidence captured. hits=$hits"
Write-Host "PASS: ZERO installation/backend/wallet/ownership/story changes."
Write-Host "OUTPUT: $Output"
