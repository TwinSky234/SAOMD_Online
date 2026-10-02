[CmdletBinding()]
param(
  [string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe',
  [string]$Serial='127.0.0.1:5595',
  [string]$Python='python'
)
$ErrorActionPreference='Stop'
$Package='com.bandainamcoent.saomdeu'
$ExpectedBaseSha='a6037d61e5b3312c6426f975aaaa57ea5795a23a2d9053fcb4d406964c05cea3'
$ExpectedP420Boot='f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69'
$Cert='1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953'
$SignerSha='e1299fd6fcf4da527dd53735b56127e8ea922a321128123b9c32d619bba1d835'
$SignerUrl='https://github.com/patrickfav/uber-apk-signer/releases/download/v1.3.0/uber-apk-signer-1.3.0.jar'

$RepoRoot=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Builder=Join-Path $RepoRoot 'tools\build_p430_recovery_to_p420_arm64.py'
$Prepared=Join-Path $RepoRoot 'prepared\p430-recovery'
$Candidate=Join-Path $Prepared 'p430-recovery-p420-arm64.apk'
$Manifest=Join-Path $Prepared 'P4.30-RECOVERY-CANDIDATE.json'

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
function RunNative([string]$Exe,[string[]]$NativeArgs,[string]$Label){
  $id=[guid]::NewGuid().ToString('N')
  $stdout=Join-Path $env:TEMP ('p430rec-'+$id+'-o.txt')
  $stderr=Join-Path $env:TEMP ('p430rec-'+$id+'-e.txt')
  try{
    $p=Start-Process -FilePath $Exe -ArgumentList $NativeArgs -Wait -PassThru -NoNewWindow -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $o=Get-Content -LiteralPath $stdout -Raw -ErrorAction SilentlyContinue
    $e=Get-Content -LiteralPath $stderr -Raw -ErrorAction SilentlyContinue
    $combined=((@($o,$e)|Where-Object{$_}) -join [Environment]::NewLine).Trim()
    Guard ($null -ne $p -and $p.ExitCode -eq 0) ($Label+' failed: '+$combined)
    return $combined
  }finally{Remove-Item -LiteralPath $stdout,$stderr -Force -ErrorAction SilentlyContinue}
}
function DevicePaths(){
  Guard (Test-Path -LiteralPath $Adb -PathType Leaf) ('ADB missing: '+$Adb)
  $state=(& $Adb -s $Serial get-state 2>$null|Out-String).Trim()
  Guard ($LASTEXITCODE -eq 0 -and $state -ceq 'device') 'BlueStacks 5595 is not connected'
  $dump=(& $Adb -s $Serial shell dumpsys package $Package 2>$null|Out-String)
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

Guard ($Serial -ceq '127.0.0.1:5595') 'Recovery is pinned to 5595'
foreach($cmd in @('keytool','java',$Python)){Guard ($null -ne (Get-Command $cmd -ErrorAction SilentlyContinue)) ('Missing command: '+$cmd)}
Guard (Test-Path -LiteralPath $Builder -PathType Leaf) 'Recovery builder missing; git pull first'
Guard (-not (Test-Path -LiteralPath $Manifest)) 'Recovery manifest already exists; do not mix candidates'

$paths=@(DevicePaths)
$baseRemote=@($paths|Where-Object{$_ -cmatch '/base\.apk$'})
$armRemote=@($paths|Where-Object{$_ -cmatch '/split_config\.arm64_v8a\.apk$'})
Guard ($baseRemote.Count -eq 1 -and $armRemote.Count -eq 1) 'Installed BASE/ARM64 path ambiguous'

$work=Join-Path $env:TEMP ('saomd-p430-recovery-'+[guid]::NewGuid().ToString('N'))
$sourceDir=Join-Path $work 'source';$stageDir=Join-Path $work 'stage';$signedDir=Join-Path $work 'signed'
[void](New-Item -ItemType Directory -Force -Path $sourceDir,$stageDir,$signedDir)
$sourceBase=Join-Path $sourceDir 'base.apk';$sourceArm=Join-Path $sourceDir 'arm64.apk'
$unsigned=Join-Path $stageDir 'arm64.apk';$buildReport=Join-Path $work 'build.json';$verifyReport=Join-Path $work 'verify.json'
try{
 [void](RunNative $Adb @('-s',$Serial,'pull',$baseRemote[0],$sourceBase) 'Pull P4.26 BASE')
 [void](RunNative $Adb @('-s',$Serial,'pull',$armRemote[0],$sourceArm) 'Pull current crashing ARM64')
 Guard ((Sha $sourceBase) -ceq $ExpectedBaseSha) ('Installed BASE is not exact P4.26: '+(Sha $sourceBase))
 Guard ((Signer $sourceBase) -ceq $Cert) 'BASE signer mismatch'
 Guard ((Signer $sourceArm) -ceq $Cert) 'Current ARM64 signer mismatch'

 [void](RunNative $Python @($Builder,'--source-arm64',$sourceArm,'--output-unsigned',$unsigned,'--report',$buildReport) 'Build exact P4.20 recovery ARM64')
 $build=Get-Content -LiteralPath $buildReport -Raw|ConvertFrom-Json
 Guard ($build.scope -ceq 'p430-recovery-to-exact-p420-arm64') 'Recovery build scope mismatch'
 Guard ($build.payloadVerified -eq $true -and $build.allTownExperimentScriptsRemoved -eq $true -and $build.libcocos2dcppByteIdentical -eq $true -and $build.baseApkChanged -eq $false -and $build.walletSaveOwnershipWritesAdded -eq $false) 'Recovery safety report failed'
 Guard ($build.restoredBootSha256 -ceq $ExpectedP420Boot) 'Recovery boot is not exact P4.20'

 $toolDir=Join-Path $RepoRoot '.p426-tools'
 if(-not (Test-Path -LiteralPath $toolDir -PathType Container)){[void](New-Item -ItemType Directory -Force -Path $toolDir)}
 $signerJar=Join-Path $toolDir 'uber-apk-signer-1.3.0.jar'
 if(-not (Test-Path -LiteralPath $signerJar -PathType Leaf)){Invoke-WebRequest -UseBasicParsing -Uri $SignerUrl -OutFile $signerJar}
 Guard ((Sha $signerJar) -ceq $SignerSha) 'Pinned signer.jar SHA mismatch'
 [void](RunNative 'java' @('-jar',$signerJar,'--apks',$stageDir,'--out',$signedDir,'--allowResign') 'Sign recovery ARM64')
 $signed=@(Get-ChildItem -LiteralPath $signedDir -Filter '*.apk' -File -Recurse)
 Guard ($signed.Count -eq 1) ('Expected one signed recovery APK, found '+$signed.Count)
 Guard ((Signer $signed[0].FullName) -ceq $Cert) 'Recovery candidate signer mismatch'

 [void](RunNative $Python @($Builder,'--source-arm64',$sourceArm,'--verify-candidate',$signed[0].FullName,'--report',$verifyReport) 'Verify signed recovery payload')
 $verify=Get-Content -LiteralPath $verifyReport -Raw|ConvertFrom-Json
 Guard ($verify.payloadVerified -eq $true -and $verify.restoredBootSha256 -ceq $ExpectedP420Boot) 'Signed recovery verification failed'

 [void](New-Item -ItemType Directory -Force -Path $Prepared)
 Copy-Item -LiteralPath $signed[0].FullName -Destination $Candidate
 $candidateSha=Sha $Candidate
 Guard ((ZipEntrySha $Candidate 'lib/arm64-v8a/libsaomd_boot.js.so') -ceq $ExpectedP420Boot) 'Signed recovery boot SHA mismatch'

 [ordered]@{
   scope='SAOMD-P4.30-recovery-to-exact-P4.20-ARM64'
   build=555
   targetSerial=$Serial
   sourceBaseSha256=$ExpectedBaseSha
   sourceArm64Sha256=[string]$build.sourceArm64Sha256
   sourceBootSha256=[string]$build.sourceBootSha256
   restoredBootSha256=$ExpectedP420Boot
   arm64CandidateSha256=$candidateSha
   certificateSha256=$Cert
   changedInstalledMembers=@('split_config.arm64_v8a')
   allTownExperimentScriptsRemoved=$true
   p426BasePreserved=$true
   backendWalletOwnershipChanged=$false
   gameSaveChanged=$false
 }|ConvertTo-Json -Depth 6|Set-Content -LiteralPath $Manifest -Encoding UTF8

 Write-Host ''
 Write-Host 'PASS: exact P4.26 BASE + current crashing Town-experiment ARM64 verified.'
 Write-Host 'PASS: recovery strips P4.29/P4.30/P4.30.1/P4.30.2 and restores the exact proven P4.20 boot agent.'
 Write-Host ('PASS: restored P4.20 boot SHA256 '+$ExpectedP420Boot)
 Write-Host ('PASS: signed recovery ARM64 candidate SHA256 '+$candidateSha)
 Write-Host 'PASS: libcocos/Gadget/manifest unchanged; ZERO backend/wallet/ownership/save changes.'
 Write-Host 'NEXT: run Install-SAOMD-P4.30-Recovery.ps1 -ReviewOnly'
}finally{Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue}
