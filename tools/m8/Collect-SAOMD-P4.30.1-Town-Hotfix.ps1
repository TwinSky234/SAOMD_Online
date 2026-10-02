<# P4.30.1 original Town restoration collector. No install/backend writes. #>
[CmdletBinding()]
param(
  [string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe',
  [string]$Serial='127.0.0.1:5595'
)

$ErrorActionPreference='Stop'
$Package='com.bandainamcoent.saomdeu'
if($Serial -cne '127.0.0.1:5595'){throw 'This collector is pinned to 127.0.0.1:5595.'}
if(-not (Test-Path -LiteralPath $Adb -PathType Leaf)){throw ('ADB not found: '+$Adb)}
$state=(& $Adb -s $Serial get-state 2>&1 | Out-String).Trim()
if($LASTEXITCODE -ne 0 -or $state -cne 'device'){throw 'BlueStacks 5595 is not already connected.'}

$RepoRoot=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$reports=Join-Path $RepoRoot 'reports'
if(-not (Test-Path -LiteralPath $reports -PathType Container)){
  [void](New-Item -ItemType Directory -Force -Path $reports)
}
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$raw=Join-Path $env:TEMP ('saomd-p4301-'+$stamp+'-'+$PID+'.log')
$err=Join-Path $env:TEMP ('saomd-p4301-adb-'+$stamp+'-'+$PID+'.log')
$out=Join-Path $reports ('SAOMD-P4.30.1-TOWN-HOTFIX-'+$stamp+'.log')
$child=$null

Write-Host 'P4.30.1 TOWN HOTFIX PROOF.'
Write-Host 'This collector does not install, Clear Data, submit a Scout draw, buy anything, or write backend state.'
Write-Host 'First completely close SAOMD from Android recent apps. Keep BlueStacks running.'
[void](Read-Host 'When SAOMD is completely closed, press ENTER')
$pidNow=(& $Adb -s $Serial shell pidof $Package 2>$null | Out-String).Trim()
if($pidNow -match '^\d+(?:\s+\d+)*$'){
  throw ('SAOMD is still running (PID '+$pidNow+'). Close it, then rerun.')
}

try{
  $child=Start-Process -FilePath $Adb -ArgumentList @(
    '-s',$Serial,'logcat','-v','threadtime','-T','1'
  ) -RedirectStandardOutput $raw -RedirectStandardError $err -PassThru -WindowStyle Hidden
  Start-Sleep -Milliseconds 1200
  if($child.HasExited){throw 'ADB logcat capture exited early.'}

  Write-Host ''
  Write-Host 'CAPTURE ACTIVE. Manually launch SAOMD normally.'
  Write-Host 'When Town is fully visible, check these FOUR things:'
  Write-Host '  1. MISSION is visible.'
  Write-Host '  2. SHOP / Diamond Shop is visible.'
  Write-Host '  3. The old offline Announce button is NOT occupying the Town slot.'
  Write-Host '  4. A small current promo banner is visible in the original Town banner area.'
  Write-Host ''
  Write-Host 'Take a screenshot of Town.'
  Write-Host 'Then tap MISSION once. Do not claim rewards; return to Town if the screen opens.'
  Write-Host 'Then tap SHOP once. Do not purchase anything; return to Town if the screen opens.'
  Write-Host 'Do NOT press Scout and do NOT tap Buy during this proof.'
  [void](Read-Host 'After those checks, press ENTER here to stop capture')
} finally {
  if($null -ne $child){
    try{
      $child.Refresh()
      if(-not $child.HasExited){
        Stop-Process -Id $child.Id -Force -ErrorAction SilentlyContinue
      }
    }catch{}
  }
  Start-Sleep -Milliseconds 500
}

try{
  if(-not (Test-Path -LiteralPath $raw -PathType Leaf)){throw 'No trace file produced.'}
  $lines=@(Get-Content -LiteralPath $raw -ErrorAction Stop)
  $selected=@($lines | Where-Object {
    $_ -match 'SAOMD_TOWN_P4301|SAOMD_TOWN_P429|SAOMD_M8_SCOUT|SAOMD_CONTENT|FATAL EXCEPTION|Fatal signal|ReferenceError|TypeError|SyntaxError'
  } | ForEach-Object {
    $s=$_
    $s=[regex]::Replace($s,'(?i)(Authorization:\s*Bearer\s+)[A-Za-z0-9._~+/-]+','$1[REDACTED]')
    $s=[regex]::Replace($s,'(?i)("(?:access_token|refresh_token|secret|bearer|player_code)"\s*:\s*")[^"]*"','$1[REDACTED]"')
    $s
  })

  if($selected.Count -eq 0){
    'NO MATCHED P4.30.1 TOWN DIAGNOSTICS. Confirm SAOMD was freshly launched after capture started.' |
      Set-Content -LiteralPath $out -Encoding UTF8
  }else{
    $selected | Set-Content -LiteralPath $out -Encoding UTF8
  }

  Write-Host ''
  Write-Host ('Saved filtered P4.30.1 evidence: '+$out)
  Write-Host ('Matched diagnostic lines: '+$selected.Count)
  foreach($pattern in @(
    'town-restore-armed',
    'town-feature-gate-restored',
    'town-shop-node-restored',
    'town-offline-announce-hidden',
    'town-mission-node-restored',
    'town-promo-vector-refreshed',
    'town-promo-ready',
    'town-promo-original-vector-injected',
    'town-promo-original-vector-preserved',
    'town-promo-image-routed',
    'town-promo-file-missing',
    'town-promo-master-missing',
    'town-promo-no-ready-items',
    'town-promo-vector-injection-failed',
    'town-promo-image-route-failed',
    'town-hotfix-bootstrap-failed',
    'town-restore-arm-failed',
    'Fatal signal',
    'FATAL EXCEPTION'
  )){
    $n=@($selected|Where-Object{$_ -match [regex]::Escape($pattern)}).Count
    Write-Host (('{0}: {1}' -f $pattern,$n))
  }
  Write-Host ''
  Write-Host 'Upload SAOMD-P4.30.1-TOWN-HOTFIX-*.log and the Town screenshot.'
} finally {
  if(Test-Path -LiteralPath $raw){Remove-Item -LiteralPath $raw -Force -ErrorAction SilentlyContinue}
  if(Test-Path -LiteralPath $err){Remove-Item -LiteralPath $err -Force -ErrorAction SilentlyContinue}
}
