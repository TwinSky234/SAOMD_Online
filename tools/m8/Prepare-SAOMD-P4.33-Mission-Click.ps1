[CmdletBinding()]
param(
  [string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe',
  [string]$Serial='127.0.0.1:5595',
  [string]$Python='python'
)
$ErrorActionPreference='Stop'
$Package='com.bandainamcoent.saomdeu'
$ExpectedBaseSha='a6037d61e5b3312c6426f975aaaa57ea5795a23a2d9053fcb4d406964c05cea3'
$ExpectedP432Lib='611130e6238ee493207cded4db21687d7229f7c6ca6bd1bb313c0a30fbbf01f3'
$ExpectedP433Lib='49054a7c9e46e947e4ce5cdaf2ed8015b199d325184b7f83665ce513fb41ee8b'
$ExpectedP420Boot='f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69'
$Cert='1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953'
$SignerSha='e1299fd6fcf4da527dd53735b56127e8ea922a321128123b9c32d619bba1d835'
$SignerUrl='https://github.com/patrickfav/uber-apk-signer/releases/download/v1.3.0/uber-apk-signer-1.3.0.jar'
$RepoRoot=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Builder=Join-Path $RepoRoot 'tools\build_p433_mission_click_static.py'
$Prepared=Join-Path $RepoRoot 'prepared\p433'
$Candidate=Join-Path $Prepared 'p433-mission-click-arm64.apk'
$Manifest=Join-Path $Prepared 'P4.33-CANDIDATE.json'

function Guard([bool]$Ok,[string]$Message){if(-not $Ok){throw ('STOP: '+$Message)}}
function Sha([string]$Path){Guard (Test-Path -LiteralPath $Path -PathType Leaf) ('Missing file: '+$Path);(Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()}
function Signer([string]$Path){
  $o=(& keytool -printcert -jarfile $Path 2>&1|Out-String)
  Guard ($LASTEXITCODE -eq 0) ('Cannot inspect signer: '+$Path)
  $m=[regex]::Matches($o,'(?m)^\s*SHA256:\s*([0-9a-fA-F:]{64,95})\s*$')
  Guard ($m.Count -eq 1) 'Certificate fingerprint ambiguous'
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

Guard ($Serial -ceq '127.0.0.1:5595') 'P4.33 preparation pinned to 5595'
foreach($cmd in @('keytool','java',$Python)){Guard ($null -ne (Get-Command $cmd -ErrorAction SilentlyContinue)) ('Missing command: '+$cmd)}
Guard (Test-Path $Builder -PathType Leaf) 'P4.33 builder missing; git pull first'
Guard (-not (Test-Path $Manifest)) 'P4.33 prepared manifest already exists; do not mix candidates'

$paths=@(Paths)
$base=@($paths|Where-Object{$_ -cmatch '/base\.apk$'});$arm=@($paths|Where-Object{$_ -cmatch '/split_config\.arm64_v8a\.apk$'})
Guard ($base.Count -eq 1 -and $arm.Count -eq 1) 'Installed BASE/ARM64 path ambiguous'

$work=Join-Path $env:TEMP ('saomd-p433-'+[guid]::NewGuid().ToString('N'));New-Item -ItemType Directory -Force -Path $work|Out-Null
$sourceBase=Join-Path $work 'base.apk';$sourceArm=Join-Path $work 'arm64.apk';$stage=Join-Path $work 'stage';$signed=Join-Path $work 'signed'
New-Item -ItemType Directory -Force -Path $stage,$signed|Out-Null
$unsigned=Join-Path $stage 'arm64.apk';$report=Join-Path $work 'build.json';$verify=Join-Path $work 'verify.json'
try{
  [void](RunNative $Adb @('-s',$Serial,'pull',$base[0],$sourceBase) 'Pull P4.26 BASE')
  [void](RunNative $Adb @('-s',$Serial,'pull',$arm[0],$sourceArm) 'Pull exact P4.32 ARM64')
  Guard ((Sha $sourceBase) -ceq $ExpectedBaseSha) 'Installed BASE is not exact P4.26'
  Guard ((Signer $sourceBase) -ceq $Cert -and (Signer $sourceArm) -ceq $Cert) 'Signer mismatch'
  Guard ((ZipEntrySha $sourceArm 'lib/arm64-v8a/libcocos2dcpp.so') -ceq $ExpectedP432Lib) 'Installed libcocos is not exact P4.32'
  Guard ((ZipEntrySha $sourceArm 'lib/arm64-v8a/libsaomd_boot.js.so') -ceq $ExpectedP420Boot) 'Installed boot is not exact P4.20'

  [void](RunNative $Python @($Builder,'--source-arm64',$sourceArm,'--output-unsigned',$unsigned,'--report',$report) 'Build P4.33 Mission-click ARM64')
  $b=Get-Content $report -Raw|ConvertFrom-Json
  Guard ($b.scope -ceq 'p433-static-mission-click-arm64' -and $b.payloadVerified -eq $true) 'P4.33 build report invalid'
  Guard ($b.sourceLibcocosSha256 -ceq $ExpectedP432Lib -and $b.patchedLibcocosSha256 -ceq $ExpectedP433Lib) 'P4.33 libcocos hashes invalid'
  Guard ($b.featureGateCallPreserved -eq $true -and $b.followupGatePreserved -eq $true -and
         $b.missionCallbackCodeChanged -eq $false -and $b.missionVisibilityPreserved -eq $true -and
         $b.announceHiddenPreserved -eq $true -and $b.shopChanged -eq $false -and
         $b.townPromoChanged -eq $false -and $b.scoutChanged -eq $false -and
         $b.walletSaveOwnershipChanged -eq $false) 'P4.33 safety report failed'

  $toolDir=Join-Path $RepoRoot '.p426-tools';if(-not(Test-Path $toolDir)){New-Item -ItemType Directory -Force -Path $toolDir|Out-Null}
  $jar=Join-Path $toolDir 'uber-apk-signer-1.3.0.jar'
  if(-not(Test-Path $jar)){Invoke-WebRequest -UseBasicParsing -Uri $SignerUrl -OutFile $jar}
  Guard ((Sha $jar) -ceq $SignerSha) 'Pinned signer.jar SHA mismatch'
  [void](RunNative 'java' @('-jar',$jar,'--apks',$stage,'--out',$signed,'--allowResign') 'Sign P4.33 ARM64')
  $apks=@(Get-ChildItem $signed -Filter '*.apk' -File -Recurse);Guard ($apks.Count -eq 1) 'Expected one signed P4.33 APK'
  Guard ((Signer $apks[0].FullName) -ceq $Cert) 'P4.33 signer mismatch'
  [void](RunNative $Python @($Builder,'--source-arm64',$sourceArm,'--verify-candidate',$apks[0].FullName,'--report',$verify) 'Verify signed P4.33 payload')
  $v=Get-Content $verify -Raw|ConvertFrom-Json;Guard ($v.payloadVerified -eq $true) 'Signed P4.33 verification failed'

  New-Item -ItemType Directory -Force -Path $Prepared|Out-Null
  Copy-Item $apks[0].FullName $Candidate
  $candidateSha=Sha $Candidate
  [ordered]@{
    scope='SAOMD-P4.33-static-Mission-click-ARM64-only';build=555;targetSerial=$Serial
    sourceBaseSha256=$ExpectedBaseSha;sourceArm64Sha256=[string]$b.sourceArm64Sha256
    sourceLibcocosSha256=$ExpectedP432Lib;patchedLibcocosSha256=$ExpectedP433Lib
    p420BootSha256=$ExpectedP420Boot;patchOffset=[int64]$b.patchOffset
    oldBytes=[string]$b.oldBytes;newBytes=[string]$b.newBytes
    arm64CandidateSha256=$candidateSha;certificateSha256=$Cert
    featureGateCallPreserved=$true;followupGatePreserved=$true;missionCallbackCodeChanged=$false
    missionVisibilityPreserved=$true;announceHiddenPreserved=$true
    shopChanged=$false;townPromoChanged=$false;scoutChanged=$false
    backendWalletOwnershipChanged=$false;gameSaveChanged=$false
  }|ConvertTo-Json -Depth 5|Set-Content $Manifest -Encoding UTF8

  Write-Host ''
  Write-Host 'PASS: exact P4.32 ARM64 + exact P4.26 BASE verified.'
  Write-Host 'PASS: P4.33 changes exactly ONE Mission captured-gate-result instruction: mov w21,w0 -> mov w21,#1.'
  Write-Host 'PASS: original Mission feature-gate call remains; Mission callback code and follow-up gate remain untouched.'
  Write-Host 'PASS: P4.31 Mission visibility + P4.32 Announce hide + exact P4.20 boot agent are preserved.'
  Write-Host 'PASS: Shop/Town promo/Scout/wallet/ownership/save remain unchanged.'
  Write-Host ('PASS: patched P4.33 libcocos SHA256 '+$ExpectedP433Lib)
  Write-Host ('PASS: signed P4.33 ARM64 candidate SHA256 '+$candidateSha)
  Write-Host 'PASS: ZERO installation/backend/wallet/ownership/save changes during preparation.'
  Write-Host 'NEXT: run Install-SAOMD-P4.33-Mission-Click.ps1 -ReviewOnly'
}finally{Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue}
