param(
 [string]$Serial="127.0.0.1:5555",
 [string]$Adb="C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe",
 [int]$Seconds=90,
 [string]$Output=("SAOMD-P4.37-Town-Avatar-"+(Get-Date -Format "yyyyMMdd-HHmmss")+".log")
)
$ErrorActionPreference="Stop"
function StopNow([string]$m){Write-Host "STOP: $m";exit 1}
if(!(Test-Path $Adb)){StopNow "ADB not found: $Adb"}
$state=(& $Adb -s $Serial get-state 2>$null|Out-String).Trim()
if($state-ne"device"){StopNow "BlueStacks $Serial is not connected"}
& $Adb -s $Serial logcat -c
Write-Host "PASS: logcat cleared. P4.37 collector is READ-ONLY."
Write-Host "ACTION: Open SAOMD, enter Town, walk left/right for about 20 seconds, then remain in Town."
Write-Host "Capturing $Seconds seconds..."
Start-Sleep -Seconds $Seconds
$raw=& $Adb -s $Serial logcat -d -v threadtime
$lines=@($raw|Where-Object{$_ -match "SAOMD_TOWN_P437"})
$lines|Set-Content -Encoding UTF8 $Output
if($lines.Count-lt 2){StopNow "No useful P4.37 Town-avatar evidence captured. File kept: $Output"}
$armed=@($lines|Where-Object{$_ -match "town-avatar-probe-armed"}).Count
$calls=@($lines|Where-Object{$_ -match "town-node-call"}).Count
$stacks=@($lines|Where-Object{$_ -match "town-avatar-stack"}).Count
if($armed-lt 1){StopNow "P4.37 probe did not arm. File kept: $Output"}
if($calls-lt 1 -or $stacks-lt 1){StopNow "Probe armed but Town movement/scene evidence is incomplete. File kept: $Output"}
Write-Host "PASS: P4.37 read-only Town-avatar evidence captured."
Write-Host "PASS: node calls=$calls unique stacks=$stacks"
Write-Host "PASS: ZERO installation/backend/wallet/ownership/story changes."
Write-Host "OUTPUT: $Output"
