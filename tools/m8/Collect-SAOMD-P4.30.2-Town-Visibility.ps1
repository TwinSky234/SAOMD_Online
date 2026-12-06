[CmdletBinding()]
param(
  [string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe',
  [string]$Serial='127.0.0.1:5595'
)
$ErrorActionPreference='Stop'
$Package='com.bandainamcoent.saomdeu'
if($Serial -cne '127.0.0.1:5595'){throw 'Collector pinned to 5595'}
if(-not (Test-Path -LiteralPath $Adb -PathType Leaf)){throw ('ADB missing: '+$Adb)}
$state=(& $Adb -s $Serial get-state 2>&1|Out-String).Trim()
if($LASTEXITCODE -ne 0 -or $state -cne 'device'){throw 'BlueStacks 5595 not connected'}

$RepoRoot=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$reports=Join-Path $RepoRoot 'reports';if(-not (Test-Path -LiteralPath $reports -PathType Container)){[void](New-Item -ItemType Directory -Force -Path $reports)}
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$raw=Join-Path $env:TEMP ('saomd-p4302-'+$stamp+'-'+$PID+'.log')
$err=Join-Path $env:TEMP ('saomd-p4302-err-'+$stamp+'-'+$PID+'.log')
$out=Join-Path $reports ('SAOMD-P4.30.2-TOWN-VISIBILITY-'+$stamp+'.log')
$child=$null

Write-Host 'P4.30.2 SAFE VISIBILITY-ONLY PROOF.'
Write-Host 'Do NOT tap Mission/Shop yet. We are proving only launch stability + visibility.'
Write-Host 'Completely close SAOMD first; keep BlueStacks running.'
[void](Read-Host 'When SAOMD is fully closed, press ENTER')
$pidNow=(& $Adb -s $Serial shell pidof $Package 2>$null|Out-String).Trim()
if($pidNow -match '^\d+'){throw ('SAOMD still running: '+$pidNow)}

try{
 $child=Start-Process -FilePath $Adb -ArgumentList @('-s',$Serial,'logcat','-v','threadtime','-T','1') -RedirectStandardOutput $raw -RedirectStandardError $err -PassThru -WindowStyle Hidden
 Start-Sleep -Milliseconds 1200
 if($child.HasExited){throw 'logcat exited early'}
 Write-Host ''
 Write-Host 'Launch SAOMD normally and wait until Town is fully visible for at least 20 seconds.'
 Write-Host 'Take a Town screenshot.'
 Write-Host 'Do NOT tap Mission, Shop, Scout, Buy, or Announce during this proof.'
 [void](Read-Host 'If the app remains open and Town is visible, press ENTER here')
}finally{
 if($child){try{$child.Refresh();if(-not $child.HasExited){Stop-Process -Id $child.Id -Force -ErrorAction SilentlyContinue}}catch{}}
 Start-Sleep -Milliseconds 400
}
try{
 $lines=@(Get-Content -LiteralPath $raw -ErrorAction Stop)
 $selected=@($lines|Where-Object{$_ -match 'SAOMD_TOWN_P4302|SAOMD_TOWN_P4301|SAOMD_TOWN_P429|SAOMD_CONTENT|SAOMD_M8_SCOUT|Fatal signal|FATAL EXCEPTION|SIGSEGV'}|ForEach-Object{
   $s=$_;$s=[regex]::Replace($s,'(?i)(Authorization:\s*Bearer\s+)[A-Za-z0-9._~+/-]+','$1[REDACTED]');$s
 })
 if($selected.Count -eq 0){'NO MATCHED P4.30.2 DIAGNOSTICS'|Set-Content -LiteralPath $out -Encoding UTF8}else{$selected|Set-Content -LiteralPath $out -Encoding UTF8}
 Write-Host ''
 Write-Host ('Saved: '+$out)
 foreach($pattern in @('town-visibility-only-armed','town-shop-visible','town-announce-hidden','town-mission-visible','town-visibility-bootstrap-failed','town-visibility-only-arm-failed','Fatal signal','SIGSEGV')){
   $n=@($selected|Where-Object{$_ -match [regex]::Escape($pattern)}).Count
   Write-Host (('{0}: {1}' -f $pattern,$n))
 }
 Write-Host 'Upload the log and Town screenshot.'
}finally{
 Remove-Item -LiteralPath $raw,$err -Force -ErrorAction SilentlyContinue
}
