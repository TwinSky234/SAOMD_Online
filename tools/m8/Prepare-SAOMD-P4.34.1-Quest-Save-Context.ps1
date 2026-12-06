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
$ExpectedP420BaseBoot='f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69'
$ExpectedConfig='130ab9bb72ab62fe821625880ffe2de891da878ccf2aefefe53f9396a2070005'
$Cert='1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953'
$SignerSha='e1299fd6fcf4da527dd53735b56127e8ea922a321128123b9c32d619bba1d835'
$SignerUrl='https://github.com/patrickfav/uber-apk-signer/releases/download/v1.3.0/uber-apk-signer-1.3.0.jar'
$RepoRoot=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Builder=Join-Path $RepoRoot 'tools\build_p4341_quest_save_context_arm64.py'
$Prepared=Join-Path $RepoRoot 'prepared\p4341'
$Candidate=Join-Path $Prepared 'p4341-quest-save-context-arm64.apk'
$Manifest=Join-Path $Prepared 'P4.34.1-CANDIDATE.json'

function Guard([bool]$Ok,[string]$Message){if(-not $Ok){throw ('STOP: '+$Message)}}
function Sha([string]$Path){Guard(Test-Path -LiteralPath $Path -PathType Leaf)('Missing file: '+$Path);(Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()}
function Signer([string]$Path){
  $o=(& keytool -printcert -jarfile $Path 2>&1|Out-String);Guard($LASTEXITCODE -eq 0)('Cannot inspect signer: '+$Path)
  $m=[regex]::Matches($o,'(?m)^\s*SHA256:\s*([0-9a-fA-F:]{64,95})\s*$');Guard($m.Count -eq 1)'Certificate fingerprint ambiguous'
  $m[0].Groups[1].Value.Replace(':','').ToLowerInvariant()
}
function ZipEntrySha([string]$ZipPath,[string]$EntryName){
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $z=[IO.Compression.ZipFile]::OpenRead($ZipPath)
  try{
    $e=$z.GetEntry($EntryName);Guard($null -ne $e)('Missing ZIP member '+$EntryName)
    $s=$e.Open();try{$h=[Security.Cryptography.SHA256]::Create();try{$b=$h.ComputeHash($s)}finally{$h.Dispose()};([BitConverter]::ToString($b)).Replace('-','').ToLowerInvariant()}finally{$s.Dispose()}
  }finally{$z.Dispose()}
}
function RunNative([string]$Exe,[string[]]$NativeArgs,[string]$Label){
  $id=[guid]::NewGuid().ToString('N');$o=Join-Path $env:TEMP($id+'-o.txt');$e=Join-Path $env:TEMP($id+'-e.txt')
  try{
    $p=Start-Process -FilePath $Exe -ArgumentList $NativeArgs -Wait -PassThru -NoNewWindow -RedirectStandardOutput $o -RedirectStandardError $e
    $stdoutText=Get-Content -LiteralPath $o -Raw -ErrorAction SilentlyContinue
    $stderrText=Get-Content -LiteralPath $e -Raw -ErrorAction SilentlyContinue
    $out=((@($stdoutText,$stderrText)|Where-Object{$_})-join[Environment]::NewLine).Trim()
    Guard($p.ExitCode -eq 0)($Label+' failed: '+$out);$out
  }finally{Remove-Item $o,$e -Force -ErrorAction SilentlyContinue}
}
function Paths(){
  Guard(Test-Path $Adb -PathType Leaf)('ADB missing: '+$Adb)
  Guard(((& $Adb -s $Serial get-state 2>$null|Out-String).Trim())-ceq'device')'BlueStacks 5595 not connected'
  $dump=(& $Adb -s $Serial shell dumpsys package $Package 2>$null|Out-String);Guard($dump-match'\bversionCode=555\b')'Wrong package/version'
  $rows=@(& $Adb -s $Serial shell pm path $Package 2>$null);$p=@()
  foreach($r in $rows){$v=([string]$r).Trim();Guard($v-cmatch'^package:(/.+\.apk)$')('Unexpected package path: '+$v);$p+=$matches[1]}
  Guard($p.Count-eq 9 -and @($p|Select-Object -Unique).Count-eq 9)'Expected exactly nine installed APK paths';$p
}

Guard($Serial-ceq'127.0.0.1:5595')'P4.34.1 preparation pinned to 5595'
foreach($cmd in @('keytool','java',$Python)){Guard($null-ne(Get-Command $cmd -ErrorAction SilentlyContinue))('Missing command: '+$cmd)}
Guard(Test-Path $Builder -PathType Leaf)'P4.34.1 builder missing; git pull first'
Guard(-not(Test-Path $Manifest))'P4.34.1 prepared manifest already exists; do not mix candidates'

$paths=@(Paths)
$base=@($paths|Where-Object{$_-cmatch'/base\.apk$'});$arm=@($paths|Where-Object{$_-cmatch'/split_config\.arm64_v8a\.apk$'})
Guard($base.Count-eq 1 -and $arm.Count-eq 1)'Installed BASE/ARM64 path ambiguous'

$work=Join-Path $env:TEMP('saomd-p4341-'+[guid]::NewGuid().ToString('N'));New-Item -ItemType Directory -Force -Path $work|Out-Null
$sourceBase=Join-Path $work 'base.apk';$sourceArm=Join-Path $work 'arm64.apk';$stage=Join-Path $work 'stage';$signed=Join-Path $work 'signed'
New-Item -ItemType Directory -Force -Path $stage,$signed|Out-Null
$unsigned=Join-Path $stage 'arm64.apk';$report=Join-Path $work 'build.json';$verify=Join-Path $work 'verify.json'
try{
  [void](RunNative $Adb @('-s',$Serial,'pull',$base[0],$sourceBase)'Pull P4.26 BASE')
  [void](RunNative $Adb @('-s',$Serial,'pull',$arm[0],$sourceArm)'Pull installed P4.34 ARM64')
  Guard((Sha $sourceBase)-ceq$ExpectedBaseSha)'Installed BASE is not exact P4.26'
  Guard((Signer $sourceBase)-ceq$Cert -and (Signer $sourceArm)-ceq$Cert)'Signer mismatch'
  Guard((ZipEntrySha $sourceArm 'lib/arm64-v8a/libcocos2dcpp.so')-ceq$ExpectedP433Lib)'Installed libcocos is not exact P4.33'
  Guard((ZipEntrySha $sourceArm 'lib/arm64-v8a/libsaomd_gadget.config.so')-ceq$ExpectedConfig)'Installed Gadget config is not exact script mode'

  [void](RunNative $Python @($Builder,'--source-arm64',$sourceArm,'--output-unsigned',$unsigned,'--report',$report)'Build P4.34.1 context probe')
  $b=Get-Content -LiteralPath $report -Raw|ConvertFrom-Json
  Guard($b.scope-ceq'p4341-quest-save-context-autoprobe-arm64' -and $b.payloadVerified-eq$true)'P4.34.1 build report invalid'
  Guard($b.sourceLibcocosSha256-ceq$ExpectedP433Lib -and $b.strippedBaseBootSha256-ceq$ExpectedP420BaseBoot)'P4.34.1 source lineage invalid'
  Guard($b.gadgetConfigMode-ceq'script' -and $b.libcocosChanged-eq$false -and $b.gadgetChanged-eq$false -and
        $b.gadgetConfigChanged-eq$false -and $b.manifestChanged-eq$false -and $b.backendWritten-eq$false -and
        $b.nativeSaveModified-eq$false -and $b.walletModified-eq$false -and $b.ownershipModified-eq$false -and
        $b.scoutModified-eq$false)'P4.34.1 safety report failed'

  $toolDir=Join-Path $RepoRoot '.p426-tools';if(-not(Test-Path $toolDir)){New-Item -ItemType Directory -Force -Path $toolDir|Out-Null}
  $jar=Join-Path $toolDir 'uber-apk-signer-1.3.0.jar'
  if(-not(Test-Path $jar)){Invoke-WebRequest -UseBasicParsing -Uri $SignerUrl -OutFile $jar}
  Guard((Sha $jar)-ceq$SignerSha)'Pinned signer.jar SHA mismatch'
  [void](RunNative 'java' @('-jar',$jar,'--apks',$stage,'--out',$signed,'--allowResign')'Sign P4.34.1 ARM64')
  $apks=@(Get-ChildItem $signed -Filter '*.apk' -File -Recurse);Guard($apks.Count-eq 1)'Expected one signed P4.34.1 APK'
  Guard((Signer $apks[0].FullName)-ceq$Cert)'P4.34.1 signer mismatch'
  [void](RunNative $Python @($Builder,'--source-arm64',$sourceArm,'--verify-candidate',$apks[0].FullName,'--report',$verify)'Verify signed P4.34.1 payload')
  $v=Get-Content -LiteralPath $verify -Raw|ConvertFrom-Json;Guard($v.payloadVerified-eq$true)'Signed P4.34.1 verification failed'

  New-Item -ItemType Directory -Force -Path $Prepared|Out-Null
  Copy-Item $apks[0].FullName $Candidate
  $candidateSha=Sha $Candidate
  [ordered]@{
    scope='SAOMD-P4.34.1-quest-save-context-ARM64-only';build=555;targetSerial=$Serial
    sourceBaseSha256=$ExpectedBaseSha;sourceArm64Sha256=[string]$b.sourceArm64Sha256
    sourceLibcocosSha256=$ExpectedP433Lib;strippedBaseBootSha256=$ExpectedP420BaseBoot
    oldProbeSha256=[string]$b.oldProbeSha256;newProbeSha256=[string]$b.newProbeSha256
    patchedBootSha256=[string]$b.patchedBootSha256;gadgetConfigSha256=$ExpectedConfig;gadgetConfigMode='script'
    arm64CandidateSha256=$candidateSha;certificateSha256=$Cert
    changedPayloadMember='lib/arm64-v8a/libsaomd_boot.js.so'
    libcocosChanged=$false;gadgetChanged=$false;gadgetConfigChanged=$false;manifestChanged=$false
    backendWritten=$false;nativeSaveModified=$false;walletModified=$false;ownershipModified=$false;scoutModified=$false
  }|ConvertTo-Json -Depth 5|Set-Content -LiteralPath $Manifest -Encoding UTF8

  Write-Host ''
  Write-Host 'PASS: exact installed P4.34 lineage + P4.26 BASE verified.'
  Write-Host 'PASS: prior P4.34 observer stripped back to exact P4.20 boot before P4.34.1 replacement.'
  Write-Host 'PASS: P4.34.1 logs clear_state + last_stage_id carried by original quest/save serialization.'
  Write-Host 'PASS: only boot JS changes; P4.33 libcocos/Gadget/config/manifest and Scout/wallet/ownership/save remain unchanged.'
  Write-Host ('PASS: new P4.34.1 probe SHA256 '+[string]$b.newProbeSha256)
  Write-Host ('PASS: signed P4.34.1 ARM64 candidate SHA256 '+$candidateSha)
  Write-Host 'PASS: ZERO installation/backend/wallet/ownership/save changes during preparation.'
  Write-Host 'NEXT: run Install-SAOMD-P4.34.1-Quest-Save-Context.ps1 -ReviewOnly'
}finally{Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue}
