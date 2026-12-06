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
if($Serial -cne '127.0.0.1:5595'){throw 'P4.34 collector is pinned to 5595'}
$state=(& $Adb -s $Serial get-state 2>&1|Out-String).Trim()
if($LASTEXITCODE -ne 0 -or $state -cne 'device'){throw 'BlueStacks 5595 not connected'}
if(-not(Test-Path -LiteralPath $Reports -PathType Container)){[void](New-Item -ItemType Directory -Force -Path $Reports)}

$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$raw=Join-Path $env:TEMP ('saomd-p434-auto-'+$stamp+'-'+$PID+'.log')
$err=$raw+'.err'
$out=Join-Path $Reports ('SAOMD-P4.34-QUEST-AUTOPROBE-'+$stamp+'.log')
$child=$null

Write-Host ''
Write-Host 'P4.34 AUTONOMOUS QUEST/RELEASE CAPTURE'
Write-Host 'This uses Android logcat only. No PC Frida connection is used.'
Write-Host 'No backend/save/wallet/ownership/Scout write is performed by the probe.'
Write-Host ''
Write-Host 'Completely close SAOMD first; keep BlueStacks running.'
[void](Read-Host 'When SAOMD is fully closed, press ENTER')
$pidNow=(& $Adb -s $Serial shell pidof $Package 2>$null|Out-String).Trim()
if($pidNow -match '^\d+$'){throw ('SAOMD is still running: '+$pidNow)}

try{
  $child=Start-Process -FilePath $Adb -ArgumentList @(
    '-s',$Serial,'logcat','-v','threadtime','-T','1','-s','SAOMD_P434:V','*:S'
  ) -RedirectStandardOutput $raw -RedirectStandardError $err -PassThru -WindowStyle Hidden
  Start-Sleep -Milliseconds 900
  if($child.HasExited){throw 'logcat exited before game launch'}

  Write-Host ''
  Write-Host 'Launch SAOMD normally from BlueStacks.'
  Write-Host 'Wait for Town.'
  Write-Host 'Then do this ONCE:'
  Write-Host '  1) Tap Mission and close the current Complete quest 2-1 popup.'
  Write-Host '  2) Open the normal story Quest list.'
  Write-Host '  3) Select and complete Quest 2-1 once.'
  Write-Host '  4) Return to Town.'
  Write-Host '  5) Tap Mission once again.'
  Write-Host ''
  Write-Warning 'Do NOT open Scout. Do NOT Clear Data. Do NOT uninstall or install another APK.'
  [void](Read-Host 'Press ENTER here after the second Mission tap')
}finally{
  if($child){
    try{$child.Refresh();if(-not $child.HasExited){Stop-Process -Id $child.Id -Force -ErrorAction SilentlyContinue}}catch{}
  }
  Start-Sleep -Milliseconds 400
}

try{
  $lines=@(Get-Content -LiteralPath $raw -ErrorAction Stop)
  if($lines.Count -eq 0){throw 'No SAOMD_P434 log lines captured'}
  $lines|Set-Content -LiteralPath $out -Encoding UTF8

  $ready=@($lines|Where-Object{$_ -match '"event":"probe-ready"'}).Count
  $detail=@($lines|Where-Object{$_ -match '"event":"quest-detail"'}).Count
  $result=@($lines|Where-Object{$_ -match '"event":"quest-result-fetch"'}).Count
  $cleared=@($lines|Where-Object{$_ -match '"event":"cleared-quests-fetch"'}).Count
  $gate=@($lines|Where-Object{$_ -match '"event":"release-gate-return"'}).Count
  $reject=@($lines|Where-Object{$_ -match 'fingerprint-rejected|p433-state-rejected|hook-installation-failed'}).Count

  Write-Host ''
  Write-Host ('probe-ready: '+$ready)
  Write-Host ('quest-detail: '+$detail)
  Write-Host ('quest-result-fetch: '+$result)
  Write-Host ('cleared-quests-fetch: '+$cleared)
  Write-Host ('release-gate-return: '+$gate)
  Write-Host ('probe-rejection/failure: '+$reject)
  Write-Host ('Saved: '+$out)

  if($ready -lt 1){Write-Warning 'Probe did not report ready; upload the log anyway and do not repeat the quest yet.'}
  elseif($reject -gt 0){Write-Warning 'Probe reported a guard/failure; upload the log and stop.'}
  else{Write-Host 'PASS: autonomous read-only capture completed. Upload this log.'}
}finally{
  Remove-Item -LiteralPath $raw,$err -Force -ErrorAction SilentlyContinue
}
