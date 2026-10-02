[CmdletBinding()]
param(
  [string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe',
  [string]$Serial='127.0.0.1:5595'
)

$ErrorActionPreference='Stop'
$Package='com.bandainamcoent.saomdeu'
$RemoteDir='/sdcard/Android/data/com.bandainamcoent.saomdeu/files/banner-preview'
$Targets=@(
  [pscustomobject]@{Name='20023_scout_top.png';Bytes=262294;Sha='599b9c622cd6ddd2a31fefdb3038f56148dbb0697d78f78fbe90b2bd0e503543'},
  [pscustomobject]@{Name='20091_scout_top_s.png';Bytes=257556;Sha='11712ae288f8035428b3dc5985941377908c0fea2cb6887c7670c54724d11a7b'}
)

function Guard([bool]$Ok,[string]$Message){if(-not $Ok){throw ('STOP: '+$Message)}}
function Sha([string]$Path){return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()}
function RunAdb([string[]]$AdbArgs,[string]$Label){
  $id=[guid]::NewGuid().ToString('N')
  $stdout=Join-Path $env:TEMP ('p426-collect-'+$id+'-stdout.txt')
  $stderr=Join-Path $env:TEMP ('p426-collect-'+$id+'-stderr.txt')
  try{
    $p=Start-Process -FilePath $Adb -ArgumentList $AdbArgs -Wait -PassThru -NoNewWindow -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $o=Get-Content -LiteralPath $stdout -Raw -ErrorAction SilentlyContinue
    $e=Get-Content -LiteralPath $stderr -Raw -ErrorAction SilentlyContinue
    $combined=((@($o,$e)|Where-Object{$_}) -join "`n").Trim()
    Guard ($null -ne $p -and $p.ExitCode -eq 0) ($Label+' failed: '+$combined)
    return $combined
  }finally{Remove-Item -LiteralPath $stdout,$stderr -Force -ErrorAction SilentlyContinue}
}
function PullExact([string]$Remote,[string]$Local,[int64]$Bytes,[string]$ExpectedSha,[bool]$Required){
  Remove-Item -LiteralPath $Local -Force -ErrorAction SilentlyContinue
  $id=[guid]::NewGuid().ToString('N')
  $stdout=Join-Path $env:TEMP ('p426-pull-'+$id+'-stdout.txt')
  $stderr=Join-Path $env:TEMP ('p426-pull-'+$id+'-stderr.txt')
  try{
    $p=Start-Process -FilePath $Adb -ArgumentList @('-s',$Serial,'pull',$Remote,$Local) -Wait -PassThru -NoNewWindow -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    if($null -eq $p -or $p.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $Local -PathType Leaf)){
      if($Required){throw ('STOP: Required exact banner file could not be pulled: '+$Remote)}
      return $false
    }
    $item=Get-Item -LiteralPath $Local
    if($item.Length -ne $Bytes -or (Sha $Local) -cne $ExpectedSha){
      if($Required){throw ('STOP: Existing banner file is not the exact verified original: '+$Remote)}
      return $false
    }
    return $true
  }finally{Remove-Item -LiteralPath $stdout,$stderr -Force -ErrorAction SilentlyContinue}
}

Guard ($Serial -ceq '127.0.0.1:5595') 'Collector is pinned to BlueStacks 5595'
Guard (Test-Path -LiteralPath $Adb -PathType Leaf) ('ADB missing: '+$Adb)
$state=(& $Adb -s $Serial get-state 2>$null | Out-String).Trim()
Guard ($LASTEXITCODE -eq 0 -and $state -ceq 'device') 'BlueStacks 5595 is not connected'
$pid0=(& $Adb -s $Serial shell pidof $Package 2>$null | Out-String).Trim()
Guard ([string]::IsNullOrWhiteSpace($pid0)) 'Completely close SAOMD first. Do NOT Clear Data.'

$RepoRoot=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$reports=Join-Path $RepoRoot 'reports'
if(-not (Test-Path -LiteralPath $reports -PathType Container)){[void](New-Item -ItemType Directory -Force -Path $reports)}
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$runDir=Join-Path $reports ('P426-ContentSync-'+$stamp)
$backupDir=Join-Path $runDir 'verified-backup'
[void](New-Item -ItemType Directory -Force -Path $backupDir)
$raw=Join-Path $env:TEMP ('saomd-p426-content-'+$stamp+'-'+[guid]::NewGuid().ToString('N')+'.log')
$err=Join-Path $env:TEMP ('saomd-p426-content-err-'+$stamp+'-'+[guid]::NewGuid().ToString('N')+'.log')
$out=Join-Path $runDir ('SAOMD-P4.26-CONTENT-SYNC-'+$stamp+'.log')
$child=$null
$fallback=$false

Write-Host ''
Write-Host '=== P4.26 AUTOMATIC CONTENT SYNC TEST ==='
Write-Host 'This removes ONLY the two exact verified cached Scout banner images after backing them up.'
Write-Host 'It does NOT touch APKs, saves, ownership, wallet or backend data.'
Write-Host 'DO NOT draw.'
Write-Host ''

foreach($t in $Targets){
  $remote=$RemoteDir+'/'+$t.Name
  $backup=Join-Path $backupDir $t.Name
  Guard (PullExact $remote $backup $t.Bytes $t.Sha $true) ('Could not back up '+$t.Name)
  Write-Host ('PASS: backed up exact verified '+$t.Name)
}

