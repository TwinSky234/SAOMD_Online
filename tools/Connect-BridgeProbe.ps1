param(
    [Parameter(Mandatory=$true)][string]$TokenFile,
    [string]$Serial = '127.0.0.1:5555',
    [string]$Adb = "$env:ProgramFiles\BlueStacks_nxt\HD-Adb.exe",
    [string]$Python = 'python',
    [string]$Output = 'client-capture.jsonl',
    [ValidateRange(10,1800)][int]$Seconds = 180,
    [string]$StopFile = '',
    [switch]$NativeCodecTest,
    [switch]$ScoutPreview,
    [switch]$ScoutResultPreview,
    [switch]$LiveScout,
    [switch]$BannerArtPreview,
    [ValidateRange(0,1000)][int]$ArtPage = 0,
    [string]$JournalFile = 'scout-live-journal.sqlite'
)
$ErrorActionPreference = 'Stop'
if ($ArtPage -gt 0 -and -not $LiveScout) { $BannerArtPreview = $true }
if ($BannerArtPreview -and ($LiveScout -or $ScoutResultPreview)) { throw 'Artwork preview cannot be combined with draw modes.' }
if ($BannerArtPreview) { $ScoutPreview = $true }
if ($LiveScout -and $ScoutResultPreview) { throw 'Choose live Scout or fixed preview, not both.' }
if ($ScoutResultPreview -or $LiveScout) { $ScoutPreview = $true }
if (-not (Test-Path -LiteralPath $Adb)) { throw 'BlueStacks ADB executable was not found.' }
if (-not (Test-Path -LiteralPath $TokenFile)) { throw 'Gadget token file was not found.' }
if (Test-Path -LiteralPath $Output) { throw 'Choose a new capture output path.' }
if (-not $StopFile) { $StopFile = "$Output.stop" }
if (Test-Path -LiteralPath $StopFile) { throw 'Stop file already exists; choose a new capture output or StopFile path.' }
& $Adb connect $Serial
if ($LASTEXITCODE -ne 0) { throw 'ADB connection failed.' }
& $Adb -s $Serial forward --no-rebind tcp:27042 tcp:27042
if ($LASTEXITCODE -ne 0) { throw 'Port 27042 is already forwarded or unavailable; no existing mapping was changed.' }
try {
    if ($ScoutPreview) {
        & $Adb -s $Serial shell am force-stop com.bandainamcoent.saomdeu
        if ($LASTEXITCODE -ne 0) { throw 'Could not stop the test app before preview startup.' }
        if ($LiveScout) {
            Write-Host 'Live Scout restarts the test app. Each Personal Scout confirmation can spend backend diamonds.'
            if ($ArtPage -gt 0) { Write-Host "Original-art gallery page $ArtPage is visible too; gallery entries are view-only." }
        }
        else { Write-Host 'Preview mode restarts the app on the selected instance. Backend draws are disabled.' }
    }
    Write-Host 'Start the diagnostic test app in the selected test instance. No APK installation is performed.'
    Read-Host 'Press Enter once the test app is waiting at launch'
    $captureOptions = @()
    if ($ScoutPreview) { $captureOptions += '--scout-preview' }
    if ($ScoutResultPreview) { $captureOptions += '--scout-result-preview' }
    if ($LiveScout) { $captureOptions += @('--live-scout', '--journal-file', $JournalFile, '--device-profile', $Serial) }
    if ($ArtPage -gt 0) { $captureOptions += @('--art-page', [string]$ArtPage) }
    if ($BannerArtPreview) { $captureOptions += '--banner-art-preview' }
    if ($NativeCodecTest) { $captureOptions += '--native-codec-test' }
    & $Python -m tools.capture_client --gadget --remote 127.0.0.1:27042 --token-file $TokenFile --output $Output --seconds $Seconds --stop-file $StopFile @captureOptions
    if ($LASTEXITCODE -ne 0) { throw 'Diagnostic connection failed; see the error above.' }
} finally {
    if ($ScoutPreview) { & $Adb -s $Serial shell am force-stop com.bandainamcoent.saomdeu }
    & $Adb -s $Serial forward --remove tcp:27042
}
