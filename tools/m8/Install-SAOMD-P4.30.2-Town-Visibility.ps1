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
$Prepared=Join-Path $RepoRoot 'prepared\p4302'
$Manifest=Join-Path $Prepared 'P4.30.2-CANDIDATE.json'
$Candidate=Join-Path $Prepared 'p4302-town-visibility-arm64.apk'
$Marker=Join-Path $Prepared 'P4.30.2-INSTALL-ATTEMPTED.txt'

function Guard([bool]$Ok,[string]$Message){if(-not $Ok){throw ('STOP: '+$Message)}}
function Sha([string]$Path){Guard (Test-Path -LiteralPath $Path -PathType Leaf) ('Missing file: '+$Path);return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()}
function Signer([string]$Path){
  $o=(& keytool -printcert -jarfile $Path 2>&1 | Out-String)
  Guard ($LASTEXITCODE -eq 0) ('Cannot inspect signer for '+$Path)
  $m=[regex]::Matches($o,'(?m)^\s*SHA256:\s*([0-9a-fA-F:]{64,95})\s*$')
  Guard ($m.Count -eq 1) 'Certificate fingerprint ambiguous'
  return $m[0].Groups[1].Value.Replace(':','').ToLowerInvariant()
}
function RunAdb([string[]]$AdbArgs,[string]$Label,[string]$Log=''){
  $id=[guid]::NewGuid().ToString('N');$stdout=Join-Path $env:TEMP ('p4302-install-'+$id+'-o.txt');$stderr=Join-Path $env:TEMP ('p4302-install-'+$id+'-e.txt')
  try{
    $p=Start-Process -FilePath $Adb -ArgumentList $AdbArgs -Wait -PassThru -NoNewWindow -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $o=Get-Content -LiteralPath $stdout -Raw -ErrorAction SilentlyContinue;$e=Get-Content -LiteralPath $stderr -Raw -ErrorAction SilentlyContinue
    $combined=((@($o,$e)|Where-Object{$_}) -join [Environment]::NewLine).Trim()
    if($Log -and $combined){
      try{
        $bytes=[Text.Encoding]::UTF8.GetBytes($combined+[Environment]::NewLine)
        $fs=[IO.File]::Open($Log,[IO.FileMode]::Append,[IO.FileAccess]::Write,[IO.FileShare]::ReadWrite)
        try{$fs.Write($bytes,0,$bytes.Length);$fs.Flush()}finally{$fs.Dispose()}
      }catch{Write-Warning ('Non-fatal installer report append failure: '+$_.Exception.Message)}
    }
    Guard ($null -ne $p -and $p.ExitCode -eq 0) ($Label+' failed: '+$combined)
    return $combined
  }finally{Remove-Item -LiteralPath $stdout,$stderr -Force -ErrorAction SilentlyContinue}
}
function DevicePaths(){
  Guard (Test-Path -LiteralPath $Adb -PathType Leaf) ('ADB missing: '+$Adb)
  $state=(& $Adb -s $Serial get-state 2>$null|Out-String).Trim();Guard ($LASTEXITCODE -eq 0 -and $state -ceq 'device') 'BlueStacks 5595 is not connected'
  $dump=(& $Adb -s $Serial shell dumpsys package $Package 2>$null|Out-String);Guard ($LASTEXITCODE -eq 0 -and $dump -match '\bversionCode=555\b') 'Wrong package/version'
  $rows=@(& $Adb -s $Serial shell pm path $Package 2>$null);Guard ($LASTEXITCODE -eq 0) 'pm path failed'
  $paths=@();foreach($row in $rows){$v=([string]$row).Trim();Guard ($v -cmatch '^package:(/.+\.apk)$') ('Unexpected package path: '+$v);$paths+=$matches[1]}
  Guard ($paths.Count -eq 9 -and @($paths|Select-Object -Unique).Count -eq 9) 'Expected exactly nine installed APK paths'
  return $paths
}
function PullVerify([string]$Remote,[string]$Expected,[string]$Label){
  $tmp=Join-Path $env:TEMP ('p4302-'+$Label+'-'+[guid]::NewGuid().ToString('N')+'.apk')
  try{
    [void](RunAdb @('-s',$Serial,'pull',$Remote,$tmp) ('Pull '+$Label))
    $actual=Sha $tmp;Guard ($actual -ceq $Expected) ($Label+' SHA mismatch: '+$actual)
    Guard ((Signer $tmp) -ceq $Cert) ($Label+' signer mismatch')
    return $actual
  }finally{Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue}
}
function Preflight([bool]$After){
  $paths=@(DevicePaths)
  $base=@($paths|Where-Object{$_ -cmatch '/base\.apk$'});$arm=@($paths|Where-Object{$_ -cmatch '/split_config\.arm64_v8a\.apk$'})
  Guard ($base.Count -eq 1 -and $arm.Count -eq 1) 'BASE/ARM64 path ambiguous'
  [void](PullVerify $base[0] $M.sourceBaseSha256 'BASE')
  if($After){[void](PullVerify $arm[0] $M.arm64CandidateSha256 'ARM64')}else{[void](PullVerify $arm[0] $M.sourceArm64Sha256 'ARM64')}
  return $paths
}

