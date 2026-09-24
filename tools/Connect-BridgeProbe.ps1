param(
    [Parameter(Mandatory=$true)][string]$TokenFile,
    [string]$Serial = '127.0.0.1:5555',
    [string]$Adb = "$env:ProgramFiles\BlueStacks_nxt\HD-Adb.exe",
    [string]$Python = 'python',
    [string]$Output = 'client-capture.jsonl',
    [ValidateRange(10,1800)][int]$Seconds = 180,
    [string]$StopFile = '',
    [switch]$NativeCodecTest
)
$ErrorActionPreference = 'Stop'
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
    Write-Host 'Start the diagnostic test app in the test instance. This script does not install or change the game.'
    Read-Host 'Press Enter once the test app is waiting at launch'
    $captureOptions = @()
    if ($NativeCodecTest) { $captureOptions += '--native-codec-test' }
    & $Python -m tools.capture_client --gadget --remote 127.0.0.1:27042 --token-file $TokenFile --output $Output --seconds $Seconds --stop-file $StopFile @captureOptions
    if ($LASTEXITCODE -ne 0) { throw 'Diagnostic connection failed; see the error above.' }
} finally {
    & $Adb -s $Serial forward --remove tcp:27042
}
