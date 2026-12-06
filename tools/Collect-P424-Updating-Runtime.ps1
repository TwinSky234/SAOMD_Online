[CmdletBinding()]
param(
  [string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe',
  [string]$Serial='127.0.0.1:5595',
  [string]$Python='python',
  [string]$TokenFile='C:\SAOMD-Bridge-Build\bridge\gadget-token.txt',
  [string]$StaticReport=''
)

$ErrorActionPreference='Stop'
$Package='com.bandainamcoent.saomdeu'

function Stop-P424([string]$Message) {
  throw ('STOP: ' + $Message)
}

function Test-P424Forward {
  param([string]$AdbPath,[string]$TargetSerial)
  $rows=@()
  try {
    $rows=@(& $AdbPath forward --list 2>$null)
  } catch {
    return $false
  }
  foreach($row in $rows) {
    $parts=@(($row.Trim()) -split '\s+')
    if($parts.Count -ge 3 -and
       $parts[0] -ceq $TargetSerial -and
       $parts[1] -ceq 'tcp:27042' -and
       $parts[2] -ceq 'tcp:27042') {
      return $true
    }
  }
  return $false
}

if($Serial -cne '127.0.0.1:5595') {
  Stop-P424 'Pinned to BlueStacks 5595.'
}
if(-not (Test-Path -LiteralPath $Adb -PathType Leaf)) {
  Stop-P424 ('ADB not found: ' + $Adb)
}
if(-not (Test-Path -LiteralPath $TokenFile -PathType Leaf)) {
  Stop-P424 ('Gadget token not found: ' + $TokenFile)
}

$state=(& $Adb -s $Serial get-state 2>$null | Out-String).Trim()
if($LASTEXITCODE -ne 0 -or $state -cne 'device') {
  Stop-P424 'BlueStacks 5595 is not connected.'
}

$reports=Join-Path $PSScriptRoot '..\reports'
if(-not (Test-Path -LiteralPath $reports -PathType Container)) {
  [void](New-Item -ItemType Directory -Force -Path $reports)
}

if(-not $StaticReport) {
  $candidate=Get-ChildItem -LiteralPath $reports -Filter 'SAOMD-P4.23-UPDATING-STATIC-*.json' -File -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending |
    Select-Object -First 1
  if(-not $candidate) {
    Stop-P424 'No P4.23 static report found under reports. Use -StaticReport explicitly.'
  }
  $StaticReport=$candidate.FullName
}
if(-not (Test-Path -LiteralPath $StaticReport -PathType Leaf)) {
  Stop-P424 ('Static report not found: ' + $StaticReport)
}

& $Adb -s $Serial shell am force-stop $Package | Out-Null
if($LASTEXITCODE -ne 0) {
  Stop-P424 'Could not force-stop SAOMD before the read-only trace.'
}
Start-Sleep -Milliseconds 700

$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$out=Join-Path $reports ('SAOMD-P4.24-UPDATING-RUNTIME-' + $stamp + '.jsonl')
$forwardCreated=$false

try {
  if(Test-P424Forward -AdbPath $Adb -TargetSerial $Serial) {
    Write-Host 'Existing exact tcp:27042 forward already present; reusing it.'
  } else {
    & $Adb -s $Serial forward --no-rebind tcp:27042 tcp:27042
    if($LASTEXITCODE -ne 0) {
      Stop-P424 'Could not create Gadget port forward tcp:27042.'
    }
    $forwardCreated=$true
  }

  Write-Host ''
  Write-Host '=== P4.24 READ-ONLY ORIGINAL UPDATING RUNTIME PROBE ==='
  Write-Host 'The app launches automatically. Do not tap anything.'
  Write-Host 'Capture lasts about 18 seconds through Initialization -> Updating -> Link Start.'
  Write-Host ''

  & $Adb -s $Serial shell monkey -p $Package -c android.intent.category.LAUNCHER 1 | Out-Null
  if($LASTEXITCODE -ne 0) {
    Stop-P424 'Could not launch SAOMD.'
  }

  Start-Sleep -Milliseconds 350

  $pythonArgs=@(
    '-X','utf8',
    (Join-Path $PSScriptRoot 'capture_update_stage.py'),
    '--remote','127.0.0.1:27042',
    '--token-file',$TokenFile,
    '--static-report',$StaticReport,
    '--output',$out,
    '--seconds','18'
  )

  & $Python @pythonArgs
  if($LASTEXITCODE -ne 0) {
    Stop-P424 'Runtime Updating probe failed.'
  }

  Write-Host ''
  Write-Host 'PASS: ZERO APK/backend/wallet/ownership changes.'
  Write-Host ('UPLOAD: ' + $out)
}
finally {
  if($forwardCreated -and (Test-P424Forward -AdbPath $Adb -TargetSerial $Serial)) {
    try {
      & $Adb -s $Serial forward --remove tcp:27042 2>&1 | Out-Null
    } catch {
      Write-Warning 'Capture finished, but temporary tcp:27042 forward cleanup could not be confirmed.'
    }
  }
}
