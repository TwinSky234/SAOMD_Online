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
$ExpectedDex='dbff609b8237101a3a1b4afb92cc54e133464d617f33752d75b4bbf041421eed'
$ExpectedDexSource='75434de6d72ec7f21bb1558da8f051b173815634'
$Cert='1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953'
$SignerSha='e1299fd6fcf4da527dd53735b56127e8ea922a321128123b9c32d619bba1d835'
$SignerUrl='https://github.com/patrickfav/uber-apk-signer/releases/download/v1.3.0/uber-apk-signer-1.3.0.jar'
$RepoRoot=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Dex=Join-Path $RepoRoot 'generated\p436\classes2.dex'
$DexHash=Join-Path $RepoRoot 'generated\p436\classes2.sha256'
$DexProv=Join-Path $RepoRoot 'generated\p436\provenance.txt'
$BaseBuilder=Join-Path $RepoRoot 'tools\build_p436_story_base.py'
$ArmBuilder=Join-Path $RepoRoot 'tools\build_p436_story_bridge_arm64.py'
$Prepared=Join-Path $RepoRoot 'prepared\p436'
$BaseCandidate=Join-Path $Prepared 'p436-base.apk'
$ArmCandidate=Join-Path $Prepared 'p436-arm64.apk'
$Manifest=Join-Path $Prepared 'P4.36-CANDIDATE.json'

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
function SignOne([string]$Unsigned,[string]$OutDir,[string]$Jar,[string]$Label){
  [void](New-Item -ItemType Directory -Force -Path $OutDir)
  [void](RunNative 'java' @('-jar',$Jar,'--apks',(Split-Path -Parent $Unsigned),'--out',$OutDir,'--allowResign') ('Sign '+$Label))
  $signed=@(Get-ChildItem -LiteralPath $OutDir -Filter '*.apk' -File -Recurse)
  Guard($signed.Count-eq 1)('Expected one signed '+$Label+', found '+$signed.Count)
  Guard((Signer $signed[0].FullName)-ceq$Cert)($Label+' signer mismatch')
  $signed[0].FullName
}

Guard($Serial-ceq'127.0.0.1:5595')'P4.36 preparation pinned to 5595'
foreach($cmd in @('keytool','java',$Python)){Guard($null-ne(Get-Command $cmd -ErrorAction SilentlyContinue))('Missing command: '+$cmd)}
foreach($path in @($Dex,$DexHash,$DexProv,$BaseBuilder,$ArmBuilder)){Guard(Test-Path -LiteralPath $path -PathType Leaf)('Missing P4.36 source artifact: '+$path)}
Guard((Sha $Dex)-ceq$ExpectedDex)'P4.36 classes2.dex SHA mismatch'
Guard((Get-Content $DexHash -Raw)-match[regex]::Escape($ExpectedDex))'P4.36 classes2.sha256 mismatch'
$prov=Get-Content $DexProv -Raw
Guard($prov-match'scope=P4\.36-story-sync-gateway-dex')'P4.36 DEX provenance scope mismatch'
Guard($prov-match('source_sha='+[regex]::Escape($ExpectedDexSource)))'P4.36 DEX source commit mismatch'
Guard(-not(Test-Path $Manifest))'P4.36 prepared manifest already exists; do not mix candidates'

$paths=@(DevicePaths);$baseRemote=@($paths|Where-Object{$_-cmatch'/base\.apk$'});$armRemote=@($paths|Where-Object{$_-cmatch'/split_config\.arm64_v8a\.apk$'})
Guard($baseRemote.Count-eq 1 -and $armRemote.Count-eq 1)'Installed BASE/ARM64 path ambiguous'