foreach($t in $Targets){
  [void](RunAdb @('-s',$Serial,'shell','rm','-f',($RemoteDir+'/'+$t.Name)) ('Remove cached '+$t.Name))
}
Write-Host 'PASS: removed ONLY the two verified banner cache files for the download test.'

& $Adb -s $Serial logcat -c | Out-Null
$child=Start-Process -FilePath $Adb -ArgumentList @('-s',$Serial,'logcat','-v','threadtime') -RedirectStandardOutput $raw -RedirectStandardError $err -PassThru -WindowStyle Hidden
Start-Sleep -Milliseconds 800
Guard (-not $child.HasExited) 'logcat capture exited early'

try{
  Write-Host 'Launching SAOMD...'
  & $Adb -s $Serial shell monkey -p $Package -c android.intent.category.LAUNCHER 1 | Out-Null
  Guard ($LASTEXITCODE -eq 0) 'Could not launch SAOMD'
  Write-Host ''
  Write-Host 'When Link Start appears, enter the game and wait until TOWN is fully loaded.'
  Write-Host 'Do NOT open Scout yet and do NOT draw.'
  [void](Read-Host 'Once Town is fully visible, wait about 5 seconds, then press ENTER here')
  Start-Sleep -Seconds 20
}finally{
  if($null -ne $child){
    try{$child.Refresh();if(-not $child.HasExited){Stop-Process -Id $child.Id -Force -ErrorAction SilentlyContinue}}catch{}
  }
  Start-Sleep -Milliseconds 500
}

$downloaded=@{}
foreach($t in $Targets){
  $probe=Join-Path $runDir ('downloaded-'+$t.Name)
  $downloaded[$t.Name]=PullExact ($RemoteDir+'/'+$t.Name) $probe $t.Bytes $t.Sha $false
}

if(-not ($downloaded['20023_scout_top.png'] -and $downloaded['20091_scout_top_s.png'])){
  $fallback=$true
  Write-Warning 'Automatic sync did not restore both exact files. Restoring the verified local backups so Scout artwork is not left broken.'
  foreach($t in $Targets){
    $backup=Join-Path $backupDir $t.Name
    [void](RunAdb @('-s',$Serial,'push',$backup,($RemoteDir+'/'+$t.Name)) ('Fallback restore '+$t.Name))
  }
}

$lines=@()
if(Test-Path -LiteralPath $raw -PathType Leaf){$lines=@(Get-Content -LiteralPath $raw)}
$selected=@($lines | Where-Object {
  $_ -match 'SAOMD_CONTENT|SAOMD_AUTOSTART|SAOMD_PROFILE|SAOMD_M8_SCOUT|AndroidRuntime|Fatal signal|SIGSEGV'
})
$syncStart=[bool]($selected -match 'SAOMD_CONTENT.*p426-sync-start')
$d20023=[bool]($selected -match 'SAOMD_CONTENT.*p426-downloaded banner-preview/20023_scout_top\.png')
$d20091=[bool]($selected -match 'SAOMD_CONTENT.*p426-downloaded banner-preview/20091_scout_top_s\.png')
$complete=[bool]($selected -match 'SAOMD_CONTENT.*p426-sync-complete')
$failed=[bool]($selected -match 'SAOMD_CONTENT.*p426-sync-failed')
$paid=[bool]($selected -match 'scout-r5-jni-single-draw-enter|scout-r5-jni-eleven-draw-enter')
$segv=[bool]($selected -match 'SIGSEGV|Fatal signal 11')

$header=@(
  'P4.26_CONTENT_SYNC_CAPTURE',
  ('CapturedAt='+$stamp),
  ('AutoDownloaded20023='+[bool]$downloaded['20023_scout_top.png']),
  ('AutoDownloaded20091='+[bool]$downloaded['20091_scout_top_s.png']),
  ('SyncStartSeen='+$syncStart),
  ('Downloaded20023MarkerSeen='+$d20023),
  ('Downloaded20091MarkerSeen='+$d20091),
  ('SyncCompleteSeen='+$complete),
  ('SyncFailedSeen='+$failed),
  ('FallbackRestoreUsed='+$fallback),
  ('PaidDrawMarkerSeen='+$paid),
  ('NewSigsegvSeen='+$segv),
  'ExpectedBackendManifestRevision=1',
  ''
)
@($header+$selected)|Set-Content -LiteralPath $out -Encoding UTF8

Remove-Item -LiteralPath $raw,$err -Force -ErrorAction SilentlyContinue
Write-Host ''
Write-Host ('Saved: '+$out)
Write-Host ('AutoDownloaded20023: '+[bool]$downloaded['20023_scout_top.png'])
Write-Host ('AutoDownloaded20091: '+[bool]$downloaded['20091_scout_top_s.png'])
Write-Host ('SyncStartSeen: '+$syncStart)
Write-Host ('SyncCompleteSeen: '+$complete)
Write-Host ('SyncFailedSeen: '+$failed)
Write-Host ('FallbackRestoreUsed: '+$fallback)
Write-Host ('PaidDrawMarkerSeen: '+$paid)
Write-Host ('NewSigsegvSeen: '+$segv)
Write-Host ''
Write-Host 'UPLOAD THE SAVED P4.26 CONTENT SYNC LOG HERE. Do not draw yet.'