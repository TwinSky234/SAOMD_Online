<# P4.29 Town probe collector. READ-ONLY toward app/backend/player state. #>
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
if(-not (Test-Path -LiteralPath $reports -PathType Container)){[void](New-Item -ItemType Directory -Force -Path $reports)}
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$raw=Join-Path $env:TEMP ('saomd-p429-'+$stamp+'-'+$PID+'.log')
$err=Join-Path $env:TEMP ('saomd-p429-adb-'+$stamp+'-'+$PID+'.log')
$out=Join-Path $reports ('SAOMD-P4.29-TOWN-PROBE-'+$stamp+'.log')
$child=$null

Write-Host 'P4.29 READ-ONLY TOWN TRACE.'
Write-Host 'This does not install, Clear Data, draw Scout, change wallet, or write backend state.'
Write-Host 'First completely close SAOMD from Android recent apps. Keep BlueStacks running.'
[void](Read-Host 'When SAOMD is completely closed, press ENTER')
$pidNow=(& $Adb -s $Serial shell pidof $Package 2>$null | Out-String).Trim()
if($pidNow -match '^\d+(?:\s+\d+)*$'){throw ('SAOMD is still running (PID '+$pidNow+'). Close it, then rerun.')}

try{
  $child=Start-Process -FilePath $Adb -ArgumentList @(
    '-s',$Serial,'logcat','-v','threadtime','-T','1'
  ) -RedirectStandardOutput $raw -RedirectStandardError $err -PassThru -WindowStyle Hidden
  Start-Sleep -Milliseconds 1200
  if($child.HasExited){throw 'ADB logcat capture exited early.'}

  Write-Host ''
  Write-Host 'CAPTURE ACTIVE. Manually launch SAOMD normally.'
  Write-Host '1. Wait until Town is fully visible for about 20 seconds.'
  Write-Host '2. Tap the bottom-right MENU once, leave it open ~5 seconds, then close it.'
  Write-Host '3. Stay in Town another ~10 seconds.'
  Write-Host 'Do NOT press Scout or perform any draw during this diagnostic.'
  [void](Read-Host 'After those steps, press ENTER here to stop capture')
} finally {
  if($null -ne $child){
    try{$child.Refresh();if(-not $child.HasExited){Stop-Process -Id $child.Id -Force -ErrorAction SilentlyContinue}}catch{}
  }
  Start-Sleep -Milliseconds 500
}

try{
  if(-not (Test-Path -LiteralPath $raw -PathType Leaf)){throw 'No trace file produced.'}
  $lines=@(Get-Content -LiteralPath $raw -ErrorAction Stop)
  $selected=@($lines | Where-Object {
    $_ -match 'SAOMD_TOWN_P429|SAOMD_M8_SCOUT|FATAL EXCEPTION|Fatal signal|ReferenceError|TypeError|SyntaxError'
  } | ForEach-Object {
    $s=$_
    $s=[regex]::Replace($s,'(?i)(Authorization:\s*Bearer\s+)[A-Za-z0-9._~+/-]+','$1[REDACTED]')
    $s=[regex]::Replace($s,'(?i)("(?:access_token|refresh_token|secret|bearer|player_code)"\s*:\s*")[^"]*"','$1[REDACTED]"')
    $s
  })
  if($selected.Count -eq 0){
    'NO MATCHED P4.29 TOWN DIAGNOSTICS. Confirm SAOMD was freshly launched after capture started.' |
      Set-Content -LiteralPath $out -Encoding UTF8
  }else{
    $selected | Set-Content -LiteralPath $out -Encoding UTF8
  }

  Write-Host ''
  Write-Host ('Saved filtered P4.29 evidence: '+$out)
  Write-Host ('Matched diagnostic lines: '+$selected.Count)
  foreach($pattern in @(
    'town-probe-armed',
    'town-mission-visibility-check-result',
    'town-mission-followup-check-result',
    'town-shop-visibility-check-result',
    'town-banner-widget-init-enter',
    'town-banner-widget-init-result',
    'town-announce-base-node-resolved',
    'town-mission-base-node-resolved',
    'town-diamond-shop-base-node-resolved',
    'town-banner-base-town-node-resolved',
    'town-announce-base-visibility',
    'town-mission-base-visibility',
    'town-diamond-shop-base-visibility',
    'town-banner-base-town-visibility',
    'town-probe-pin-or-attach-failed'
  )){
    $n=@($selected|Where-Object{$_ -match [regex]::Escape($pattern)}).Count
    Write-Host (('{0}: {1}' -f $pattern,$n))
  }
  Write-Host ''
  Write-Host 'Upload ONLY SAOMD-P4.29-TOWN-PROBE-*.log from the reports folder.'
} finally {
  if(Test-Path -LiteralPath $raw){Remove-Item -LiteralPath $raw -Force -ErrorAction SilentlyContinue}
  if(Test-Path -LiteralPath $err){Remove-Item -LiteralPath $err -Force -ErrorAction SilentlyContinue}
}
