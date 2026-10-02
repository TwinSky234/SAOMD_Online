<# P4.29 guarded READ-ONLY Town probe ARM64 inherited updater. #>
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
$Prepared=Join-Path $RepoRoot 'prepared\p429'
$Manifest=Join-Path $Prepared 'P4.29-CANDIDATE.json'
$Candidate=Join-Path $Prepared 'p429-town-probe-arm64.apk'
$Marker=Join-Path $Prepared 'P4.29-INSTALL-ATTEMPTED.txt'

function Guard([bool]$Ok,[string]$Message){if(-not $Ok){throw ('STOP: '+$Message)}}
function Sha([string]$Path){Guard (Test-Path -LiteralPath $Path -PathType Leaf) ('Missing file: '+$Path);return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()}
function Signer([string]$Path){
  $o=(& keytool -printcert -jarfile $Path 2>&1 | Out-String)
  Guard ($LASTEXITCODE -eq 0) ('Cannot inspect signer for '+$Path)
  $m=[regex]::Matches($o,'(?m)^\s*SHA256:\s*([0-9a-fA-F:]{64,95})\s*$')
  Guard ($m.Count -eq 1) 'Certificate fingerprint ambiguous'
  return $m[0].Groups[1].Value.Replace(':','').ToLowerInvariant()
}
function ZipEntrySha([string]$ZipPath,[string]$EntryName){
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $zip=[System.IO.Compression.ZipFile]::OpenRead($ZipPath)
  try{
    $entry=$zip.GetEntry($EntryName);Guard ($null -ne $entry) ('Missing ZIP member '+$EntryName)
    $stream=$entry.Open()
    try{
      $h=[System.Security.Cryptography.SHA256]::Create()
      try{$bytes=$h.ComputeHash($stream)}finally{$h.Dispose()}
      return ([BitConverter]::ToString($bytes)).Replace('-','').ToLowerInvariant()
    }finally{$stream.Dispose()}
  }finally{$zip.Dispose()}
}
function RunAdb([string[]]$AdbArgs,[string]$Label,[string]$Log=''){
  $id=[guid]::NewGuid().ToString('N')
  $stdout=Join-Path $env:TEMP ('p429-install-'+$id+'-stdout.txt')
  $stderr=Join-Path $env:TEMP ('p429-install-'+$id+'-stderr.txt')
  try{
    $p=Start-Process -FilePath $Adb -ArgumentList $AdbArgs -Wait -PassThru -NoNewWindow -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $o=Get-Content -LiteralPath $stdout -Raw -ErrorAction SilentlyContinue
    $e=Get-Content -LiteralPath $stderr -Raw -ErrorAction SilentlyContinue
    $combined=((@($o,$e)|Where-Object{$_}) -join [Environment]::NewLine).Trim()
    if($Log -and -not [string]::IsNullOrWhiteSpace($combined)){
      try{
        $bytes=[Text.Encoding]::UTF8.GetBytes($combined+[Environment]::NewLine)
        $fs=[IO.File]::Open($Log,[IO.FileMode]::Append,[IO.FileAccess]::Write,[IO.FileShare]::ReadWrite)
        try{$fs.Write($bytes,0,$bytes.Length);$fs.Flush()}finally{$fs.Dispose()}
      }catch{Write-Warning ('Non-fatal installer report append failure: '+$_.Exception.Message)}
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
  return $paths
}
function PullVerify([string]$Remote,[string]$ExpectedSha,[string]$Label){
  $tmp=Join-Path $env:TEMP ('p429-'+$Label+'-'+[guid]::NewGuid().ToString('N')+'.apk')
  try{
    [void](RunAdb @('-s',$Serial,'pull',$Remote,$tmp) ('Pull '+$Label))
    $actual=Sha $tmp
    Guard ($actual -ceq $ExpectedSha) ($Label+' SHA mismatch: '+$actual)
    Guard ((Signer $tmp) -ceq $Cert) ($Label+' signer mismatch')
    return $actual
  }finally{Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue}
}
function Preflight([bool]$After){
  $paths=@(DevicePaths)
  $base=@($paths|Where-Object{$_ -cmatch '/base\.apk$'})
  $arm=@($paths|Where-Object{$_ -cmatch '/split_config\.arm64_v8a\.apk$'})
  Guard ($base.Count -eq 1 -and $arm.Count -eq 1) 'BASE/ARM64 path ambiguous'
  [void](PullVerify $base[0] $M.sourceBaseSha256 'BASE')
  if($After){[void](PullVerify $arm[0] $M.arm64CandidateSha256 'ARM64')}
  else{[void](PullVerify $arm[0] $M.sourceArm64Sha256 'ARM64')}
  return $paths
}

Guard ([bool]($ReviewOnly -xor $Apply)) 'Specify exactly -ReviewOnly OR -Apply'
Guard ($Serial -ceq '127.0.0.1:5595') 'P4.29 installer is pinned to 5595'
Guard ($null -ne (Get-Command keytool -ErrorAction SilentlyContinue)) 'JDK keytool missing from PATH'
Guard (Test-Path -LiteralPath $Manifest -PathType Leaf) 'Run Prepare-SAOMD-P4.29-Town-Probe.ps1 first'
Guard (Test-Path -LiteralPath $Candidate -PathType Leaf) 'Prepared P4.29 ARM64 candidate missing'
$M=Get-Content -LiteralPath $Manifest -Raw | ConvertFrom-Json
Guard ($M.scope -ceq 'SAOMD-P4.29-readonly-town-probe-arm64-only') 'P4.29 manifest scope mismatch'
Guard ([int]$M.build -eq 555 -and $M.targetSerial -ceq $Serial) 'P4.29 target/build mismatch'
Guard ($M.certificateSha256 -ceq $Cert) 'P4.29 certificate mismatch'
Guard ($M.readOnlyProbe -eq $true -and $M.backendWalletOwnershipChanged -eq $false -and $M.gameSaveChanged -eq $false) 'P4.29 safety manifest mismatch'
Guard ((Sha $Candidate) -ceq $M.arm64CandidateSha256) 'Prepared P4.29 candidate changed'
Guard ((Signer $Candidate) -ceq $Cert) 'Prepared P4.29 candidate signer mismatch'
Guard ((ZipEntrySha $Candidate 'lib/arm64-v8a/libsaomd_boot.js.so') -ceq $M.newBootSha256) 'Prepared P4.29 boot agent mismatch'
if($Apply){Guard (-not (Test-Path -LiteralPath $Marker)) 'P4.29 install-attempt marker exists. Do NOT retry until prior attempt is understood.'}

$before=@(Preflight $false)
Write-Host 'PASS: exact P4.26 BASE + exact P4.20 ARM64 predecessor + signed P4.29 READ-ONLY candidate verified.'
if($ReviewOnly){
  Write-Host 'PASS: REVIEW ONLY. ZERO installation/backend/wallet/ownership/save changes.'
  exit 0
}

$gamePid=(& $Adb -s $Serial shell pidof $Package 2>$null | Out-String).Trim()
Guard ([string]::IsNullOrWhiteSpace($gamePid)) 'Completely close SAOMD before installation'
Write-Warning 'P4.29 changes ONLY the ARM64 embedded boot script by APPENDING a read-only Town probe.'
Write-Warning 'Original libcocos, P4.26 BASE, other seven splits and app data remain inherited.'
Write-Warning 'Do NOT uninstall, Clear Data, or retry an uncertain PackageManager session.'
$phrase='INSTALL SAOMD P4.29 READ ONLY TOWN PROBE ARM64 ON 5595'
$approval=Read-Host ('Type EXACTLY ['+$phrase+']')
Guard ($approval -ceq $phrase) 'Authorization not given'

$fresh=@(Preflight $false)
$priorNames=@($fresh|ForEach-Object{($_ -split '/')[-1]}|Sort-Object)
$remote='/data/local/tmp/saomd-p429-arm64.apk'
$session=$null;$committed=$false
$reports=Join-Path $RepoRoot 'reports'
if(-not (Test-Path -LiteralPath $reports -PathType Container)){[void](New-Item -ItemType Directory -Force -Path $reports)}
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$log=Join-Path $reports ('P4.29-install-'+$stamp+'.log')

try{
  [void](RunAdb @('-s',$Serial,'push',$Candidate,$remote) 'ARM64 push' $log)
  Write-Host 'PASS: P4.29 ARM64 staged to device temporary storage.'
  $size=(Get-Item -LiteralPath $Candidate).Length
  'ONE P4.29 PackageManager install attempt started. KEEP THIS FILE; DO NOT DELETE TO RETRY.' |
    Set-Content -LiteralPath $Marker -Encoding ASCII
  $created=RunAdb @('-s',$Serial,'shell','pm','install-create','-r','-t','-p',$Package,'-S',[string]$size) 'PackageManager install-create' $log
  $hit=[regex]::Match($created,'\[(\d+)\]')
  Guard ($hit.Success -and $created -match 'Success') ('PackageManager install-create response unexpected: '+$created)
  $session=$hit.Groups[1].Value
  Write-Host ('Created PackageManager inherit session '+$session)
  $write=RunAdb @('-s',$Serial,'shell','pm','install-write','-S',[string]$size,$session,'split_config.arm64_v8a',$remote) 'ARM64 install-write' $log
  Guard ($write -match 'Success') ('ARM64 install-write response unexpected: '+$write)
  Write-Host 'PASS: P4.29 ARM64 written to inherited session.'
  $commit=RunAdb @('-s',$Serial,'shell','pm','install-commit',$session) 'PackageManager install-commit' $log
  Guard ($commit -match 'Success') ('install-commit response unexpected: '+$commit)
  $committed=$true
  $after=@(Preflight $true)
  $afterNames=@($after|ForEach-Object{($_ -split '/')[-1]}|Sort-Object)
  Guard (($priorNames -join '|') -ceq ($afterNames -join '|')) 'Installed nine split names changed unexpectedly'
  Write-Host 'PASS: exact P4.29 READ-ONLY Town probe ARM64 installed through ONE inherited PackageManager session.'
  Write-Host 'PASS: P4.26 BASE unchanged; nine split names and signing certificate preserved.'
  Write-Host 'DO NOT rerun -Apply.'
  Write-Host 'NEXT: run Collect-SAOMD-P4.29-Town-Probe.ps1. Do NOT draw Scout during this trace.'
}catch{
  if($null -ne $session -and -not $committed){Write-Warning ('PackageManager session '+$session+' MAY exist. DO NOT retry. Preserve '+$log)}
  elseif($null -eq $session){Write-Warning ('Failure occurred before a PackageManager session was confirmed. Preserve '+$log)}
  throw
}finally{
  try{[void](RunAdb @('-s',$Serial,'shell','rm','-f',$remote) 'temporary-file cleanup' $log)}catch{}
}
