[CmdletBinding()]
param(
  [string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe',
  [string]$Serial='127.0.0.1:5595'
)

$ErrorActionPreference='Stop'
$Package='com.bandainamcoent.saomdeu'

function Stop-P422([string]$m){ throw ('STOP: '+$m) }
function Mark([string]$m){
  & $Adb -s $Serial shell log -p i -t SAOMD_P422_MARK $m | Out-Null
}
function Shot([string]$name,[string]$localDir){
  $remote="/sdcard/Android/data/$Package/files/p422-$name.png"
  & $Adb -s $Serial shell screencap -p $remote | Out-Null
  if($LASTEXITCODE -eq 0){
    & $Adb -s $Serial pull $remote (Join-Path $localDir ($name+'.png')) | Out-Null
    & $Adb -s $Serial shell rm -f $remote | Out-Null
  }
}

if($Serial -cne '127.0.0.1:5595'){Stop-P422 'Pinned to BlueStacks 5595.'}
if(-not (Test-Path -LiteralPath $Adb -PathType Leaf)){Stop-P422 ('ADB not found: '+$Adb)}
$state=(& $Adb -s $Serial get-state 2>$null | Out-String).Trim()
if($LASTEXITCODE -ne 0 -or $state -cne 'device'){Stop-P422 'BlueStacks 5595 is not connected.'}
$pid0=(& $Adb -s $Serial shell pidof $Package 2>$null | Out-String).Trim()
if(-not [string]::IsNullOrWhiteSpace($pid0)){Stop-P422 'Completely close SAOMD first. Do NOT Clear Data.'}

$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$outDir=Join-Path $PSScriptRoot ('..\reports\P422-Updating-'+$stamp)
[void](New-Item -ItemType Directory -Force -Path $outDir)
$raw=Join-Path $env:TEMP ('saomd-p422-'+$stamp+'.log')
$err=Join-Path $env:TEMP ('saomd-p422-'+$stamp+'.err')
$final=Join-Path $outDir ('SAOMD-P4.22-ORIGINAL-UPDATING-'+$stamp+'.log')

Write-Host ''
Write-Host '=== P4.22 READ-ONLY ORIGINAL INITIALIZATION / UPDATING TRACE ==='
Write-Host 'ZERO APK/backend/wallet/ownership changes.'
Write-Host 'DO NOT Clear Data. DO NOT draw.'
Write-Host ''

& $Adb -s $Serial logcat -c | Out-Null
$child=Start-Process -FilePath $Adb -ArgumentList @('-s',$Serial,'logcat','-v','threadtime') -RedirectStandardOutput $raw -RedirectStandardError $err -PassThru -WindowStyle Hidden
Start-Sleep -Milliseconds 800
if($child.HasExited){Stop-P422 'logcat capture exited early.'}

try{
  Mark 'P422_BEFORE_LAUNCH'
  Write-Host 'Launching SAOMD...'
  & $Adb -s $Serial shell monkey -p $Package -c android.intent.category.LAUNCHER 1 | Out-Null
  if($LASTEXITCODE -ne 0){Stop-P422 'Could not launch SAOMD.'}

  [void](Read-Host 'When the INITIALIZATION screen is visible, press ENTER')
  Mark 'P422_INITIALIZATION_VISIBLE'
  Shot '01-initialization' $outDir

  [void](Read-Host 'When the UPDATING / resource-download screen appears, press ENTER')
  Mark 'P422_UPDATING_VISIBLE'
  Shot '02-updating' $outDir

  [void](Read-Host 'When Updating finishes and the next screen appears, press ENTER')
  Mark 'P422_UPDATING_FINISHED'
  Shot '03-after-updating' $outDir

  Start-Sleep -Seconds 3
  Mark 'P422_CAPTURE_END'
}
finally{
  try{
    $child.Refresh()
    if(-not $child.HasExited){Stop-Process -Id $child.Id -Force -ErrorAction SilentlyContinue}
  }catch{}
  Start-Sleep -Milliseconds 500
}

$lines=@(Get-Content -LiteralPath $raw -ErrorAction Stop)
$selected=@($lines | Where-Object {
  $_ -match 'SAOMD_|P422_|AndroidRuntime|ActivityManager|ActivityTaskManager|libcocos2d|cocos|download|updat|asset|manifest|http|https|curl|URLConnection|OkHttp|FileUtils'
})
$header=@(
  'P4.22_ORIGINAL_UPDATING_READONLY',
  ('CapturedAt='+$stamp),
  'NoApkChange=True',
  'NoBackendChange=True',
  'NoWalletChange=True',
  'NoOwnershipChange=True',
  ''
)
@($header+$selected) | Set-Content -LiteralPath $final -Encoding UTF8
Remove-Item -LiteralPath $raw,$err -Force -ErrorAction SilentlyContinue

Write-Host ''
Write-Host ('Saved trace: '+$final)
Write-Host ('Screenshots folder: '+$outDir)
Write-Host ''
Write-Host 'Upload the .log plus 01-initialization.png, 02-updating.png and 03-after-updating.png here.'