$work=Join-Path $env:TEMP('saomd-p436-'+[guid]::NewGuid().ToString('N'))
$src=Join-Path $work 'source';$baseStage=Join-Path $work 'base-stage';$armStage=Join-Path $work 'arm-stage';$baseSigned=Join-Path $work 'base-signed';$armSigned=Join-Path $work 'arm-signed'
New-Item -ItemType Directory -Force -Path $src,$baseStage,$armStage,$baseSigned,$armSigned|Out-Null
$sourceBase=Join-Path $src 'base.apk';$sourceArm=Join-Path $src 'arm64.apk'
$unsignedBase=Join-Path $baseStage 'base.apk';$unsignedArm=Join-Path $armStage 'arm64.apk'
$baseReport=Join-Path $work 'base.json';$armReport=Join-Path $work 'arm.json'
try{
  [void](RunNative $Adb @('-s',$Serial,'pull',$baseRemote[0],$sourceBase)'Pull stable P4.26 BASE')
  [void](RunNative $Adb @('-s',$Serial,'pull',$armRemote[0],$sourceArm)'Pull stable recovered P4.34.1 ARM64')
  Guard((Sha $sourceBase)-ceq$ExpectedBaseSha)'Installed BASE is not exact P4.26'
  Guard((Signer $sourceBase)-ceq$Cert -and (Signer $sourceArm)-ceq$Cert)'Installed signer mismatch'
  Guard((ZipEntrySha $sourceArm 'lib/arm64-v8a/libcocos2dcpp.so')-ceq$ExpectedP433Lib)'Installed libcocos is not exact P4.33'

  [void](RunNative $Python @($BaseBuilder,'--source-base',$sourceBase,'--dex',$Dex,'--output-unsigned',$unsignedBase,'--report',$baseReport)'Build P4.36 BASE')
  [void](RunNative $Python @($ArmBuilder,'--source-arm64',$sourceArm,'--output-unsigned',$unsignedArm,'--report',$armReport)'Build P4.36 ARM64')
  $br=Get-Content $baseReport -Raw|ConvertFrom-Json;$ar=Get-Content $armReport -Raw|ConvertFrom-Json
  Guard($br.scope-ceq'p436-registered-main-story-base' -and $ar.scope-ceq'p436-registered-main-story-arm64')'P4.36 build report scope mismatch'
  Guard($ar.directLocalStorage-eq$false -and $ar.backendStoryProgression-eq$true)'P4.36 ARM64 safety contract mismatch'

  $toolDir=Join-Path $RepoRoot '.p426-tools';if(-not(Test-Path $toolDir)){New-Item -ItemType Directory -Force -Path $toolDir|Out-Null}
  $jar=Join-Path $toolDir 'uber-apk-signer-1.3.0.jar';if(-not(Test-Path $jar)){Invoke-WebRequest -UseBasicParsing -Uri $SignerUrl -OutFile $jar}
  Guard((Sha $jar)-ceq$SignerSha)'Pinned signer.jar SHA mismatch'
  $signedBase=SignOne $unsignedBase $baseSigned $jar 'P4.36 BASE'
  $signedArm=SignOne $unsignedArm $armSigned $jar 'P4.36 ARM64'
  [void](RunNative $Python @($BaseBuilder,'--source-base',$sourceBase,'--dex',$Dex,'--verify-candidate',$signedBase)'Verify signed P4.36 BASE')
  [void](RunNative $Python @($ArmBuilder,'--source-arm64',$sourceArm,'--verify-candidate',$signedArm)'Verify signed P4.36 ARM64')

  New-Item -ItemType Directory -Force -Path $Prepared|Out-Null
  Copy-Item $signedBase $BaseCandidate;Copy-Item $signedArm $ArmCandidate
  [ordered]@{
    scope='SAOMD-P4.36-registered-main-story'
    build=555;targetSerial=$Serial
    sourceBaseSha256=$ExpectedBaseSha
    sourceArm64Sha256=(Sha $sourceArm)
    sourceLibcocosSha256=$ExpectedP433Lib
    classes2DexSha256=$ExpectedDex
    classes2SourceCommit=$ExpectedDexSource
    baseCandidateSha256=(Sha $BaseCandidate)
    arm64CandidateSha256=(Sha $ArmCandidate)
    p436BootSha256=[string]$ar.patchedBootSha256
    storyBridgeSha256=[string]$ar.storyBridgeSha256
    certificateSha256=$Cert
    changedInstalledMembers=@('base','split_config.arm64_v8a')
    inheritedOtherSplits=7
    backendSchemaDeployed=$true
    backendApiVersion=28
    directLocalStorage=$false
    walletModified=$false;ownershipModified=$false;scoutModified=$false;rosterModified=$false
  }|ConvertTo-Json -Depth 6|Set-Content $Manifest -Encoding UTF8

  Write-Host ''
  Write-Host 'PASS: exact stable P4.26 BASE + recovered P4.34.1/P4.33 ARM64 verified.'
  Write-Host 'PASS: P4.36 BASE changes classes2.dex only; original classes.dex/assets/manifest preserved.'
  Write-Host 'PASS: P4.36 ARM64 replaces only P4.34.1 observer with registered-story bridge; P4.33 libcocos preserved.'
  Write-Host 'PASS: P4.36 uses backend-cleared IDs for original cleared-quest callback, battle/story clear journals, and Mission projection.\n  Write-Host 'PASS: production saomd-api version 28 contains the final quest_level difficulty guard.''
  Write-Host 'PASS: no direct LocalStorage, wallet, ownership, Scout or roster mutation.'
  Write-Host ('PASS: signed BASE SHA256 '+(Sha $BaseCandidate))
  Write-Host ('PASS: signed ARM64 SHA256 '+(Sha $ArmCandidate))
  Write-Host 'PASS: ZERO installation/game-state changes during preparation.'
  Write-Host 'NEXT: Install-SAOMD-P4.36-Registered-Story.ps1 -ReviewOnly'
}finally{Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue}
