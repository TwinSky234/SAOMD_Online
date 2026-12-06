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
$Builder=Join-Path $RepoRoot 'tools\build_p435_quest21_mission_release.py'
$Prepared=Join-Path $RepoRoot 'prepared\p435'
$Candidate=Join-Path $Prepared 'p435-quest21-mission-release-arm64.apk'
$Manifest=Join-Path $Prepared 'P4.35-CANDIDATE.json'

function Guard([bool]$Ok,[string]$Message){if(-not $Ok){throw ('STOP: '+$Message)}}
function Sha([string]$Path){Guard(Test-Path -LiteralPath $Path -PathType Leaf)('Missing file: '+$Path);(Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()}
function Signer([string]$Path){
  $o=(& keytool -printcert -jarfile $Path 2>&1|Out-String)
  Guard($LASTEXITCODE -eq 0)('Cannot inspect signer: '+$Path)
  $m=[regex]::Matches($o,'(?m)^\s*SHA256:\s*([0-9a-fA-F:]{64,95})\s*$')
  Guard($m.Count -eq 1)'Certificate fingerprint ambiguous'
  $m[0].Groups[1].Value.Replace(':','').ToLowerInvariant()
}
function ZipEntrySha([string]$ZipPath,[string]$EntryName){
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $z=[IO.Compression.ZipFile]::OpenRead($ZipPath)
  try{
    $e=$z.GetEntry($EntryName);Guard($null-ne$e)('Missing ZIP member '+$EntryName)
    $s=$e.Open()
    try{
      $h=[Security.Cryptography.SHA256]::Create()
      try{$b=$h.ComputeHash($s)}finally{$h.Dispose()}
      ([BitConverter]::ToString($b)).Replace('-','').ToLowerInvariant()
    }finally{$s.Dispose()}
  }finally{$z.Dispose()}
}
function RunNative([string]$Exe,[string[]]$NativeArgs,[string]$Label){
  $id=[guid]::NewGuid().ToString('N')
  $o=Join-Path $env:TEMP($id+'-o.txt');$e=Join-Path $env:TEMP($id+'-e.txt')
  try{
    $p=Start-Process -FilePath $Exe -ArgumentList $NativeArgs -Wait -PassThru -NoNewWindow -RedirectStandardOutput $o -RedirectStandardError $e
    $stdoutText=Get-Content -LiteralPath $o -Raw -ErrorAction SilentlyContinue
    $stderrText=Get-Content -LiteralPath $e -Raw -ErrorAction SilentlyContinue
    $out=((@($stdoutText,$stderrText)|Where-Object{$_})-join[Environment]::NewLine).Trim()
    Guard($p.ExitCode-eq 0)($Label+' failed: '+$out)
    $out
  }finally{Remove-Item $o,$e -Force -ErrorAction SilentlyContinue}
}
function Paths(){
  Guard(Test-Path $Adb -PathType Leaf)('ADB missing: '+$Adb)
  Guard(((& $Adb -s $Serial get-state 2>$null|Out-String).Trim())-ceq'device')'BlueStacks 5595 not connected'
  $dump=(& $Adb -s $Serial shell dumpsys package $Package 2>$null|Out-String)
  Guard($dump-match'\bversionCode=555\b')'Wrong package/version'
  $rows=@(& $Adb -s $Serial shell pm path $Package 2>$null);$p=@()
  foreach($r in $rows){
    $v=([string]$r).Trim()
    Guard($v-cmatch'^package:(/.+\.apk)$')('Unexpected package path: '+$v)
    $p+=$matches[1]
  }
  Guard($p.Count-eq 9 -and @($p|Select-Object -Unique).Count-eq 9)'Expected exactly nine installed APK paths'
  $p
}

Guard($Serial-ceq'127.0.0.1:5595')'P4.35 preparation pinned to 5595'
foreach($cmd in @('keytool','java',$Python)){Guard($null-ne(Get-Command $cmd -ErrorAction SilentlyContinue))('Missing command: '+$cmd)}
Guard(Test-Path $Builder -PathType Leaf)'P4.35 builder missing; git pull first'
Guard(-not(Test-Path $Manifest))'P4.35 prepared manifest already exists; do not mix candidates'

$paths=@(Paths)
$base=@($paths|Where-Object{$_-cmatch'/base\.apk$'})
$arm=@($paths|Where-Object{$_-cmatch'/split_config\.arm64_v8a\.apk$'})
Guard($base.Count-eq 1 -and $arm.Count-eq 1)'Installed BASE/ARM64 path ambiguous'

$work=Join-Path $env:TEMP('saomd-p435-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $work|Out-Null
$sourceBase=Join-Path $work 'base.apk'
$sourceArm=Join-Path $work 'arm64.apk'
$stage=Join-Path $work 'stage'
$signed=Join-Path $work 'signed'
New-Item -ItemType Directory -Force -Path $stage,$signed|Out-Null
$unsigned=Join-Path $stage 'arm64.apk'
$report=Join-Path $work 'build.json'
$verify=Join-Path $work 'verify.json'
try{
  [void](RunNative $Adb @('-s',$Serial,'pull',$base[0],$sourceBase)'Pull P4.26 BASE')
  [void](RunNative $Adb @('-s',$Serial,'pull',$arm[0],$sourceArm)'Pull installed P4.34.1 ARM64')
  Guard((Sha $sourceBase)-ceq$ExpectedBaseSha)'Installed BASE is not exact P4.26'
  Guard((Signer $sourceBase)-ceq$Cert -and (Signer $sourceArm)-ceq$Cert)'Signer mismatch'
  Guard((ZipEntrySha $sourceArm 'lib/arm64-v8a/libcocos2dcpp.so')-ceq$ExpectedP433Lib)'Installed libcocos is not exact P4.33'
  Guard((ZipEntrySha $sourceArm 'lib/arm64-v8a/libsaomd_gadget.config.so')-ceq$ExpectedConfig)'Installed Gadget config is not exact script mode'

  [void](RunNative $Python @($Builder,'--source-arm64',$sourceArm,'--output-unsigned',$unsigned,'--report',$report)'Build P4.35 Mission release candidate')
  $b=Get-Content -LiteralPath $report -Raw|ConvertFrom-Json
  Guard($b.scope-ceq'p435-quest21-mission-release-arm64' -and $b.payloadVerified-eq$true)'P4.35 build report invalid'
  Guard($b.sourceLibcocosSha256-ceq$ExpectedP433Lib -and $b.gadgetConfigMode-ceq'script')'P4.35 source lineage invalid'
  Guard($b.libcocosChanged-eq$false -and $b.gadgetChanged-eq$false -and
        $b.gadgetConfigChanged-eq$false -and $b.manifestChanged-eq$false -and
        $b.backendWritten-eq$false -and $b.walletModified-eq$false -and
        $b.ownershipModified-eq$false -and $b.scoutModified-eq$false -and
        $b.questListModified-eq$false -and
        $b.nativeLocalStorageMayWriteRelease1OnProvenClear-eq$true)'P4.35 safety report failed'

  $toolDir=Join-Path $RepoRoot '.p426-tools'
  if(-not(Test-Path $toolDir)){New-Item -ItemType Directory -Force -Path $toolDir|Out-Null}
  $jar=Join-Path $toolDir 'uber-apk-signer-1.3.0.jar'
  if(-not(Test-Path $jar)){Invoke-WebRequest -UseBasicParsing -Uri $SignerUrl -OutFile $jar}
  Guard((Sha $jar)-ceq$SignerSha)'Pinned signer.jar SHA mismatch'
  [void](RunNative 'java' @('-jar',$jar,'--apks',$stage,'--out',$signed,'--allowResign')'Sign P4.35 ARM64')
  $apks=@(Get-ChildItem $signed -Filter '*.apk' -File -Recurse)
  Guard($apks.Count-eq 1)'Expected one signed P4.35 APK'
  Guard((Signer $apks[0].FullName)-ceq$Cert)'P4.35 signer mismatch'
  [void](RunNative $Python @($Builder,'--source-arm64',$sourceArm,'--verify-candidate',$apks[0].FullName,'--report',$verify)'Verify signed P4.35 payload')
  $v=Get-Content -LiteralPath $verify -Raw|ConvertFrom-Json
  Guard($v.payloadVerified-eq$true)'Signed P4.35 verification failed'

  New-Item -ItemType Directory -Force -Path $Prepared|Out-Null
  Copy-Item $apks[0].FullName $Candidate
  $candidateSha=Sha $Candidate
  [ordered]@{
    scope='SAOMD-P4.35-Quest21-Mission-release-ARM64-only'
    build=555
    targetSerial=$Serial
    sourceBaseSha256=$ExpectedBaseSha
    sourceArm64Sha256=[string]$b.sourceArm64Sha256
    sourceLibcocosSha256=$ExpectedP433Lib
    strippedBaseBootSha256=[string]$b.strippedBaseBootSha256
    oldProbeSha256=[string]$b.oldProbeSha256
    newAgentSha256=[string]$b.newAgentSha256
    patchedBootSha256=[string]$b.patchedBootSha256
    gadgetConfigSha256=$ExpectedConfig
    gadgetConfigMode='script'
    arm64CandidateSha256=$candidateSha
    certificateSha256=$Cert
    changedPayloadMember='lib/arm64-v8a/libsaomd_boot.js.so'
    acceptedQuest21StageIds=@(100200101,100200102)
    successPredicate='quest21-stage + quest/save + post-save clear_state=1 + quest/result within 30s'
    releaseId=1
    originalReleaseSetter='0xFC4E0C'
    libcocosChanged=$false
    gadgetChanged=$false
    gadgetConfigChanged=$false
    manifestChanged=$false
    backendWritten=$false
    walletModified=$false
    ownershipModified=$false
    scoutModified=$false
    questListModified=$false
    nativeLocalStorageMayWriteRelease1OnProvenClear=$true
  }|ConvertTo-Json -Depth 6|Set-Content -LiteralPath $Manifest -Encoding UTF8

  Write-Host ''
  Write-Host 'PASS: exact installed P4.34.1 lineage + exact P4.26 BASE verified.'
  Write-Host 'PASS: P4.35 accepts only Quest 2-1 stages 100200101/100200102 plus the proven success sequence.'
  Write-Host 'PASS: failed/retired same-difficulty sequence cannot satisfy the P4.35 predicate.'
  Write-Host 'PASS: only autonomous boot JS changes; P4.33 libcocos/Gadget/config/manifest and other payloads remain unchanged.'
  Write-Host 'PASS: no backend/wallet/ownership/Scout/quest-list change is introduced.'
  Write-Host 'NOTE: on a proven Quest 2-1 clear, P4.35 may persist original release ID 1 through native LocalStorage.'
  Write-Host ('PASS: signed P4.35 ARM64 candidate SHA256 '+$candidateSha)
  Write-Host 'NEXT: run Install-SAOMD-P4.35-Quest21-Mission-Release.ps1 -ReviewOnly'
}finally{Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue}
