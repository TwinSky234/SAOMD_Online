[CmdletBinding()]
param(
  [string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe',
  [string]$Serial='127.0.0.1:5595',
  [string]$Python='python'
)

$ErrorActionPreference='Stop'
$Package='com.bandainamcoent.saomdeu'
$SourceBaseSha='b481475e97610e983f9c2a69a89859d0e599b0827df51f0ac616f6198ddf96f2'
$P420AgentSha='f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69'
$DexSha='2969cc548f0de5517b2d9f453a7cdb76f4605871f76aaca33b5ee0ba2c4b33f6'
$Cert='1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953'
$DexSourceSha='ada873afc2cf5fcc9586e1372b70c6a7446566e4'
$SignerSha='e1299fd6fcf4da527dd53735b56127e8ea922a321128123b9c32d619bba1d835'
$SignerUrl='https://github.com/patrickfav/uber-apk-signer/releases/download/v1.3.0/uber-apk-signer-1.3.0.jar'

$RepoRoot=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Dex=Join-Path $RepoRoot 'generated\p426\classes2.dex'
$DexHashFile=Join-Path $RepoRoot 'generated\p426\classes2.sha256'
$DexProv=Join-Path $RepoRoot 'generated\p426\provenance.txt'
$Helper=Join-Path $RepoRoot 'tools\prepare_p426_base.py'
$Prepared=Join-Path $RepoRoot 'prepared\p426'
$Candidate=Join-Path $Prepared 'p426-base.apk'
$Manifest=Join-Path $Prepared 'P4.26-CANDIDATE.json'

function Guard([bool]$Ok,[string]$Message){if(-not $Ok){throw ('STOP: '+$Message)}}
function Sha([string]$Path){Guard (Test-Path -LiteralPath $Path -PathType Leaf) ('Missing file: '+$Path);return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()}
function Signer([string]$Path){
  $o=(& keytool -printcert -jarfile $Path 2>&1 | Out-String)
  Guard ($LASTEXITCODE -eq 0) ('Cannot inspect signer for '+$Path)
  $m=[regex]::Matches($o,'(?m)^\s*SHA256:\s*([0-9a-fA-F:]{64,95})\s*$')
  Guard ($m.Count -eq 1) 'Certificate fingerprint ambiguous'
  return $m[0].Groups[1].Value.Replace(':','').ToLowerInvariant()
}
function RunNative([string]$Exe,[string[]]$NativeArgs,[string]$Label){
  $id=[guid]::NewGuid().ToString('N')
  $stdout=Join-Path $env:TEMP ('p426-'+$id+'-stdout.txt')
  $stderr=Join-Path $env:TEMP ('p426-'+$id+'-stderr.txt')
  try{
    $p=Start-Process -FilePath $Exe -ArgumentList $NativeArgs -Wait -PassThru -NoNewWindow -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $o=Get-Content -LiteralPath $stdout -Raw -ErrorAction SilentlyContinue
    $e=Get-Content -LiteralPath $stderr -Raw -ErrorAction SilentlyContinue
    $combined=((@($o,$e)|Where-Object{$_}) -join "`n").Trim()
    Guard ($null -ne $p -and $p.ExitCode -eq 0) ($Label+' failed: '+$combined)
    return $combined
  } finally { Remove-Item -LiteralPath $stdout,$stderr -Force -ErrorAction SilentlyContinue }
}
function DevicePaths(){
  Guard (Test-Path -LiteralPath $Adb -PathType Leaf) ('ADB missing: '+$Adb)
  $state=(& $Adb -s $Serial get-state 2>$null | Out-String).Trim()
  Guard ($LASTEXITCODE -eq 0 -and $state -ceq 'device') 'BlueStacks 5595 is not connected'
  $dump=(& $Adb -s $Serial shell dumpsys package $Package 2>$null | Out-String)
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
function ZipEntrySha([string]$ZipPath,[string]$EntryName){
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $zip=[System.IO.Compression.ZipFile]::OpenRead($ZipPath)
  try{
    $entry=$zip.GetEntry($EntryName)
    Guard ($null -ne $entry) ('Missing ZIP member '+$EntryName)
    $stream=$entry.Open()
    try{
      $h=[System.Security.Cryptography.SHA256]::Create()
      try{$bytes=$h.ComputeHash($stream)}finally{$h.Dispose()}
      return ([BitConverter]::ToString($bytes)).Replace('-','').ToLowerInvariant()
    }finally{$stream.Dispose()}
  }finally{$zip.Dispose()}
}

Guard ($Serial -ceq '127.0.0.1:5595') 'P4.26 preparation is pinned to 5595'
Guard ($null -ne (Get-Command keytool -ErrorAction SilentlyContinue)) 'JDK keytool missing from PATH'
Guard ($null -ne (Get-Command java -ErrorAction SilentlyContinue)) 'Java missing from PATH'
Guard ($null -ne (Get-Command $Python -ErrorAction SilentlyContinue)) ('Python missing: '+$Python)
Guard (Test-Path -LiteralPath $Dex -PathType Leaf) 'generated/p426/classes2.dex missing; git pull first'
Guard (Test-Path -LiteralPath $DexHashFile -PathType Leaf) 'generated P4.26 dex hash file missing'
Guard (Test-Path -LiteralPath $DexProv -PathType Leaf) 'generated P4.26 provenance missing'
Guard (Test-Path -LiteralPath $Helper -PathType Leaf) 'P4.26 candidate helper missing'
Guard ((Sha $Dex) -ceq $DexSha) 'P4.26 classes2.dex SHA mismatch'
$hashText=Get-Content -LiteralPath $DexHashFile -Raw
Guard ($hashText -match [regex]::Escape($DexSha)) 'P4.26 classes2.sha256 does not match expected artifact'
$prov=Get-Content -LiteralPath $DexProv -Raw
Guard ($prov -match 'scope=P4\.26-content-sync-gateway-dex') 'P4.26 generated provenance scope mismatch'
Guard ($prov -match ('source_sha='+[regex]::Escape($DexSourceSha))) 'P4.26 generated DEX is not from reviewed source commit'
Guard (-not (Test-Path -LiteralPath $Manifest)) 'P4.26 prepared manifest already exists; do not mix candidates'

$paths=@(DevicePaths)
$baseRemote=@($paths|Where-Object{$_ -cmatch '/base\.apk$'})
$armRemote=@($paths|Where-Object{$_ -cmatch '/split_config\.arm64_v8a\.apk$'})
Guard ($baseRemote.Count -eq 1 -and $armRemote.Count -eq 1) 'Installed BASE/ARM64 path is ambiguous'

$work=Join-Path $env:TEMP ('saomd-p426-prepare-'+[guid]::NewGuid().ToString('N'))
$sourceDir=Join-Path $work 'source'
$stageDir=Join-Path $work 'staged'
$signedDir=Join-Path $work 'signed'
[void](New-Item -ItemType Directory -Force -Path $sourceDir,$stageDir,$signedDir)
$sourceBase=Join-Path $sourceDir 'base.apk'
$sourceArm=Join-Path $sourceDir 'arm64.apk'
$unsigned=Join-Path $stageDir 'base.apk'

try{
  [void](RunNative $Adb @('-s',$Serial,'pull',$baseRemote[0],$sourceBase) 'Pull installed BASE')
  [void](RunNative $Adb @('-s',$Serial,'pull',$armRemote[0],$sourceArm) 'Pull installed ARM64')
  Guard ((Sha $sourceBase) -ceq $SourceBaseSha) ('Installed BASE is not exact P4.11 baseline: '+(Sha $sourceBase))
  Guard ((Signer $sourceBase) -ceq $Cert) 'Installed BASE signing certificate mismatch'
  Guard ((Signer $sourceArm) -ceq $Cert) 'Installed ARM64 signing certificate mismatch'
  Guard ((ZipEntrySha $sourceArm 'lib/arm64-v8a/libsaomd_boot.js.so') -ceq $P420AgentSha) 'Installed ARM64 is not the proven P4.20 boot agent'
  $sourceArmSha=Sha $sourceArm

  [void](RunNative $Python @($Helper,'--source-base',$sourceBase,'--dex',$Dex,'--output',$unsigned) 'Build unsigned P4.26 BASE')

  $toolDir=Join-Path $RepoRoot '.p426-tools'
  if(-not (Test-Path -LiteralPath $toolDir -PathType Container)){[void](New-Item -ItemType Directory -Force -Path $toolDir)}
  $signerJar=Join-Path $toolDir 'uber-apk-signer-1.3.0.jar'
  if(-not (Test-Path -LiteralPath $signerJar -PathType Leaf)){
    Write-Host 'Downloading pinned Uber APK Signer 1.3.0...'
    Invoke-WebRequest -UseBasicParsing -Uri $SignerUrl -OutFile $signerJar
  }
  Guard ((Sha $signerJar) -ceq $SignerSha) 'Pinned signer.jar SHA mismatch'
  [void](RunNative 'java' @('-jar',$signerJar,'--apks',$stageDir,'--out',$signedDir,'--allowResign') 'Sign P4.26 BASE')

  $signed=@(Get-ChildItem -LiteralPath $signedDir -Filter '*.apk' -File -Recurse)
  Guard ($signed.Count -eq 1) ('Expected one signed BASE candidate, found '+$signed.Count)
  Guard ((Signer $signed[0].FullName) -ceq $Cert) 'P4.26 candidate signing certificate mismatch'
  Guard ((ZipEntrySha $signed[0].FullName 'classes2.dex') -ceq $DexSha) 'Signed P4.26 BASE lost exact classes2.dex'
  [void](RunNative $Python @($Helper,'--source-base',$sourceBase,'--dex',$Dex,'--verify-candidate',$signed[0].FullName) 'Verify signed P4.26 BASE payload')

  [void](New-Item -ItemType Directory -Force -Path $Prepared)
  Copy-Item -LiteralPath $signed[0].FullName -Destination $Candidate
  $candidateSha=Sha $Candidate
  $manifestObj=[ordered]@{
    scope='SAOMD-P4.26-content-sync-base-only'
    build=555
    targetSerial=$Serial
    sourceBaseSha256=$SourceBaseSha
    sourceArm64Sha256=$sourceArmSha
    sourceP420AgentSha256=$P420AgentSha
    classes2DexSha256=$DexSha
    classes2SourceCommit=$DexSourceSha
    baseCandidateSha256=$candidateSha
    certificateSha256=$Cert
    changedInstalledMembers=@('base')
    arm64InheritedUnchanged=$true
    backendWalletOwnershipChanged=$false
  }
  $manifestObj|ConvertTo-Json -Depth 6|Set-Content -LiteralPath $Manifest -Encoding UTF8

  Write-Host ''
  Write-Host 'PASS: exact installed P4.11 BASE + proven P4.20 ARM64 source verified.'
  Write-Host 'PASS: P4.26 candidate changes BASE classes2.dex only; P4.20 ARM64 remains inherited unchanged.'
  Write-Host ('PASS: P4.26 classes2.dex SHA256 '+$DexSha)
  Write-Host ('PASS: signed P4.26 BASE candidate SHA256 '+$candidateSha)
  Write-Host 'PASS: ZERO installation/backend/wallet/ownership changes during preparation.'
  Write-Host 'NEXT: run Install-SAOMD-P4.26-Content-Sync.ps1 -ReviewOnly'
} finally {
  Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}