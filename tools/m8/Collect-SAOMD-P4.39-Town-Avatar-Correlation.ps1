param(
    [string]$Serial="127.0.0.1:5595",
    [string]$Adb="C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe",
    [int]$Seconds=120,
    [string]$Output=("SAOMD-P4.39-Town-Avatar-Correlation-"+(Get-Date -Format "yyyyMMdd-HHmmss")+".log")
)

$ErrorActionPreference="Stop"

function StopNow([string]$Message) {
    Write-Host "STOP: $Message"
    exit 1
}

if (!(Test-Path $Adb)) {
    StopNow "ADB not found: $Adb"
}

$state = (& $Adb -s $Serial get-state 2>$null | Out-String).Trim()
if ($state -ne "device") {
    StopNow "BlueStacks $Serial is not connected"
}

& $Adb -s $Serial logcat -c

Write-Host "PASS: logcat cleared. P4.39 collector is READ-ONLY."
Write-Host "ACTION: Open SAOMD, enter Town, stand still 10 sec, walk left/right 20 sec, stand still 10 sec, leave Town once, return, then repeat movement."

Start-Sleep -Seconds $Seconds

$raw = & $Adb -s $Serial logcat -d -v threadtime
$lines = @($raw | Where-Object { $_ -match "SAOMD_TOWN_P439" })
$lines | Set-Content -Encoding UTF8 $Output

if (@($lines | Where-Object { $_ -match "town-avatar-correlation-armed" }).Count -lt 1) {
    StopNow "P4.39 probe did not arm. File kept: $Output"
}

$hits = @($lines | Where-Object { $_ -match '"event":"town-avatar-correlation"' }).Count
if ($hits -lt 1) {
    StopNow "Probe armed but no correlation hit captured. File kept: $Output"
}

Write-Host "PASS: P4.39 read-only Town avatar correlation captured. hits=$hits"
Write-Host "PASS: ZERO installation/backend/wallet/ownership/story changes."
Write-Host "OUTPUT: $Output"
