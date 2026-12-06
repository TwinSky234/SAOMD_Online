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
if($Serial -cne '127.0.0.1:5595'){throw 'P4.36 collector is pinned to 5595'}
$state=(& $Adb -s $Serial get-state 2>&1|Out-String).Trim()
if($LASTEXITCODE -ne 0 -or $state -cne 'device'){throw 'BlueStacks 5595 not connected'}
if(-not(Test-Path -LiteralPath $Reports -PathType Container)){[void](New-Item -ItemType Directory -Force -Path $Reports)}

$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$raw=Join-Path $env:TEMP ('saomd-p436-'+$stamp+'-'+$PID+'.log')
$err=$raw+'.err'
$out=Join-Path $Reports ('SAOMD-P4.36-REGISTERED-STORY-'+$stamp+'.log')
$child=$null

Write-Host ''
Write-Host 'P4.36 REGISTERED MAIN-STORY FULL PROOF'
Write-Host 'Backend source of truth: original SAO/ALO/GGO quest_appearance prerequisite graph.'
Write-Host 'This single test covers fresh locks, Battle clear, Story read clear, Mission unlock, and restart persistence.'
Write-Host ''
Write-Host 'Completely close SAOMD first; keep BlueStacks running.'
[void](Read-Host 'When SAOMD is fully closed, press ENTER')
$pidNow=(& $Adb -s $Serial shell pidof $Package 2>$null|Out-String).Trim()
if($pidNow -match '^\d+$'){throw ('SAOMD is still running: '+$pidNow)}

try{
  $child=Start-Process -FilePath $Adb -ArgumentList @(
    '-s',$Serial,'logcat','-v','threadtime','-T','1','-s','SAOMD_P436:V','*:S'
  ) -RedirectStandardOutput $raw -RedirectStandardError $err -PassThru -WindowStyle Hidden
  Start-Sleep -Milliseconds 900
  if($child.HasExited){throw 'logcat exited before game launch'}

  Write-Host ''
  Write-Host 'A. FRESH BACKEND STATE'
  Write-Host '  1) Launch SAOMD and wait for Town.'
  Write-Host '  2) Tap Mission. Expected: still locked by Complete quest 2-1.'
  Write-Host '  3) Open SAO Quest map.'
  Write-Host '     Expected: Quest 1-1 is the first available node.'
  Write-Host '     Deep nodes such as Story 4-8 / Quest 4-9 must NOT be marked CLEARED.'
  [void](Read-Host 'Press ENTER after checking the fresh Quest map')

  Write-Host ''
  Write-Host 'B. BATTLE QUEST 1-1'
  Write-Host '  1) Genuinely clear Quest 1-1 through its result screen.'
  Write-Host '  2) Wait about 2 seconds, then return/reopen the Quest map.'
  Write-Host '     Expected: Quest 1-1 = CLEARED; Quest 2-1 becomes available; later nodes remain locked.'
  [void](Read-Host 'Press ENTER after Quest 1-1 is shown CLEARED and Quest 2-1 is available')

  Write-Host ''
  Write-Host 'C. BATTLE QUEST 2-1 + MISSION'
  Write-Host '  1) Genuinely clear Quest 2-1 through its result screen (Normal/difficulty 2 is fine).'
  Write-Host '  2) Wait about 2 seconds and return to Town.'
  Write-Host '  3) Tap Mission.'
  Write-Host '     Expected: Mission now opens instead of the Complete quest 2-1 popup.'
  Write-Host '  4) Reopen Quest map.'
  Write-Host '     Expected: Quest 2-1 = CLEARED and Story 2-2 is available.'
  [void](Read-Host 'Press ENTER after Mission opens and Story 2-2 is available')

  Write-Host ''
  Write-Host 'D. STORY COMPLETION'
  Write-Host '  1) Open Story 2-2 and read/advance it fully until the game returns from the story.'
  Write-Host '  2) Wait about 2 seconds and reopen the Quest map.'
  Write-Host '     Expected: Story 2-2 = CLEARED; Quest 2-3 becomes available; later nodes remain locked.'
  [void](Read-Host 'Press ENTER after Story 2-2 is CLEARED and Quest 2-3 is available')

  Write-Host ''
  Write-Host 'E. RESTART PERSISTENCE'
  Write-Host '  1) Completely close SAOMD.'
  Write-Host '  2) Launch it again and wait for Town.'
  Write-Host '  3) Tap Mission: it must still open.'
  Write-Host '  4) Open Quest map: Quest 1-1, Quest 2-1 and Story 2-2 must remain CLEARED; Quest 2-3 remains available.'
  [void](Read-Host 'Press ENTER after the post-restart checks')
}finally{
  if($child){
    try{$child.Refresh();if(-not $child.HasExited){Stop-Process -Id $child.Id -Force -ErrorAction SilentlyContinue}}catch{}
  }
  Start-Sleep -Milliseconds 500
}

try{
  $lines=@(Get-Content -LiteralPath $raw -ErrorAction Stop)
  if($lines.Count -eq 0){throw 'No SAOMD_P436 lines captured'}
  $lines|Set-Content -LiteralPath $out -Encoding UTF8

  $ready=@($lines|Where-Object{$_ -match '"event":"bridge-ready"'}).Count
  $cleared=@($lines|Where-Object{$_ -match '"event":"cleared-list-applied"'}).Count
  $battle=@($lines|Where-Object{$_ -match '"event":"battle-clear-journaled"'}).Count
  $story=@($lines|Where-Object{$_ -match '"event":"story-clear-journaled"'}).Count
  $missionTrue=@($lines|Where-Object{$_ -match '"event":"mission-projected".*"unlocked":true'}).Count
  $missionFalse=@($lines|Where-Object{$_ -match '"event":"mission-projected".*"unlocked":false'}).Count
  $fail=@($lines|Where-Object{$_ -match 'fingerprint-rejected|bridge-install-failed|module-observer.*failed|cleared-list-fail-closed|clear-submit-failed'}).Count

  Write-Host ''
  Write-Host ('bridge-ready: '+$ready)
  Write-Host ('cleared-list-applied: '+$cleared)
  Write-Host ('battle-clear-journaled: '+$battle)
  Write-Host ('story-clear-journaled: '+$story)
  Write-Host ('Mission projected locked: '+$missionFalse)
  Write-Host ('Mission projected unlocked: '+$missionTrue)
  Write-Host ('guard/cache/vector/submit failures: '+$fail)
  Write-Host ('Saved: '+$out)

  if($ready -lt 2){
    Write-Warning 'Expected bridge-ready on initial launch and restart. Upload the log.'
  }elseif($fail -gt 0){
    Write-Warning 'P4.36 reported a guarded failure. Upload the log and do not repeat a completed quest.'
  }elseif($battle -lt 2 -or $story -lt 1 -or $missionTrue -lt 1){
    Write-Warning 'The full Battle/Story/Mission sequence was not observed. Upload the log before repeating anything.'
  }else{
    Write-Host 'PASS: P4.36 observed Battle clears, Story clear, Mission unlock, and post-restart bridge startup.'
    Write-Host 'Upload this log for final database/device reconciliation.'
  }
}finally{
  Remove-Item -LiteralPath $raw,$err -Force -ErrorAction SilentlyContinue
}
