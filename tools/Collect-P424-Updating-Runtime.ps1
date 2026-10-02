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
function Stop-P424([string]$m){throw ('STOP: '+$m)}
if($Serial -cne '127.0.0.1:5595'){Stop-P424 'Pinned to BlueStacks 5595.'}
if(-not (Test-Path -LiteralPath $Adb -PathType Leaf)){Stop-P424 ('ADB not found: '+$Adb)}
if(-not (Test-Path -LiteralPath $TokenFile -PathType Leaf)){Stop-P424 ('Gadget token not found: '+$TokenFile)}
$state=(& $Adb -s $Serial get-state 2>$null|Out-String).Trim()
if($LASTEXITCODE -ne 0 -or $state -cne 'device'){Stop-P424 'BlueStacks 5595 is not connected.'}

$reports=Join-Path $PSScriptRoot '..\reports'
if(-not $StaticReport){
  $candidate=Get-ChildItem -LiteralPath $reports -Filter 'SAOMD-P4.23-UPDATING-STATIC-*.json' -File -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
  if(-not $candidate){Stop-P424 'No P4.23 static report found under reports. Use -StaticReport explicitly.'}
  $StaticReport=$candidate.FullName
}
if(-not (Test-Path -LiteralPath $StaticReport -PathType Leaf)){Stop-P424 ('Static report not found: '+$StaticReport)}

& $Adb -s $Serial shell am force-stop $Package | Out-Null
Start-Sleep -Milliseconds 700

$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$out=Join-Path $reports ('SAOMD-P4.24-UPDATING-RUNTIME-'+$stamp+'.jsonl')

$forwardList=@(& $Adb forward --list 2>$null | ForEach-Object {$_.Trim()})
$hasExactForward=$false
foreach($line in $forwardList){
  if($line -match ('^'+[regex]::Escape($Serial)+'\s+tcp:27042\s+tcp:27042  Write-Host ''
  Write-Host '=== P4.24 READ-ONLY ORIGINAL UPDATING RUNTIME PROBE ==='
  Write-Host 'The app launches automatically. Do not tap anything.'
  Write-Host 'Capture lasts about 18 seconds through Initialization -> Updating -> Link Start.'
  Write-Host ''
  & $Adb -s $Serial shell monkey -p $Package -c android.intent.category.LAUNCHER 1 | Out-Null
  if($LASTEXITCODE -ne 0){Stop-P424 'Could not launch SAOMD.'}
  Start-Sleep -Milliseconds 350
  $args=@(
    '-X','utf8',
    (Join-Path $PSScriptRoot 'capture_update_stage.py'),
    '--remote','127.0.0.1:27042',
    '--token-file',$TokenFile,
    '--static-report',$StaticReport,
    '--output',$out,
    '--seconds','18'
  )
  & $Python @args
  if($LASTEXITCODE -ne 0){Stop-P424 'Runtime Updating probe failed.'}
  Write-Host ''
  Write-Host 'PASS: ZERO APK/backend/wallet/ownership changes.'
  Write-Host ('UPLOAD: '+$out)
}finally{
  $forwardList=@(& $Adb forward --list 2>$null | ForEach-Object {$_.Trim()})
  $hasExactForward=$false
  foreach($line in $forwardList){
    if($line -match ('^'+[regex]::Escape($Serial)+'\s+tcp:27042\s+tcp:27042)){
    $hasExactForward=$true
    break
  }
}
if($hasExactForward){
  & $Adb -s $Serial forward --remove tcp:27042 2>&1 | Out-Null
  if($LASTEXITCODE -ne 0){Stop-P424 'Existing 27042 forward could not be removed.'}
}
& $Adb -s $Serial forward --no-rebind tcp:27042 tcp:27042
if($LASTEXITCODE -ne 0){Stop-P424 'Could not forward Gadget port 27042.'}

try{
  Write-Host ''
  Write-Host '=== P4.24 READ-ONLY ORIGINAL UPDATING RUNTIME PROBE ==='
  Write-Host 'The app launches automatically. Do not tap anything.'
  Write-Host 'Capture lasts about 18 seconds through Initialization -> Updating -> Link Start.'
  Write-Host ''
  & $Adb -s $Serial shell monkey -p $Package -c android.intent.category.LAUNCHER 1 | Out-Null
  if($LASTEXITCODE -ne 0){Stop-P424 'Could not launch SAOMD.'}
  Start-Sleep -Milliseconds 350
  $args=@(
    '-X','utf8',
    (Join-Path $PSScriptRoot 'capture_update_stage.py'),
    '--remote','127.0.0.1:27042',
    '--token-file',$TokenFile,
    '--static-report',$StaticReport,
    '--output',$out,
    '--seconds','18'
  )
  & $Python @args
  if($LASTEXITCODE -ne 0){Stop-P424 'Runtime Updating probe failed.'}
  Write-Host ''
  Write-Host 'PASS: ZERO APK/backend/wallet/ownership changes.'
  Write-Host ('UPLOAD: '+$out)
}finally{
  & $Adb -s $Serial forward --remove tcp:27042 2>$null | Out-Null
}
)){
      $hasExactForward=$true
      break
    }
  }
  if($hasExactForward){
    try{& $Adb -s $Serial forward --remove tcp:27042 2>&1 | Out-Null}catch{}
  }
}
)){
    $hasExactForward=$true
    break
  }
}
if($hasExactForward){
  & $Adb -s $Serial forward --remove tcp:27042 2>&1 | Out-Null
  if($LASTEXITCODE -ne 0){Stop-P424 'Existing 27042 forward could not be removed.'}
}
& $Adb -s $Serial forward --no-rebind tcp:27042 tcp:27042
if($LASTEXITCODE -ne 0){Stop-P424 'Could not forward Gadget port 27042.'}

try{
  Write-Host ''
  Write-Host '=== P4.24 READ-ONLY ORIGINAL UPDATING RUNTIME PROBE ==='
  Write-Host 'The app launches automatically. Do not tap anything.'
  Write-Host 'Capture lasts about 18 seconds through Initialization -> Updating -> Link Start.'
  Write-Host ''
  & $Adb -s $Serial shell monkey -p $Package -c android.intent.category.LAUNCHER 1 | Out-Null
  if($LASTEXITCODE -ne 0){Stop-P424 'Could not launch SAOMD.'}
  Start-Sleep -Milliseconds 350
  $args=@(
    '-X','utf8',
    (Join-Path $PSScriptRoot 'capture_update_stage.py'),
    '--remote','127.0.0.1:27042',
    '--token-file',$TokenFile,
    '--static-report',$StaticReport,
    '--output',$out,
    '--seconds','18'
  )
  & $Python @args
  if($LASTEXITCODE -ne 0){Stop-P424 'Runtime Updating probe failed.'}
  Write-Host ''
  Write-Host 'PASS: ZERO APK/backend/wallet/ownership changes.'
  Write-Host ('UPLOAD: '+$out)
}finally{
  & $Adb -s $Serial forward --remove tcp:27042 2>$null | Out-Null
}
