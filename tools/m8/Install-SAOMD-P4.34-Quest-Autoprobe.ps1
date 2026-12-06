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
$ExpectedP420Boot='f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69'
$ExpectedConfig='130ab9bb72ab62fe821625880ffe2de891da878ccf2aefefe53f9396a2070005'
$RepoRoot=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Builder=Join-Path $RepoRoot 'tools\build_p434_quest_autoprobe_arm64.py'
$Prepared=Join-Path $RepoRoot 'prepared\p434'
$Manifest=Join-Path $Prepared 'P4.34-CANDIDATE.json'
$Candidate=Join-Path $Prepared 'p434-quest-autoprobe-arm64.apk'
$Marker=Join-Path $Prepared 'P4.34-INSTALL-ATTEMPTED.txt'

function Guard([bool]$Ok,[string]$Message){if(-not $Ok){throw ('STOP: '+$Message)}}
function Sha([string]$Path){Guard (Test-Path -LiteralPath $Path -PathType Leaf) ('Missing file: '+$Path);(Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()}
function Signer([string]$Path){
  $o=(& keytool -printcert -jarfile $Path 2>&1|Out-String);Guard ($LASTEXITCODE -eq 0) ('Cannot inspect signer: '+$Path)
  $m=[regex]::Matches($o,'(?m)^\s*SHA256:\s*([0-9a-fA-F:]{64,95})\s*$');Guard ($m.Count -eq 1) 'Certificate fingerprint ambiguous'
  $m[0].Groups[1].Value.Replace(':','').ToLowerInvariant()
}
function ZipEntrySha([string]$ZipPath,[string]$EntryName){
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $z=[IO.Compression.ZipFile]::OpenRead($ZipPath)
  try{
    $e=$z.GetEntry($EntryName);Guard ($null -ne $e) ('Missing ZIP member '+$EntryName)
    $s=$e.Open();try{$h=[Security.Cryptography.SHA256]::Create();try{$b=$h.ComputeHash($s)}finally{$h.Dispose()};([BitConverter]::ToString($b)).Replace('-','').ToLowerInvariant()}finally{$s.Dispose()}
  }finally{$z.Dispose()}
}
function RunNative([string]$Exe,[string[]]$NativeArgs,[string]$Label){
  $id=[guid]::NewGuid().ToString('N');$o=Join-Path $env:TEMP ($id+'-o.txt');$e=Join-Path $env:TEMP ($id+'-e.txt')
  try{
    $p=Start-Process -FilePath $Exe -ArgumentList $NativeArgs -Wait -PassThru -NoNewWindow -RedirectStandardOutput $o -RedirectStandardError $e
    $stdoutText=Get-Content -LiteralPath $o -Raw -ErrorAction SilentlyContinue
    $stderrText=Get-Content -LiteralPath $e -Raw -ErrorAction SilentlyContinue
    $out=((@($stdoutText,$stderrText)|Where-Object{$_}) -join [Environment]::NewLine).Trim()
    Guard ($p.ExitCode -eq 0) ($Label+' failed: '+$out);$out
  }finally{Remove-Item $o,$e -Force -ErrorAction SilentlyContinue}
}
function Paths(){
  Guard (Test-Path $Adb -PathType Leaf) ('ADB missing: '+$Adb)
  Guard ((& $Adb -s $Serial get-state 2>$null|Out-String).Trim() -ceq 'device') 'BlueStacks 5595 not connected'
  $dump=(& $Adb -s $Serial shell dumpsys package $Package 2>$null|Out-String)
  Guard ($dump -match '\bversionCode=555\b') 'Wrong package/version'
  $rows=@(& $Adb -s $Serial shell pm path $Package 2>$null)
  $p=@();foreach($r in $rows){$v=([string]$r).Trim();Guard ($v -cmatch '^package:(/.+\.apk)$') ('Unexpected package path: '+$v);$p+=$matches[1]}
  Guard ($p.Count -eq 9 -and @($p|Select-Object -Unique).Count -eq 9) 'Expected exactly nine installed APK paths';$p
}
function Pull([string]$Remote,[string]$Name){
  $tmp=Join-Path $env:TEMP ('p434-'+$Name+'-'+[guid]::NewGuid().ToString('N')+'.apk')
  [void](RunNative $Adb @('-s',$Serial,'pull',$Remote,$tmp) ('Pull '+$Name));$tmp
}
function VerifyCurrent(){
  $paths=@(Paths);$base=@($paths|Where-Object{$_ -cmatch '/base\.apk$'});$arm=@($paths|Where-Object{$_ -cmatch '/split_config\.arm64_v8a\.apk$'})
  Guard ($base.Count -eq 1 -and $arm.Count -eq 1) 'BASE/ARM64 path ambiguous'
  $bt=Pull $base[0] 'BASE';$at=Pull $arm[0] 'ARM64'
  try{
    Guard ((Sha $bt) -ceq $ExpectedBaseSha) 'Installed BASE is not exact P4.26'
    Guard ((Signer $bt) -ceq $Cert -and (Signer $at) -ceq $Cert) 'Signer mismatch'
    Guard ((Sha $at) -ceq [string]$M.sourceArm64Sha256) 'Installed ARM64 is no longer exact reviewed P4.33 predecessor'
    Guard ((ZipEntrySha $at 'lib/arm64-v8a/libcocos2dcpp.so') -ceq $ExpectedP433Lib) 'Installed libcocos is not exact P4.33'
    Guard ((ZipEntrySha $at 'lib/arm64-v8a/libsaomd_boot.js.so') -ceq $ExpectedP420Boot) 'Installed boot is not exact P4.20'
    Guard ((ZipEntrySha $at 'lib/arm64-v8a/libsaomd_gadget.config.so') -ceq $ExpectedConfig) 'Installed Gadget config is not exact script-mode config'
    Copy-Item $at ($at+'.keep')
    return [pscustomobject]@{Paths=$paths;SourceArm=($at+'.keep')}
  }finally{Remove-Item $bt,$at -Force -ErrorAction SilentlyContinue}
}

Guard ([bool]($ReviewOnly -xor $Apply)) 'Specify exactly -ReviewOnly OR -Apply'
Guard ($Serial -ceq '127.0.0.1:5595') 'P4.34 installer pinned to 5595'
foreach($cmd in @('keytool',$Python)){Guard ($null -ne (Get-Command $cmd -ErrorAction SilentlyContinue)) ('Missing command: '+$cmd)}
Guard (Test-Path $Manifest -PathType Leaf) 'Run Prepare-SAOMD-P4.34-Quest-Autoprobe.ps1 first'
Guard (Test-Path $Candidate -PathType Leaf) 'Prepared P4.34 candidate missing'
$M=Get-Content -LiteralPath $Manifest -Raw|ConvertFrom-Json
Guard ($M.scope -ceq 'SAOMD-P4.34-autonomous-quest-probe-ARM64-only') 'P4.34 manifest scope mismatch'
Guard ($M.sourceLibcocosSha256 -ceq $ExpectedP433Lib -and $M.sourceBootSha256 -ceq $ExpectedP420Boot -and
       $M.gadgetConfigSha256 -ceq $ExpectedConfig -and $M.gadgetConfigMode -ceq 'script') 'P4.34 lineage hashes mismatch'
Guard ($M.libcocosChanged -eq $false -and $M.gadgetChanged -eq $false -and $M.gadgetConfigChanged -eq $false -and
       $M.manifestChanged -eq $false -and $M.backendWritten -eq $false -and $M.nativeSaveModified -eq $false -and
       $M.walletModified -eq $false -and $M.ownershipModified -eq $false -and $M.scoutModified -eq $false) 'P4.34 safety manifest mismatch'
Guard ((Sha $Candidate) -ceq [string]$M.arm64CandidateSha256) 'Prepared P4.34 candidate changed'
Guard ((Signer $Candidate) -ceq $Cert) 'Prepared P4.34 signer mismatch'
Guard ((ZipEntrySha $Candidate 'lib/arm64-v8a/libcocos2dcpp.so') -ceq $ExpectedP433Lib) 'Candidate changed P4.33 libcocos'
Guard ((ZipEntrySha $Candidate 'lib/arm64-v8a/libsaomd_boot.js.so') -ceq [string]$M.patchedBootSha256) 'Candidate P4.34 boot mismatch'
Guard ((ZipEntrySha $Candidate 'lib/arm64-v8a/libsaomd_gadget.config.so') -ceq $ExpectedConfig) 'Candidate changed Gadget config'
if($Apply){Guard (-not (Test-Path $Marker)) 'P4.34 install-attempt marker exists; do not retry blindly'}

$state=VerifyCurrent
try{[void](RunNative $Python @($Builder,'--source-arm64',$state.SourceArm,'--verify-candidate',$Candidate) 'Verify exact P4.34 candidate against installed P4.33 source')}
finally{Remove-Item $state.SourceArm -Force -ErrorAction SilentlyContinue}
Write-Host 'PASS: exact installed P4.33 source + exact P4.26 BASE + signed P4.34 autonomous-probe candidate verified.'
Write-Host 'PASS: only autonomous boot JS changes; P4.33 libcocos, Gadget script config, manifest and all other payloads remain intact.'
Write-Host 'PASS: probe is read-only and uses Android logcat; no PC Frida listen session is required.'
if($ReviewOnly){Write-Host 'PASS: REVIEW ONLY. ZERO installation/backend/wallet/ownership/save changes.';exit 0}

$pidText=(& $Adb -s $Serial shell pidof $Package 2>$null|Out-String).Trim()
Guard ([string]::IsNullOrWhiteSpace($pidText)) 'Completely close SAOMD before installation'
$phrase='INSTALL SAOMD P4.34 AUTONOMOUS QUEST PROBE ARM64 ON 5595'
$approval=Read-Host ('Type EXACTLY ['+$phrase+']')
Guard ($approval -ceq $phrase) 'Authorization not given'

$fresh=VerifyCurrent
try{$before=@($fresh.Paths)}finally{Remove-Item $fresh.SourceArm -Force -ErrorAction SilentlyContinue}
$beforeNames=@($before|ForEach-Object{($_ -split '/')[-1]}|Sort-Object)
$remote='/data/local/tmp/saomd-p434-arm64.apk';$session=$null;$committed=$false
try{
  [void](RunNative $Adb @('-s',$Serial,'push',$Candidate,$remote) 'ARM64 push')
  Write-Host 'PASS: P4.34 ARM64 staged to temporary device storage.'
  $size=(Get-Item $Candidate).Length
  'ONE P4.34 PackageManager install attempt started. KEEP THIS FILE.'|Set-Content -LiteralPath $Marker -Encoding ASCII
  $created=RunNative $Adb @('-s',$Serial,'shell','pm','install-create','-r','-t','-p',$Package,'-S',[string]$size) 'install-create'
  $hit=[regex]::Match($created,'\[(\d+)\]');Guard ($hit.Success -and $created -match 'Success') ('Unexpected install-create response: '+$created)
  $session=$hit.Groups[1].Value;Write-Host ('Created PackageManager inherit session '+$session)
  $write=RunNative $Adb @('-s',$Serial,'shell','pm','install-write','-S',[string]$size,$session,'split_config.arm64_v8a',$remote) 'install-write'
  Guard ($write -match 'Success') ('Unexpected install-write response: '+$write)
  $commit=RunNative $Adb @('-s',$Serial,'shell','pm','install-commit',$session) 'install-commit'
  Guard ($commit -match 'Success') ('Unexpected install-commit response: '+$commit);$committed=$true

  $after=@(Paths);$afterNames=@($after|ForEach-Object{($_ -split '/')[-1]}|Sort-Object)
  Guard (($beforeNames -join '|') -ceq ($afterNames -join '|')) 'Installed split names changed'
  $base=@($after|Where-Object{$_ -cmatch '/base\.apk$'});$arm=@($after|Where-Object{$_ -cmatch '/split_config\.arm64_v8a\.apk$'})
  $bt=Pull $base[0] 'post-BASE';$at=Pull $arm[0] 'post-ARM64'
  try{
    Guard ((Sha $bt) -ceq $ExpectedBaseSha) 'P4.26 BASE changed'
    Guard ((Sha $at) -ceq [string]$M.arm64CandidateSha256) 'Installed ARM64 is not exact P4.34 candidate'
    Guard ((Signer $at) -ceq $Cert) 'Installed signer mismatch'
    Guard ((ZipEntrySha $at 'lib/arm64-v8a/libcocos2dcpp.so') -ceq $ExpectedP433Lib) 'Installed P4.33 libcocos changed'
    Guard ((ZipEntrySha $at 'lib/arm64-v8a/libsaomd_boot.js.so') -ceq [string]$M.patchedBootSha256) 'Installed P4.34 boot mismatch'
    Guard ((ZipEntrySha $at 'lib/arm64-v8a/libsaomd_gadget.config.so') -ceq $ExpectedConfig) 'Installed Gadget script config changed'
  }finally{Remove-Item $bt,$at -Force -ErrorAction SilentlyContinue}

  Write-Host 'PASS: exact P4.34 autonomous quest-probe ARM64 installed through ONE inherited PackageManager session.'
  Write-Host 'PASS: P4.26 BASE unchanged; nine split names and signing certificate preserved.'
  Write-Host 'DO NOT rerun -Apply.'
  Write-Host 'NEXT: run Collect-SAOMD-P4.34-Quest-Autoprobe.ps1; it uses logcat only, not PC Frida.'
}catch{
  if($session -and -not $committed){Write-Warning ('PackageManager session '+$session+' MAY exist. DO NOT retry blindly.')}
  throw
}finally{try{[void](RunNative $Adb @('-s',$Serial,'shell','rm','-f',$remote) 'temp cleanup')}catch{}}
