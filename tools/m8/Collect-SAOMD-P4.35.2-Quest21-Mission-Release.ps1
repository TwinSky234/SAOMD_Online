[CmdletBinding()]
param(
  [string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe',
  [string]$Serial='127.0.0.1:5595'
)
$ErrorActionPreference='Stop'
$Package='com.bandainamcoent.saomdeu'
$RepoRoot=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Reports=Join-Path $RepoRoot 'reports'

if(-not(Test-Path -LiteralPath $Adb -PathType Leaf)){throw ('ADB missing: '+$Adb)}
if($Serial -cne '127.0.0.1:5595'){throw 'P4.35.2 collector is pinned to 5595'}
$state=(& $Adb -s $Serial get-state 2>&1|Out-String).Trim()
if($LASTEXITCODE -ne 0 -or $state -cne 'device'){throw 'BlueStacks 5595 not connected'}
if(-not(Test-Path -LiteralPath $Reports -PathType Container)){[void](New-Item -ItemType Directory -Force -Path $Reports)}

$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$raw=Join-Path $env:TEMP ('saomd-p4352-'+$stamp+'-'+$PID+'.log')
$err=$raw+'.err'
$out=Join-Path $Reports ('SAOMD-P4.35.2-QUEST21-MISSION-RELEASE-'+$stamp+'.log')
$child=$null

Write-Host ''
Write-Host 'P4.35.2 QUEST 2-1 -> MISSION RELEASE CAPTURE'
Write-Host 'This build corrects both known P4.35/P4.35.1 fingerprint typos and audits all guarded targets before arming.'
Write-Host ''
Write-Host 'Completely close SAOMD first; keep BlueStacks running.'
[void](Read-Host 'When SAOMD is fully closed, press ENTER')
$pidNow=(& $Adb -s $Serial shell pidof $Package 2>$null|Out-String).Trim()
if($pidNow -match '^\d+$'){throw ('SAOMD is still running: '+$pidNow)}

try{
  $child=Start-Process -FilePath $Adb -ArgumentList @(
    '-s',$Serial,'logcat','-v','threadtime','-T','1','-s','SAOMD_P4352:V','*:S'
  ) -RedirectStandardOutput $raw -RedirectStandardError $err -PassThru -WindowStyle Hidden
  Start-Sleep -Milliseconds 900
  if($child.HasExited){throw 'logcat exited before game launch'}

  Write-Host ''
  Write-Host 'Launch SAOMD normally and wait for Town.'
  Write-Host 'Then:'
  Write-Host '  1) Tap Mission once. It should still show Complete quest 2-1 before the clear.'
  Write-Host '  2) Play Quest 2-1 difficulty 2 and genuinely clear it through the result screen.'
  Write-Host '  3) Return to Town and tap Mission again.'
  Write-Host '  4) If Mission opens, completely close SAOMD, reopen it, return to Town and tap Mission once more.'
  Write-Host ''
  Write-Warning 'Do NOT Clear Data. Do NOT uninstall/reinstall. Do NOT open Scout during this capture.'
  [void](Read-Host 'Press ENTER after the final Mission tap')
}finally{
  if($child){
    try{$child.Refresh();if(-not $child.HasExited){Stop-Process -Id $child.Id -Force -ErrorAction SilentlyContinue}}catch{}
  }
  Start-Sleep -Milliseconds 400
}

try{
  $lines=@(Get-Content -LiteralPath $raw -ErrorAction Stop)
  if($lines.Count -eq 0){throw 'No SAOMD_P4352 log lines captured'}
  $lines|Set-Content -LiteralPath $out -Encoding UTF8

  $ready=@($lines|Where-Object{$_ -match '"event":"probe-ready"'}).Count
  $stage=@($lines|Where-Object{$_ -match '"event":"quest-stage-observed"'}).Count
  $result=@($lines|Where-Object{$_ -match '"event":"quest-result-observed"'}).Count
  $persist=@($lines|Where-Object{$_ -match '"event":"release-persisted"|"event":"release-already-persisted"'}).Count
  $adapt=@($lines|Where-Object{$_ -match '"event":"release-presence".*"adapted":true'}).Count
  $gateOpen=@($lines|Where-Object{$_ -match '"event":"release-gate-result".*"unlocked":true'}).Count
  $failure=@($lines|Where-Object{$_ -match 'fingerprint-audit-rejected|p433-state-rejected|hook-installation-failed|release-persist-failed|release-presence-read-failed'}).Count

  Write-Host ''
  Write-Host ('probe-ready: '+$ready)
  Write-Host ('quest-stage-observed: '+$stage)
  Write-Host ('quest-result-observed: '+$result)
  Write-Host ('release persisted/already persisted: '+$persist)
  Write-Host ('offline release presence adapted true: '+$adapt)
  Write-Host ('release gate unlocked true: '+$gateOpen)
  Write-Host ('guard/write/read failures: '+$failure)
  Write-Host ('Saved: '+$out)

  if($ready -lt 1 -or $failure -gt 0){
    Write-Warning 'P4.35.2 did not verify cleanly. Upload the log and do not repeat the quest.'
  }elseif($persist -lt 1){
    Write-Warning 'No release persistence event was seen. Upload the log before doing anything else.'
  }else{
    Write-Host 'Capture completed. Upload this log so Mission unlock and restart persistence can be confirmed.'
  }
}finally{
  Remove-Item -LiteralPath $raw,$err -Force -ErrorAction SilentlyContinue
}
