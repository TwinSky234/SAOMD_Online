<# P4.30.1 guarded scoped original Town restoration ARM64 inherited updater. #>
[CmdletBinding()]
param(
  [switch]$ReviewOnly,
  [switch]$Apply,
  [string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe',
  [string]$Serial='127.0.0.1:5595'
)

$ErrorActionPreference='Stop'
$Package='com.bandainamcoent.saomdeu'
$Cert='1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953'
$RepoRoot=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Prepared=Join-Path $RepoRoot 'prepared\p4301'
$Manifest=Join-Path $Prepared 'P4.30.1-CANDIDATE.json'
$Candidate=Join-Path $Prepared 'p4301-town-restore-arm64.apk'
$Marker=Join-Path $Prepared 'P4.30.1-INSTALL-ATTEMPTED.txt'

function Guard([bool]$Ok,[string]$Message){if(-not $Ok){throw ('STOP: '+$Message)}}
function Sha([string]$Path){
  Guard (Test-Path -LiteralPath $Path -PathType Leaf) ('Missing file: '+$Path)
  return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}
function Signer([string]$Path){
  $o=(& keytool -printcert -jarfile $Path 2>&1 | Out-String)
  Guard ($LASTEXITCODE -eq 0) ('Cannot inspect signer for '+$Path)
  $m=[regex]::Matches($o,'(?m)^\s*SHA256:\s*([0-9a-fA-F:]{64,95})\s*$')
  Guard ($m.Count -eq 1) 'Certificate fingerprint ambiguous'
  return $m[0].Groups[1].Value.Replace(':','').ToLowerInvariant()
}
function RunAdb([string[]]$AdbArgs,[string]$Label,[string]$Log=''){
  $id=[guid]::NewGuid().ToString('N')
  $stdout=Join-Path $env:TEMP ('p4301-install-'+$id+'-stdout.txt')
  $stderr=Join-Path $env:TEMP ('p4301-install-'+$id+'-stderr.txt')
  try{
    $p=Start-Process -FilePath $Adb -ArgumentList $AdbArgs -Wait -PassThru -NoNewWindow -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $o=Get-Content -LiteralPath $stdout -Raw -ErrorAction SilentlyContinue
    $e=Get-Content -LiteralPath $stderr -Raw -ErrorAction SilentlyContinue
    $combined=((@($o,$e)|Where-Object{$_}) -join [Environment]::NewLine).Trim()
    if($Log -and -not [string]::IsNullOrWhiteSpace($combined)){
      try{
        $dir=Split-Path -Parent $Log
        if($dir -and -not (Test-Path -LiteralPath $dir -PathType Container)){
          [void](New-Item -ItemType Directory -Force -Path $dir)
        }
        $bytes=[Text.Encoding]::UTF8.GetBytes($combined+[Environment]::NewLine)
        $fs=[IO.File]::Open($Log,[IO.FileMode]::Append,[IO.FileAccess]::Write,[IO.FileShare]::ReadWrite)
        try{$fs.Write($bytes,0,$bytes.Length);$fs.Flush()}finally{$fs.Dispose()}
      }catch{
        Write-Warning ('Non-fatal installer report append failure: '+$_.Exception.Message)
      }
    }
    Guard ($null -ne $p -and $p.ExitCode -eq 0) ($Label+' failed: '+$combined)
    return $combined
  }finally{
    Remove-Item -LiteralPath $stdout,$stderr -Force -ErrorAction SilentlyContinue
  }
}
function DevicePaths(){
  Guard (Test-Path -LiteralPath $Adb -PathType Leaf) ('ADB missing: '+$Adb)
  $state=(& $Adb -s $Serial get-state 2>$null | Out-String).Trim()
  Guard ($LASTEXITCODE -eq 0 -and $state -ceq 'device') 'BlueStacks 5595 is not connected'
  $dump=(& $Adb -s $Serial shell dumpsys package $Package 2>$null | Out-String)
  Guard ($LASTEXITCODE -eq 0 -and $dump -match '\bversionCode=555\b') 'Wrong package/version'
  $rows=@(& $Adb -s $Serial shell pm path $Package 2>$null)
  Guard ($LASTEXITCODE -eq 0) 'pm path failed'
  $paths=@()
  foreach($row in $rows){
    $v=([string]$row).Trim()
    Guard ($v -cmatch '^package:(/.+\.apk)$') ('Unexpected package path: '+$v)
    $paths+=$matches[1]
  }
  Guard ($paths.Count -eq 9 -and @($paths|Select-Object -Unique).Count -eq 9) 'Expected exactly nine installed APK paths'
  Guard (@($paths|Where-Object{$_ -cmatch '/base\.apk$'}).Count -eq 1) 'BASE path ambiguous'
  Guard (@($paths|Where-Object{$_ -cmatch '/split_config\.arm64_v8a\.apk$'}).Count -eq 1) 'ARM64 path ambiguous'
  return $paths
}
function PullVerify([string]$Remote,[string]$ExpectedSha,[string]$Label){
  $tmp=Join-Path $env:TEMP ('p4301-'+$Label+'-'+[guid]::NewGuid().ToString('N')+'.apk')
  try{
    [void](RunAdb @('-s',$Serial,'pull',$Remote,$tmp) ('Pull '+$Label))
    $actual=Sha $tmp
    Guard ($actual -ceq $ExpectedSha) ($Label+' SHA mismatch: expected '+$ExpectedSha+' found '+$actual)
    Guard ((Signer $tmp) -ceq $Cert) ($Label+' signing certificate mismatch')
    return $actual
  }finally{
    Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
  }
}
function Preflight([bool]$After){
  $paths=@(DevicePaths)
  $base=@($paths|Where-Object{$_ -cmatch '/base\.apk$'})[0]
  $arm=@($paths|Where-Object{$_ -cmatch '/split_config\.arm64_v8a\.apk$'})[0]
  [void](PullVerify $base ([string]$M.sourceBaseSha256) 'BASE')
  if($After){
    [void](PullVerify $arm ([string]$M.arm64CandidateSha256) 'ARM64')
  }else{
    [void](PullVerify $arm ([string]$M.sourceArm64Sha256) 'ARM64')
  }
  return $paths
}

Guard ([bool]($ReviewOnly -xor $Apply)) 'Specify exactly -ReviewOnly OR -Apply'
Guard ($Serial -ceq '127.0.0.1:5595') 'P4.30.1 installer is pinned to 5595'
Guard ($null -ne (Get-Command keytool -ErrorAction SilentlyContinue)) 'JDK keytool missing from PATH'
Guard (Test-Path -LiteralPath $Manifest -PathType Leaf) 'Run Prepare-SAOMD-P4.30.1-Town-Restore.ps1 first'
Guard (Test-Path -LiteralPath $Candidate -PathType Leaf) 'Prepared P4.30.1 ARM64 candidate missing'

$M=Get-Content -LiteralPath $Manifest -Raw | ConvertFrom-Json
Guard ($M.scope -ceq 'SAOMD-P4.30.1-town-hook-conflict-hotfix-arm64-only') 'P4.30.1 manifest scope mismatch'
Guard ([int]$M.build -eq 555 -and $M.targetSerial -ceq $Serial) 'P4.30.1 target/build mismatch'
Guard ($M.certificateSha256 -ceq $Cert) 'P4.30.1 certificate mismatch'
Guard ($M.retiresP429BeforeRestore -eq $true -and
       $M.releaseGateEntryPinRemoved -eq $true -and
       $M.overlayUiAdded -eq $false -and
       $M.backendWalletOwnershipChanged -eq $false -and
       $M.gameSaveChanged -eq $false) 'P4.30.1 safety manifest mismatch'
Guard ((Sha $Candidate) -ceq $M.arm64CandidateSha256) 'Prepared P4.30.1 candidate changed'
Guard ((Signer $Candidate) -ceq $Cert) 'Prepared P4.30.1 candidate signer mismatch'
if($Apply){
  Guard (-not (Test-Path -LiteralPath $Marker)) 'P4.30.1 install-attempt marker exists. Do NOT retry until any prior attempt is understood.'
}

$before=@(Preflight $false)
Write-Host 'PASS: exact P4.26 BASE + exact prepared-source P4.30 ARM64 + signed P4.30.1 hotfix candidate verified.'
Write-Host 'PASS: P4.30.1 retires P4.29 before scoped Town restoration; no global gate, overlay UI, wallet, ownership or save mutation.'
if($ReviewOnly){
  Write-Host 'PASS: REVIEW ONLY. ZERO installation/backend/wallet/ownership/save changes.'
  exit 0
}

$gamePid=(& $Adb -s $Serial shell pidof $Package 2>$null | Out-String).Trim()
Guard ([string]::IsNullOrWhiteSpace($gamePid)) 'Completely close SAOMD before installation'
Write-Warning 'P4.30.1 changes ONLY the ARM64 embedded boot script and preserves P4.26 BASE + the other seven splits.'
Write-Warning 'Do NOT uninstall, Clear Data, or retry an uncertain PackageManager session.'
$phrase='INSTALL SAOMD P4.30.1 TOWN HOTFIX ARM64 ON 5595'
$approval=Read-Host ('Type EXACTLY ['+$phrase+']')
Guard ($approval -ceq $phrase) 'Authorization not given'

$fresh=@(Preflight $false)
$priorNames=@($fresh|ForEach-Object{($_ -split '/')[-1]}|Sort-Object)
$remote='/data/local/tmp/saomd-p4301-arm64.apk'
$session=$null
$committed=$false
$reports=Join-Path $RepoRoot 'reports'
if(-not (Test-Path -LiteralPath $reports -PathType Container)){
  [void](New-Item -ItemType Directory -Force -Path $reports)
}
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$log=Join-Path $reports ('P4.30.1-install-'+$stamp+'.log')

try{
  [void](RunAdb @('-s',$Serial,'push',$Candidate,$remote) 'ARM64 push' $log)
  Write-Host 'PASS: P4.30.1 ARM64 staged to device temporary storage.'
  $size=(Get-Item -LiteralPath $Candidate).Length

  Guard (-not (Test-Path -LiteralPath $Marker)) 'P4.30.1 install-attempt marker already exists'
  $markerText='ONE P4.30.1 PackageManager install attempt started. KEEP THIS FILE; DO NOT DELETE TO RETRY.'
  $fs=[IO.File]::Open($Marker,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
  try{
    $bytes=[Text.Encoding]::UTF8.GetBytes($markerText)
    $fs.Write($bytes,0,$bytes.Length)
    $fs.Flush()
  }finally{$fs.Dispose()}

  $created=RunAdb @('-s',$Serial,'shell','pm','install-create','-r','-t','-p',$Package,'-S',[string]$size) 'PackageManager install-create' $log
  $hit=[regex]::Match($created,'\[(\d+)\]')
  Guard ($hit.Success -and $created -match 'Success') ('PackageManager install-create response unexpected: '+$created)
  $session=$hit.Groups[1].Value
  Write-Host ('Created PackageManager inherit session '+$session)

  $write=RunAdb @('-s',$Serial,'shell','pm','install-write','-S',[string]$size,$session,'split_config.arm64_v8a',$remote) 'ARM64 install-write' $log
  Guard ($write -match 'Success') ('ARM64 install-write response unexpected: '+$write)
  Write-Host 'PASS: P4.30.1 ARM64 written to inherited session.'

  $commit=RunAdb @('-s',$Serial,'shell','pm','install-commit',$session) 'PackageManager install-commit' $log
  Guard ($commit -match 'Success') ('install-commit response unexpected: '+$commit)
  $committed=$true

  $after=@(Preflight $true)
  $afterNames=@($after|ForEach-Object{($_ -split '/')[-1]}|Sort-Object)
  Guard (($priorNames -join '|') -ceq ($afterNames -join '|')) 'Installed nine split names changed unexpectedly'

  Write-Host 'PASS: exact P4.30.1 Town hotfix ARM64 installed through ONE inherited PackageManager session.'
  Write-Host 'PASS: P4.26 BASE unchanged; nine split names and signing certificate preserved.'
  Write-Host 'DO NOT rerun -Apply.'
  Write-Host 'NEXT: run Collect-SAOMD-P4.30.1-Town-Hotfix.ps1. Do NOT draw Scout or buy anything during this proof.'
}catch{
  if($null -ne $session -and -not $committed){
    Write-Warning ('PackageManager session '+$session+' MAY exist. DO NOT retry. Preserve '+$log)
  }elseif($null -eq $session){
    Write-Warning ('Failure occurred before a PackageManager session was confirmed. Preserve '+$log)
  }
  throw
}finally{
  try{[void](RunAdb @('-s',$Serial,'shell','rm','-f',$remote) 'temporary-file cleanup' $log)}catch{}
}
