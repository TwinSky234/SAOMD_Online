<#
  M8 EARLY BOOT DIAGNOSTIC -- READ-ONLY. Does NOT install, patch, force-stop,
  clear logcat, launch game, send HTTP, change backend or touch app/player data.
  The user manually closes/reopens SAOMD. ADB logcat is captured BEFORE launch.
  Raw logcat is a TEMPORARY local file deleted after the filtered result is made.
#>
[CmdletBinding()]
param(
 [string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe',
 [string]$Serial='127.0.0.1:5595'
)
$ErrorActionPreference='Stop'
if($Serial -cne '127.0.0.1:5595'){throw 'This diagnostic is pinned to 127.0.0.1:5595.'}
if(-not (Test-Path -LiteralPath $Adb -PathType Leaf)){throw ('ADB not found: '+$Adb)}
$state=(& $Adb -s $Serial get-state 2>&1 | Out-String).Trim()
if($LASTEXITCODE -ne 0 -or $state -cne 'device'){
 throw 'Already-connected SAOMD BlueStacks 127.0.0.1:5595 was not found.'
}
$reports=Join-Path $PSScriptRoot 'reports'
if(-not (Test-Path -LiteralPath $reports -PathType Container)){
 [void](New-Item -ItemType Directory -Path $reports)
}
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$raw=Join-Path $env:TEMP ('saomd-r5-ephemeral-'+$stamp+'-'+$PID+'.log')
$err=Join-Path $env:TEMP ('saomd-r5-adb-stderr-'+$stamp+'-'+$PID+'.log')
$out=Join-Path $reports ('SAOMD-M8-Early-Boot-'+$stamp+'.log')
$child=$null
Write-Host 'M8 READ-ONLY EARLY-BOOT TRACE. No APK installation will occur.'
Write-Host 'First close SAOMD from the Android recent-apps screen. KEEP BLUESTACKS RUNNING.'
[void](Read-Host 'When the SAOMD game is completely closed, press ENTER to start log capture')
# Require a FRESH SAOMD process so early Java/native bootstrap evidence is real.
# pidof is a read-only check; this script intentionally does not force-stop apps.
$gamePid=(& $Adb -s $Serial shell pidof com.bandainamcoent.saomdeu 2>$null | Out-String).Trim()
if($gamePid -match '^\d+(?:\s+\d+)*$'){
 throw ('SAOMD process is still running (PID '+$gamePid+'). Fully close/Force Stop SAOMD from Android Settings (NOT Clear Data), then run the diagnostic again. No installation is required.')
}
try{
 # -T 1 starts with one last buffered line, then continuously follows NEW logs.
 # No logcat -c, no force-stop, no app launch/installation commands.
 $child=Start-Process -FilePath $Adb -ArgumentList @(
    '-s',$Serial,'logcat','-v','threadtime','-T','1'
   ) -RedirectStandardOutput $raw -RedirectStandardError $err -PassThru -WindowStyle Hidden
 Start-Sleep -Milliseconds 1200
 if($child.HasExited){throw 'ADB logcat capture exited early. Inspect adb executable/connection.'}
 Write-Host 'CAPTURE ACTIVE. NOW manually launch SAOMD using the normal BlueStacks app icon.'
 Write-Host 'Wait until Town loads and inspect Kirito/Character Detail (LV70 or LV1).'
 Write-Host 'Allow about 45-90 seconds so the v0.5a background verifier has time to run.'
 [void](Read-Host 'When Town and Character Detail have appeared, press ENTER to stop only the capture')
} finally {
 if($null -ne $child){
  try{$child.Refresh();if(-not $child.HasExited){Stop-Process -Id $child.Id -Force -ErrorAction SilentlyContinue}}catch(_){}
 }
 Start-Sleep -Milliseconds 500
}
try {
 if(-not (Test-Path -LiteralPath $raw -PathType Leaf)){throw 'No trace file produced.'}
 $lines=@(Get-Content -LiteralPath $raw -ErrorAction Stop)
 # Keep our own instrumentation plus the ORIGINAL v0.5a verifier result.
 # Also retain Frida/Gadget errors, which the previous collector could miss.
 $selected=@($lines | Where-Object {
   $_ -match 'SAOMD_R5K1|SAOMD_R5_OWNED|SAOMD_R5_OWNED_LOADER|SAOMD_M8_SCOUT|SAOMD_PROFILE|Frida|Gadget|GumJS|frida|FATAL EXCEPTION|Fatal signal|ReferenceError|TypeError|SyntaxError'
 } | ForEach-Object {
   $s=$_
   $s=[regex]::Replace($s,'(?i)(Authorization:\s*Bearer\s+)[A-Za-z0-9._~+/-]+','$1[REDACTED]')
   $s=[regex]::Replace($s,'(?i)("(?:access_token|refresh_token|secret|bearer|player_code)"\s*:\s*")[^"]*"','$1[REDACTED]"')
   $s
 })
 if($selected.Count -eq 0){
  'NO MATCHED STARTUP DIAGNOSTICS. Confirm that SAOMD was freshly launched after capture started.' |
   Set-Content -LiteralPath $out -Encoding UTF8
 } else {
  $selected | Set-Content -LiteralPath $out -Encoding UTF8
 }
 Write-Host ('Saved filtered M8 EARLY BOOT evidence: '+$out)
 Write-Host ('Matched diagnostic lines: '+$selected.Count)
 foreach($pattern in @('pilot-init','filter-attached','dummy-construction-loop-complete',
    'k1-init-completed-before-owned-optional-evaluation',
    'owned-optional-evaluation-completed','unavailable-k1-retained',
    'original-scout-native-factory-candidate-armed','original-native-factory-pins-unavailable',
    'original-v05a-readonly-verifier-bridge-armed',
    'original-v05a-bridge-java-class-hooks-unavailable',
    'owned-profile-verified','verified-owned-plan-ready',
    'native-owned-character-readback-pass','native-owned-roster-sync-blocked')){
   $n=@($selected | Where-Object {$_ -match [regex]::Escape($pattern)}).Count
   Write-Host (('{0}: {1}' -f $pattern,$n))
 }
 Write-Host 'Please upload ONLY the filtered SAOMD-M8-Early-Boot-*.log from reports, NOT your raw system Logcat.'
} finally {
 if(Test-Path -LiteralPath $raw){Remove-Item -LiteralPath $raw -Force -ErrorAction SilentlyContinue}
 if(Test-Path -LiteralPath $err){Remove-Item -LiteralPath $err -Force -ErrorAction SilentlyContinue}
}
