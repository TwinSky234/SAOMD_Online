[CmdletBinding()]
param(
  [string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe',
  [string]$Serial='127.0.0.1:5595',
  [string]$Python='python'
)
$ErrorActionPreference='Stop'
$Package='com.bandainamcoent.saomdeu'
$ExpectedBaseSha='a6037d61e5b3312c6426f975aaaa57ea5795a23a2d9053fcb4d406964c05cea3'
$ExpectedP433Lib='2c4a79131dc1846353c67a4cfa568e1870a11e373499f5c97c52bb9df3b17958'
$ExpectedConfig='130ab9bb72ab62fe821625880ffe2de891da878ccf2aefefe53f9396a2070005'
$Cert='1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953'
$SignerSha='e1299fd6fcf4da527dd53735b56127e8ea922a321128123b9c32d619bba1d835'
$SignerUrl='https://github.com/patrickfav/uber-apk-signer/releases/download/v1.3.0/uber-apk-signer-1.3.0.jar'
$RepoRoot=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Builder=Join-Path $RepoRoot 'tools\build_p4352_recovery_to_p4341.py'
$Prepared=Join-Path $RepoRoot 'prepared\p4352-recovery'
$Candidate=Join-Path $Prepared 'p4352-recovery-to-p4341-arm64.apk'
$Manifest=Join-Path $Prepared 'P4.35.2-RECOVERY.json'

function Guard([bool]$Ok,[string]$Message){if(-not $Ok){throw ('STOP: '+$Message)}}
function Sha([string]$Path){Guard(Test-Path -LiteralPath $Path -PathType Leaf)('Missing file: '+$Path);(Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()}
function Signer([string]$Path){$o=(& keytool -printcert -jarfile $Path 2>&1|Out-String);Guard($LASTEXITCODE-eq 0)('Cannot inspect signer');$m=[regex]::Matches($o,'(?m)^\s*SHA256:\s*([0-9a-fA-F:]{64,95})\s*$');Guard($m.Count-eq 1)'Certificate fingerprint ambiguous';$m[0].Groups[1].Value.Replace(':','').ToLowerInvariant()}
function ZipEntrySha([string]$ZipPath,[string]$EntryName){Add-Type -AssemblyName System.IO.Compression.FileSystem;$z=[IO.Compression.ZipFile]::OpenRead($ZipPath);try{$e=$z.GetEntry($EntryName);Guard($null-ne$e)('Missing ZIP member '+$EntryName);$s=$e.Open();try{$h=[Security.Cryptography.SHA256]::Create();try{$b=$h.ComputeHash($s)}finally{$h.Dispose()};([BitConverter]::ToString($b)).Replace('-','').ToLowerInvariant()}finally{$s.Dispose()}}finally{$z.Dispose()}}
function RunNative([string]$Exe,[string[]]$NativeArgs,[string]$Label){
  $id=[guid]::NewGuid().ToString('N')
  $o=Join-Path $env:TEMP($id+'-o.txt')
  $e=Join-Path $env:TEMP($id+'-e.txt')
  try{
    $p=Start-Process -FilePath $Exe -ArgumentList $NativeArgs -Wait -PassThru -NoNewWindow -RedirectStandardOutput $o -RedirectStandardError $e
    $stdoutText=Get-Content -LiteralPath $o -Raw -ErrorAction SilentlyContinue
    $stderrText=Get-Content -LiteralPath $e -Raw -ErrorAction SilentlyContinue
    $out=((@($stdoutText,$stderrText)|Where-Object{$_})-join[Environment]::NewLine).Trim()
    Guard($p.ExitCode-eq 0)($Label+' failed: '+$out)
    $out
  }finally{
    Remove-Item $o,$e -Force -ErrorAction SilentlyContinue
  }
}
function Paths(){Guard(Test-Path $Adb -PathType Leaf)('ADB missing: '+$Adb);Guard(((& $Adb -s $Serial get-state 2>$null|Out-String).Trim())-ceq'device')'BlueStacks 5595 not connected';$dump=(& $Adb -s $Serial shell dumpsys package $Package 2>$null|Out-String);Guard($dump-match'\bversionCode=555\b')'Wrong package/version';$rows=@(& $Adb -s $Serial shell pm path $Package 2>$null);$p=@();foreach($r in $rows){$v=([string]$r).Trim();Guard($v-cmatch'^package:(/.+\.apk)$')('Unexpected package path: '+$v);$p+=$matches[1]};Guard($p.Count-eq 9 -and @($p|Select-Object -Unique).Count-eq 9)'Expected nine splits';$p}

Guard($Serial-ceq'127.0.0.1:5595')'Recovery pinned to 5595'
foreach($cmd in @('keytool','java',$Python)){Guard($null-ne(Get-Command $cmd -ErrorAction SilentlyContinue))('Missing command: '+$cmd)}
Guard(Test-Path $Builder -PathType Leaf)'Recovery builder missing; git pull first'
Guard(-not(Test-Path $Manifest))'Recovery manifest already exists; do not mix candidates'
$paths=@(Paths);$base=@($paths|Where-Object{$_-cmatch'/base\.apk$'});$arm=@($paths|Where-Object{$_-cmatch'/split_config\.arm64_v8a\.apk$'});Guard($base.Count-eq 1 -and $arm.Count-eq 1)'BASE/ARM64 path ambiguous'
$work=Join-Path $env:TEMP('saomd-p4352-recovery-'+[guid]::NewGuid().ToString('N'));New-Item -ItemType Directory -Force -Path $work|Out-Null
$sourceBase=Join-Path $work 'base.apk';$sourceArm=Join-Path $work 'arm64.apk';$stage=Join-Path $work 'stage';$signed=Join-Path $work 'signed';New-Item -ItemType Directory -Force -Path $stage,$signed|Out-Null
$unsigned=Join-Path $stage 'arm64.apk';$report=Join-Path $work 'build.json';$verify=Join-Path $work 'verify.json'
try{
 [void](RunNative $Adb @('-s',$Serial,'shell','am','force-stop',$Package)'Force-stop crashing SAOMD')
 [void](RunNative $Adb @('-s',$Serial,'pull',$base[0],$sourceBase)'Pull BASE')
 [void](RunNative $Adb @('-s',$Serial,'pull',$arm[0],$sourceArm)'Pull P4.35.2 ARM64')
 Guard((Sha $sourceBase)-ceq$ExpectedBaseSha)'BASE is not exact P4.26'
 Guard((Signer $sourceBase)-ceq$Cert -and (Signer $sourceArm)-ceq$Cert)'Signer mismatch'
 Guard((ZipEntrySha $sourceArm 'lib/arm64-v8a/libcocos2dcpp.so')-ceq$ExpectedP433Lib)'libcocos is not exact P4.33'
 Guard((ZipEntrySha $sourceArm 'lib/arm64-v8a/libsaomd_gadget.config.so')-ceq$ExpectedConfig)'Gadget config changed'
 [void](RunNative $Python @($Builder,'--source-arm64',$sourceArm,'--output-unsigned',$unsigned,'--report',$report)'Build recovery')
 $b=Get-Content $report -Raw|ConvertFrom-Json;Guard($b.scope-ceq'p4352-crash-recovery-to-p4341-arm64' -and $b.payloadVerified-eq$true)'Recovery build report invalid'
 $toolDir=Join-Path $RepoRoot '.p426-tools';if(-not(Test-Path $toolDir)){New-Item -ItemType Directory -Force -Path $toolDir|Out-Null};$jar=Join-Path $toolDir 'uber-apk-signer-1.3.0.jar';if(-not(Test-Path $jar)){Invoke-WebRequest -UseBasicParsing -Uri $SignerUrl -OutFile $jar};Guard((Sha $jar)-ceq$SignerSha)'Signer jar mismatch'
 [void](RunNative 'java' @('-jar',$jar,'--apks',$stage,'--out',$signed,'--allowResign')'Sign recovery')
 $apks=@(Get-ChildItem $signed -Filter '*.apk' -File -Recurse);Guard($apks.Count-eq 1)'Expected one signed recovery APK';Guard((Signer $apks[0].FullName)-ceq$Cert)'Recovery signer mismatch'
 [void](RunNative $Python @($Builder,'--source-arm64',$sourceArm,'--verify-candidate',$apks[0].FullName,'--report',$verify)'Verify recovery')
 New-Item -ItemType Directory -Force -Path $Prepared|Out-Null;Copy-Item $apks[0].FullName $Candidate
 [ordered]@{scope='SAOMD-P4.35.2-crash-recovery-to-P4.34.1';sourceArm64Sha256=[string]$b.sourceArm64Sha256;candidateSha256=(Sha $Candidate);recoveredBootSha256=[string]$b.recoveredBootSha256;certificateSha256=$Cert}|ConvertTo-Json|Set-Content $Manifest -Encoding UTF8
 Write-Host 'PASS: exact crashing P4.35.2 lineage verified and force-stopped.'
 Write-Host 'PASS: recovery candidate restores exact stable P4.34.1 observer only.'
 Write-Host 'PASS: P4.26 BASE/P4.33 libcocos/Gadget/config/manifest remain unchanged.'
 Write-Host 'NEXT: run Install-SAOMD-P4.35.2-Crash-Recovery.ps1 -ReviewOnly'
}finally{Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue}
