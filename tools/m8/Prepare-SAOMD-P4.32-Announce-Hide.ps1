[CmdletBinding()]
param(
  [string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe',
  [string]$Serial='127.0.0.1:5595',
  [string]$Python='python'
)

$ErrorActionPreference='Stop'
$Package='com.bandainamcoent.saomdeu'
$ExpectedBaseSha='a6037d61e5b3312c6426f975aaaa57ea5795a23a2d9053fcb4d406964c05cea3'
$ExpectedP431Lib='32b6fd3f2251ff89b550bf33fea797a224a2200a5809e7f27f7b3ae7ca52a47f'
$ExpectedP420Boot='f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69'
$Cert='1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953'
$SignerSha='e1299fd6fcf4da527dd53735b56127e8ea922a321128123b9c32d619bba1d835'
$SignerUrl='https://github.com/patrickfav/uber-apk-signer/releases/download/v1.3.0/uber-apk-signer-1.3.0.jar'

$RepoRoot=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Builder=Join-Path $RepoRoot 'tools\build_p432_announce_hide_static.py'
$Prepared=Join-Path $RepoRoot 'prepared\p432'
$Candidate=Join-Path $Prepared 'p432-announce-hide-arm64.apk'
$Manifest=Join-Path $Prepared 'P4.32-CANDIDATE.json'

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
  $stdout=Join-Path $env:TEMP ('p432-'+$id+'-o.txt')
  $stderr=Join-Path $env:TEMP ('p432-'+$id+'-e.txt')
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
  $rows=@(& $Adb -s $Serial shell pm path $Package 2>$null);Guard ($LASTEXITCODE -eq 0) 'pm path failed'
  $paths=@()
  foreach($row in $rows){
    $v=([string]$row).Trim()
    Guard ($v -cmatch '^package:(/.+\.apk)$') ('Unexpected package path: '+$v)
    $paths+=$matches[1]
  }
  Guard ($paths.Count -eq 9 -and @($paths|Select-Object -Unique).Count -eq 9) 'Expected exactly nine installed APK paths'
  return $paths
}

Guard ($Serial -ceq '127.0.0.1:5595') 'P4.32 preparation is pinned to 5595'
foreach($cmd in @('keytool','java',$Python)){Guard ($null -ne (Get-Command $cmd -ErrorAction SilentlyContinue)) ('Missing command: '+$cmd)}
Guard (Test-Path -LiteralPath $Builder -PathType Leaf) 'P4.32 builder missing; git pull first'
Guard (-not (Test-Path -LiteralPath $Manifest)) 'P4.32 prepared manifest already exists; do not mix candidates'

$paths=@(DevicePaths)
$baseRemote=@($paths|Where-Object{$_ -cmatch '/base\.apk$'})
$armRemote=@($paths|Where-Object{$_ -cmatch '/split_config\.arm64_v8a\.apk$'})
Guard ($baseRemote.Count -eq 1 -and $armRemote.Count -eq 1) 'Installed BASE/ARM64 path ambiguous'

