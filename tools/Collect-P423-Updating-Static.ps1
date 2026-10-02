[CmdletBinding()]
param(
  [string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe',
  [string]$Serial='127.0.0.1:5595',
  [string]$Python='python'
)
$ErrorActionPreference='Stop'
$Package='com.bandainamcoent.saomdeu'
function Stop-P423([string]$m){throw ('STOP: '+$m)}
if($Serial -cne '127.0.0.1:5595'){Stop-P423 'Pinned to BlueStacks 5595.'}
if(-not (Test-Path -LiteralPath $Adb -PathType Leaf)){Stop-P423 ('ADB not found: '+$Adb)}
$state=(& $Adb -s $Serial get-state 2>$null|Out-String).Trim()
if($LASTEXITCODE -ne 0 -or $state -cne 'device'){Stop-P423 'BlueStacks 5595 is not connected.'}

$paths=@(& $Adb -s $Serial shell pm path $Package 2>$null | ForEach-Object {$_.Trim()})
$arm=$paths | Where-Object {$_ -match 'split_config\.arm64_v8a\.apk$'} | Select-Object -First 1
if(-not $arm){Stop-P423 'Installed ARM64 split path not found.'}
$arm=$arm -replace '^package:',''
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$reports=Join-Path $PSScriptRoot '..\reports'
[void](New-Item -ItemType Directory -Force -Path $reports)
$temp=Join-Path $env:TEMP ('saomd-p423-arm64-'+[guid]::NewGuid().ToString('N')+'.apk')
$out=Join-Path $reports ('SAOMD-P4.23-UPDATING-STATIC-'+$stamp+'.json')
try{
  Write-Host 'Pulling a temporary READ-ONLY copy of the installed ARM64 split...'
  & $Adb -s $Serial pull $arm $temp
  if($LASTEXITCODE -ne 0){Stop-P423 'ADB pull failed.'}
  & $Python (Join-Path $PSScriptRoot 'trace_update_stage_static.py') $temp --output $out
  if($LASTEXITCODE -ne 0){Stop-P423 'Static updater trace failed.'}
  Write-Host ''
  Write-Host 'PASS: ZERO installation/backend/wallet/ownership changes.'
  Write-Host ('UPLOAD: '+$out)
}finally{
  Remove-Item -LiteralPath $temp -Force -ErrorAction SilentlyContinue
}
