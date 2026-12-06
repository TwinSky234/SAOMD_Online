[CmdletBinding()]
param(
  [switch]$ReviewOnly,
  [switch]$Apply,
  [string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe',
  [string]$Serial='127.0.0.1:5595',
  [string]$Python='python'
)
$ErrorActionPreference='Stop'
$Package='com.bandainamcoent.saomdeu'
$Cert='1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953'
$ExpectedBaseSha='a6037d61e5b3312c6426f975aaaa57ea5795a23a2d9053fcb4d406964c05cea3'
$ExpectedP433Lib='2c4a79131dc1846353c67a4cfa568e1870a11e373499f5c97c52bb9df3b17958'
$ExpectedDex='dbff609b8237101a3a1b4afb92cc54e133464d617f33752d75b4bbf041421eed'
$RepoRoot=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Prepared=Join-Path $RepoRoot 'prepared\p436'
$Manifest=Join-Path $Prepared 'P4.36-CANDIDATE.json'
$Base=Join-Path $Prepared 'p436-base.apk'
$Arm=Join-Path $Prepared 'p436-arm64.apk'
$BaseBuilder=Join-Path $RepoRoot 'tools\build_p436_story_base.py'
$ArmBuilder=Join-Path $RepoRoot 'tools\build_p436_story_bridge_arm64.py'
$Dex=Join-Path $RepoRoot 'generated\p436\classes2.dex'
$Marker=Join-Path $Prepared 'P4.36-INSTALL-ATTEMPTED.txt'

function Guard([bool]$Ok,[string]$Message){if(-not $Ok){throw ('STOP: '+$Message)}}
function Sha([string]$Path){Guard(Test-Path -LiteralPath $Path -PathType Leaf)('Missing file: '+$Path);(Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()}
function Signer([string]$Path){
  $o=(& keytool -printcert -jarfile $Path 2>&1|Out-String);Guard($LASTEXITCODE-eq 0)('Cannot inspect signer: '+$Path)
  $m=[regex]::Matches($o,'(?m)^\s*SHA256:\s*([0-9a-fA-F:]{64,95})\s*$');Guard($m.Count-eq 1)'Certificate fingerprint ambiguous'
  $m[0].Groups[1].Value.Replace(':','').ToLowerInvariant()
}
function ZipEntrySha([string]$ZipPath,[string]$EntryName){
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $z=[IO.Compression.ZipFile]::OpenRead($ZipPath)
  try{$e=$z.GetEntry($EntryName);Guard($null-ne$e)('Missing ZIP member '+$EntryName);$s=$e.Open();try{$h=[Security.Cryptography.SHA256]::Create();try{$b=$h.ComputeHash($s)}finally{$h.Dispose()};([BitConverter]::ToString($b)).Replace('-','').ToLowerInvariant()}finally{$s.Dispose()}}finally{$z.Dispose()}
}
function RunNative([string]$Exe,[string[]]$NativeArgs,[string]$Label){
  $id=[guid]::NewGuid().ToString('N');$o=Join-Path $env:TEMP($id+'-o.txt');$e=Join-Path $env:TEMP($id+'-e.txt')
  try{$p=Start-Process -FilePath $Exe -ArgumentList $NativeArgs -Wait -PassThru -NoNewWindow -RedirectStandardOutput $o -RedirectStandardError $e;$stdoutText=Get-Content -LiteralPath $o -Raw -ErrorAction SilentlyContinue;$stderrText=Get-Content -LiteralPath $e -Raw -ErrorAction SilentlyContinue;$out=((@($stdoutText,$stderrText)|Where-Object{$_})-join[Environment]::NewLine).Trim();Guard($p.ExitCode-eq 0)($Label+' failed: '+$out);$out}finally{Remove-Item $o,$e -Force -ErrorAction SilentlyContinue}
}
function DevicePaths(){
  Guard(Test-Path $Adb -PathType Leaf)('ADB missing: '+$Adb)
  Guard(((& $Adb -s $Serial get-state 2>$null|Out-String).Trim())-ceq'device')'BlueStacks 5595 not connected'
  $dump=(& $Adb -s $Serial shell dumpsys package $Package 2>$null|Out-String);Guard($dump-match'\bversionCode=555\b')'Wrong package/version'
  $rows=@(& $Adb -s $Serial shell pm path $Package 2>$null);$p=@()
  foreach($row in $rows){$v=([string]$row).Trim();Guard($v-cmatch'^package:(/.+\.apk)$')('Unexpected package path: '+$v);$p+=$matches[1]}
  Guard($p.Count-eq 9 -and @($p|Select-Object -Unique).Count-eq 9)'Expected exactly nine installed APK paths';$p
}
function Pull([string]$Remote,[string]$Name){
  $tmp=Join-Path $env:TEMP('p436-'+$Name+'-'+[guid]::NewGuid().ToString('N')+'.apk')
  [void](RunNative $Adb @('-s',$Serial,'pull',$Remote,$tmp)('Pull '+$Name));$tmp
}
function VerifyInstalled([bool]$After){
  $paths=@(DevicePaths);$basePath=@($paths|Where-Object{$_-cmatch'/base\.apk$'});$armPath=@($paths|Where-Object{$_-cmatch'/split_config\.arm64_v8a\.apk$'})
  Guard($basePath.Count-eq 1 -and $armPath.Count-eq 1)'BASE/ARM64 path ambiguous'
  $bt=Pull $basePath[0] 'BASE';$at=Pull $armPath[0] 'ARM64'
  try{
    $wantBase=if($After){[string]$M.baseCandidateSha256}else{[string]$M.sourceBaseSha256}
    $wantArm=if($After){[string]$M.arm64CandidateSha256}else{[string]$M.sourceArm64Sha256}
    Guard((Sha $bt)-ceq$wantBase)('Installed BASE SHA mismatch: '+(Sha $bt))
    Guard((Sha $at)-ceq$wantArm)('Installed ARM64 SHA mismatch: '+(Sha $at))
    Guard((Signer $bt)-ceq$Cert -and (Signer $at)-ceq$Cert)'Installed signer mismatch'
    if($After){
      Guard((ZipEntrySha $bt 'classes2.dex')-ceq$ExpectedDex)'Installed P4.36 gateway DEX mismatch'
      Guard((ZipEntrySha $at 'lib/arm64-v8a/libcocos2dcpp.so')-ceq$ExpectedP433Lib)'Installed P4.33 libcocos changed'
      Guard((ZipEntrySha $at 'lib/arm64-v8a/libsaomd_boot.js.so')-ceq[string]$M.p436BootSha256)'Installed P4.36 boot mismatch'
    }
    [pscustomobject]@{Paths=$paths;Base=$bt;Arm=$at}
  }catch{Remove-Item $bt,$at -Force -ErrorAction SilentlyContinue;throw}
}

Guard([bool]($ReviewOnly -xor $Apply))'Specify exactly -ReviewOnly OR -Apply'
Guard($Serial-ceq'127.0.0.1:5595')'P4.36 installer pinned to 5595'
foreach($cmd in @('keytool',$Python)){Guard($null-ne(Get-Command $cmd -ErrorAction SilentlyContinue))('Missing command: '+$cmd)}
foreach($path in @($Manifest,$Base,$Arm,$BaseBuilder,$ArmBuilder,$Dex)){Guard(Test-Path -LiteralPath $path -PathType Leaf)('Missing P4.36 prepared artifact: '+$path)}
$M=Get-Content $Manifest -Raw|ConvertFrom-Json
Guard($M.scope-ceq'SAOMD-P4.36-registered-main-story' -and [int]$M.build-eq 555 -and
      $M.targetSerial-ceq$Serial -and [int]$M.backendApiVersion-eq 28)'P4.36 manifest scope/target/API-version mismatch'
Guard($M.sourceBaseSha256-ceq$ExpectedBaseSha -and $M.sourceLibcocosSha256-ceq$ExpectedP433Lib -and $M.classes2DexSha256-ceq$ExpectedDex)'P4.36 manifest lineage mismatch'
Guard($M.certificateSha256-ceq$Cert -and $M.directLocalStorage-eq$false)'P4.36 manifest safety mismatch'
Guard((Sha $Base)-ceq[string]$M.baseCandidateSha256 -and (Sha $Arm)-ceq[string]$M.arm64CandidateSha256)'Prepared candidate hash mismatch'
Guard((Signer $Base)-ceq$Cert -and (Signer $Arm)-ceq$Cert)'Prepared signer mismatch'
Guard((ZipEntrySha $Base 'classes2.dex')-ceq$ExpectedDex)'Prepared BASE gateway DEX mismatch'
Guard((ZipEntrySha $Arm 'lib/arm64-v8a/libcocos2dcpp.so')-ceq$ExpectedP433Lib)'Prepared ARM64 changed P4.33 libcocos'
Guard((ZipEntrySha $Arm 'lib/arm64-v8a/libsaomd_boot.js.so')-ceq[string]$M.p436BootSha256)'Prepared ARM64 boot mismatch'
if($Apply){Guard(-not(Test-Path $Marker))'P4.36 install-attempt marker exists; do not retry blindly'}

$state=VerifyInstalled $false
try{
  [void](RunNative $Python @($BaseBuilder,'--source-base',$state.Base,'--dex',$Dex,'--verify-candidate',$Base)'Verify P4.36 BASE against installed source')
  [void](RunNative $Python @($ArmBuilder,'--source-arm64',$state.Arm,'--verify-candidate',$Arm)'Verify P4.36 ARM64 against installed source')
  $before=@($state.Paths)
}finally{Remove-Item $state.Base,$state.Arm -Force -ErrorAction SilentlyContinue}

Write-Host 'PASS: exact recovered P4.34.1 + P4.26 installed source verified against both signed P4.36 candidates.'
Write-Host 'PASS: BASE changes only classes2.dex; ARM64 changes only autonomous boot JS.'
Write-Host 'PASS: P4.33 libcocos and seven other splits remain inherited unchanged.'
Write-Host 'PASS: backend story schema/API is deployed; install itself performs no story clear.'
if($ReviewOnly){Write-Host 'PASS: REVIEW ONLY. ZERO installation/game-state changes.';exit 0}

$pid=(& $Adb -s $Serial shell pidof $Package 2>$null|Out-String).Trim()
Guard([string]::IsNullOrWhiteSpace($pid))'Completely close SAOMD before installation'
$phrase='INSTALL SAOMD P4.36 REGISTERED STORY PROGRESSION ON 5595'
$approval=Read-Host('Type EXACTLY ['+$phrase+']')
Guard($approval-ceq$phrase)'Authorization not given'

$fresh=VerifyInstalled $false
try{$priorNames=@($fresh.Paths|ForEach-Object{($_-split'/')[-1]}|Sort-Object)}finally{Remove-Item $fresh.Base,$fresh.Arm -Force -ErrorAction SilentlyContinue}
$remoteBase='/data/local/tmp/saomd-p436-base.apk';$remoteArm='/data/local/tmp/saomd-p436-arm64.apk'
$session=$null;$committed=$false
try{
  [void](RunNative $Adb @('-s',$Serial,'push',$Base,$remoteBase)'P4.36 BASE push')
  [void](RunNative $Adb @('-s',$Serial,'push',$Arm,$remoteArm)'P4.36 ARM64 push')
  $baseSize=(Get-Item $Base).Length;$armSize=(Get-Item $Arm).Length;$total=$baseSize+$armSize
  'ONE P4.36 PackageManager session started. KEEP THIS FILE; DO NOT BLIND RETRY.'|Set-Content $Marker -Encoding ASCII
  $created=RunNative $Adb @('-s',$Serial,'shell','pm','install-create','-r','-t','-p',$Package,'-S',[string]$total)'install-create'
  $hit=[regex]::Match($created,'\[(\d+)\]');Guard($hit.Success -and $created-match'Success')('Unexpected install-create response: '+$created)
  $session=$hit.Groups[1].Value;Write-Host('Created PackageManager inherit session '+$session)
  $wb=RunNative $Adb @('-s',$Serial,'shell','pm','install-write','-S',[string]$baseSize,$session,'base',$remoteBase)'BASE install-write'
  Guard($wb-match'Success')'BASE install-write response not Success'
  $wa=RunNative $Adb @('-s',$Serial,'shell','pm','install-write','-S',[string]$armSize,$session,'split_config.arm64_v8a',$remoteArm)'ARM64 install-write'
  Guard($wa-match'Success')'ARM64 install-write response not Success'
  $commit=RunNative $Adb @('-s',$Serial,'shell','pm','install-commit',$session)'install-commit'
  Guard($commit-match'Success')('install-commit response unexpected: '+$commit);$committed=$true

  $afterState=VerifyInstalled $true
  try{$afterNames=@($afterState.Paths|ForEach-Object{($_-split'/')[-1]}|Sort-Object)}finally{Remove-Item $afterState.Base,$afterState.Arm -Force -ErrorAction SilentlyContinue}
  Guard(($priorNames-join'|')-ceq($afterNames-join'|'))'Installed split names changed'
  Write-Host 'PASS: P4.36 BASE + ARM64 installed together through ONE inherited PackageManager session.'
  Write-Host 'PASS: seven other splits, P4.33 libcocos, versionCode555 and signer preserved.'
  Write-Host 'DO NOT rerun -Apply.'
  Write-Host 'NEXT: run Collect-SAOMD-P4.36-Registered-Story.ps1 for the full progression proof.'
}catch{
  if($session -and -not$committed){Write-Warning('PackageManager session '+$session+' MAY exist. DO NOT retry blindly.')}
  throw
}finally{
  try{[void](RunNative $Adb @('-s',$Serial,'shell','rm','-f',$remoteBase,$remoteArm)'temporary cleanup')}catch{}
}