$work=Join-Path $env:TEMP ('saomd-p432-'+[guid]::NewGuid().ToString('N'))
$sourceDir=Join-Path $work 'source';$stageDir=Join-Path $work 'stage';$signedDir=Join-Path $work 'signed'
[void](New-Item -ItemType Directory -Force -Path $sourceDir,$stageDir,$signedDir)
$sourceBase=Join-Path $sourceDir 'base.apk';$sourceArm=Join-Path $sourceDir 'arm64.apk'
$unsigned=Join-Path $stageDir 'arm64.apk';$buildReport=Join-Path $work 'build.json';$verifyReport=Join-Path $work 'verify.json'
try{
  [void](RunNative $Adb @('-s',$Serial,'pull',$baseRemote[0],$sourceBase) 'Pull P4.26 BASE')
  [void](RunNative $Adb @('-s',$Serial,'pull',$armRemote[0],$sourceArm) 'Pull exact P4.31 ARM64')
  Guard ((Sha $sourceBase) -ceq $ExpectedBaseSha) ('Installed BASE is not exact P4.26: '+(Sha $sourceBase))
  Guard ((Signer $sourceBase) -ceq $Cert) 'BASE signer mismatch'
  Guard ((Signer $sourceArm) -ceq $Cert) 'ARM64 signer mismatch'
  Guard ((ZipEntrySha $sourceArm 'lib/arm64-v8a/libcocos2dcpp.so') -ceq $ExpectedP431Lib) 'Installed libcocos is not exact P4.31'
  Guard ((ZipEntrySha $sourceArm 'lib/arm64-v8a/libsaomd_boot.js.so') -ceq $ExpectedP420Boot) 'Installed boot agent is not exact proven P4.20'

  [void](RunNative $Python @($Builder,'--source-arm64',$sourceArm,'--output-unsigned',$unsigned,'--report',$buildReport) 'Build P4.32 Announce-hide ARM64')
  $build=Get-Content -LiteralPath $buildReport -Raw|ConvertFrom-Json
  Guard ($build.scope -ceq 'p432-static-announce-hide-arm64') 'P4.32 build scope mismatch'
  Guard ($build.payloadVerified -eq $true -and
         [int]$build.changedLibcocosBytes -eq 4 -and
         $build.missionVisibilityPreserved -eq $true -and
         $build.missionClickRoutingChanged -eq $false -and
         $build.shopChanged -eq $false -and
         $build.announceHidden -eq $true -and
         $build.townPromoChanged -eq $false -and
         $build.scoutChanged -eq $false -and
         $build.bootAgentChanged -eq $false -and
         $build.walletSaveOwnershipChanged -eq $false) 'P4.32 build safety report failed'
  Guard ($build.sourceLibcocosSha256 -ceq $ExpectedP431Lib) 'P4.32 source libcocos hash mismatch'
  Guard ($build.announceOldBytes -ceq 'e1030032' -and $build.announceNewBytes -ceq 'e1031f2a') 'P4.32 Announce instruction mismatch'
  $patchedLib=[string]$build.patchedLibcocosSha256
  Guard ($patchedLib -match '^[0-9a-f]{64}$' -and $patchedLib -cne $ExpectedP431Lib) 'P4.32 patched libcocos hash invalid'

  $toolDir=Join-Path $RepoRoot '.p426-tools'
  if(-not (Test-Path -LiteralPath $toolDir -PathType Container)){[void](New-Item -ItemType Directory -Force -Path $toolDir)}
  $signerJar=Join-Path $toolDir 'uber-apk-signer-1.3.0.jar'
  if(-not (Test-Path -LiteralPath $signerJar -PathType Leaf)){Invoke-WebRequest -UseBasicParsing -Uri $SignerUrl -OutFile $signerJar}
  Guard ((Sha $signerJar) -ceq $SignerSha) 'Pinned signer.jar SHA mismatch'
  [void](RunNative 'java' @('-jar',$signerJar,'--apks',$stageDir,'--out',$signedDir,'--allowResign') 'Sign P4.32 ARM64')
  $signed=@(Get-ChildItem -LiteralPath $signedDir -Filter '*.apk' -File -Recurse)
  Guard ($signed.Count -eq 1) ('Expected one signed P4.32 APK, found '+$signed.Count)
  Guard ((Signer $signed[0].FullName) -ceq $Cert) 'P4.32 candidate signer mismatch'

  [void](RunNative $Python @($Builder,'--source-arm64',$sourceArm,'--verify-candidate',$signed[0].FullName,
    '--expected-patched-lib-sha',$patchedLib,'--report',$verifyReport) 'Verify signed P4.32 payload')
  $verify=Get-Content -LiteralPath $verifyReport -Raw|ConvertFrom-Json
  Guard ($verify.payloadVerified -eq $true -and $verify.patchedLibcocosSha256 -ceq $patchedLib) 'Signed P4.32 verification failed'
  Guard ((ZipEntrySha $signed[0].FullName 'lib/arm64-v8a/libsaomd_boot.js.so') -ceq $ExpectedP420Boot) 'P4.20 boot changed in signed candidate'

  [void](New-Item -ItemType Directory -Force -Path $Prepared)
  Copy-Item -LiteralPath $signed[0].FullName -Destination $Candidate
  $candidateSha=Sha $Candidate
  [ordered]@{
    scope='SAOMD-P4.32-static-Announce-hide-ARM64-only'
    build=555
    targetSerial=$Serial
    sourceBaseSha256=$ExpectedBaseSha
    sourceArm64Sha256=[string]$build.sourceArm64Sha256
    sourceLibcocosSha256=$ExpectedP431Lib
    patchedLibcocosSha256=$patchedLib
    p420BootSha256=$ExpectedP420Boot
    announcePatchOffset=[int64]$build.announcePatchOffset
    announceOldBytes=[string]$build.announceOldBytes
    announceNewBytes=[string]$build.announceNewBytes
    missionPatchOffset=[int64]$build.missionPatchOffset
    missionBytesPreserved=[string]$build.missionBytesPreserved
    arm64CandidateSha256=$candidateSha
    certificateSha256=$Cert
    changedInstalledMembers=@('split_config.arm64_v8a')
    changedLibcocosBytes=4
    missionVisibilityPreserved=$true
    missionClickRoutingChanged=$false
    shopChanged=$false
    announceHidden=$true
    townPromoChanged=$false
    scoutChanged=$false
    backendWalletOwnershipChanged=$false
    gameSaveChanged=$false
  }|ConvertTo-Json -Depth 6|Set-Content -LiteralPath $Manifest -Encoding UTF8

  Write-Host ''
  Write-Host 'PASS: exact P4.31 Mission-visible ARM64 + exact P4.26 BASE verified.'
  Write-Host 'PASS: P4.32 statically changes exactly ONE 4-byte Announce visibility argument in libcocos2dcpp.'
  Write-Host 'PASS: Announce setVisible(true) becomes setVisible(false); original setVisible call remains untouched.'
  Write-Host 'PASS: P4.31 Mission visibility and exact P4.20 boot agent are preserved.'
  Write-Host 'PASS: Shop/Town promo/Mission click routing/Scout/wallet/ownership/save remain unchanged.'
  Write-Host ('PASS: patched P4.32 libcocos SHA256 '+$patchedLib)
  Write-Host ('PASS: signed P4.32 ARM64 candidate SHA256 '+$candidateSha)
  Write-Host 'PASS: ZERO installation/backend/wallet/ownership/save changes during preparation.'
  Write-Host 'NEXT: run Install-SAOMD-P4.32-Announce-Hide.ps1 -ReviewOnly'
}finally{
  Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}