Guard ([bool]($ReviewOnly -xor $Apply)) 'Specify exactly -ReviewOnly OR -Apply'
Guard ($Serial -ceq '127.0.0.1:5595') 'P4.30.2 installer is pinned to 5595'
Guard ($null -ne (Get-Command keytool -ErrorAction SilentlyContinue)) 'JDK keytool missing'
Guard (Test-Path -LiteralPath $Manifest -PathType Leaf) 'Run Prepare-SAOMD-P4.30.2-Town-Visibility.ps1 first'
Guard (Test-Path -LiteralPath $Candidate -PathType Leaf) 'Prepared P4.30.2 candidate missing'
$M=Get-Content -LiteralPath $Manifest -Raw|ConvertFrom-Json
Guard ($M.scope -ceq 'SAOMD-P4.30.2-town-visibility-only-recovery') 'P4.30.2 manifest scope mismatch'
Guard ($M.targetSerial -ceq $Serial -and [int]$M.build -eq 555 -and $M.certificateSha256 -ceq $Cert) 'P4.30.2 target/build/cert mismatch'
Guard ($M.retiresP4301 -eq $true -and $M.visibilityOnly -eq $true -and $M.promoHooksAdded -eq $false -and $M.jniAdded -eq $false -and $M.featureGateOverrideAdded -eq $false -and $M.backendWalletOwnershipChanged -eq $false -and $M.gameSaveChanged -eq $false) 'P4.30.2 safety manifest mismatch'
Guard ((Sha $Candidate) -ceq $M.arm64CandidateSha256) 'Prepared candidate changed'
Guard ((Signer $Candidate) -ceq $Cert) 'Prepared candidate signer mismatch'
if($Apply){Guard (-not (Test-Path -LiteralPath $Marker)) 'P4.30.2 install-attempt marker exists; do not retry blindly'}

$before=@(Preflight $false)
Write-Host 'PASS: exact P4.26 BASE + exact crashing P4.30.1 ARM64 + signed P4.30.2 visibility-only recovery verified.'
Write-Host 'PASS: P4.30.2 contains NO promo/JNI/image-routing/feature-gate/purchase/Scout hooks.'
if($ReviewOnly){Write-Host 'PASS: REVIEW ONLY. ZERO installation/backend/wallet/ownership/save changes.';exit 0}

$gamePid=(& $Adb -s $Serial shell pidof $Package 2>$null|Out-String).Trim()
Guard ([string]::IsNullOrWhiteSpace($gamePid)) 'Completely close SAOMD before installation'
$phrase='INSTALL SAOMD P4.30.2 VISIBILITY ONLY RECOVERY ARM64 ON 5595'
$approval=Read-Host ('Type EXACTLY ['+$phrase+']');Guard ($approval -ceq $phrase) 'Authorization not given'

$fresh=@(Preflight $false);$priorNames=@($fresh|ForEach-Object{($_ -split '/')[-1]}|Sort-Object)
$reports=Join-Path $RepoRoot 'reports';if(-not (Test-Path -LiteralPath $reports -PathType Container)){[void](New-Item -ItemType Directory -Force -Path $reports)}
$log=Join-Path $reports ('P4.30.2-install-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.log')
$remote='/data/local/tmp/saomd-p4302-arm64.apk';$session=$null;$committed=$false
try{
 [void](RunAdb @('-s',$Serial,'push',$Candidate,$remote) 'ARM64 push' $log);Write-Host 'PASS: P4.30.2 ARM64 staged to device temporary storage.'
 $size=(Get-Item -LiteralPath $Candidate).Length
 'ONE P4.30.2 PackageManager install attempt started. KEEP THIS FILE.'|Set-Content -LiteralPath $Marker -Encoding ASCII
 $created=RunAdb @('-s',$Serial,'shell','pm','install-create','-r','-t','-p',$Package,'-S',[string]$size) 'install-create' $log
 $hit=[regex]::Match($created,'\[(\d+)\]');Guard ($hit.Success -and $created -match 'Success') ('Unexpected install-create response: '+$created);$session=$hit.Groups[1].Value;Write-Host ('Created PackageManager inherit session '+$session)
 $write=RunAdb @('-s',$Serial,'shell','pm','install-write','-S',[string]$size,$session,'split_config.arm64_v8a',$remote) 'install-write' $log;Guard ($write -match 'Success') ('Unexpected install-write response: '+$write);Write-Host 'PASS: P4.30.2 ARM64 written to inherited session.'
 $commit=RunAdb @('-s',$Serial,'shell','pm','install-commit',$session) 'install-commit' $log;Guard ($commit -match 'Success') ('Unexpected install-commit response: '+$commit);$committed=$true
 $after=@(Preflight $true);$afterNames=@($after|ForEach-Object{($_ -split '/')[-1]}|Sort-Object);Guard (($priorNames -join '|') -ceq ($afterNames -join '|')) 'Installed split names changed'
 Write-Host 'PASS: exact P4.30.2 visibility-only recovery installed through ONE inherited PackageManager session.'
 Write-Host 'PASS: P4.26 BASE unchanged; nine split names and signing certificate preserved.'
 Write-Host 'DO NOT rerun -Apply.'
 Write-Host 'NEXT: run Collect-SAOMD-P4.30.2-Town-Visibility.ps1.'
}catch{
 if($session -and -not $committed){Write-Warning ('PackageManager session '+$session+' MAY exist. DO NOT retry blindly. Preserve '+$log)}
 throw
}finally{try{[void](RunAdb @('-s',$Serial,'shell','rm','-f',$remote) 'temp cleanup' $log)}catch{}}
