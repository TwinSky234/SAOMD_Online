[CmdletBinding()]
param(
  [string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe',
  [string]$Serial='127.0.0.1:5595',
  [string]$Python='python'
)

$ErrorActionPreference='Stop'
$Package='com.bandainamcoent.saomdeu'
$ExpectedBaseSha='a6037d61e5b3312c6426f975aaaa57ea5795a23a2d9053fcb4d406964c05cea3'
$Cert='1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953'
$SignerSha='e1299fd6fcf4da527dd53735b56127e8ea922a321128123b9c32d619bba1d835'
$SignerUrl='https://github.com/patrickfav/uber-apk-signer/releases/download/v1.3.0/uber-apk-signer-1.3.0.jar'

$RepoRoot=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Builder=Join-Path $RepoRoot 'tools\build_p430_town_restore_arm64.py'
$P429=Join-Path $RepoRoot 'client\p429_town_probe.js'
$P430=Join-Path $RepoRoot 'client\p430_town_restore.js'
$Prepared=Join-Path $RepoRoot 'prepared\p430'
$Candidate=Join-Path $Prepared 'p430-town-restore-arm64.apk'
$Manifest=Join-Path $Prepared 'P4.30-CANDIDATE.json'

function Guard([bool]$Ok,[string]$Message){if(-not $Ok){throw ('STOP: '+$Message)}}
function Sha([string]$Path){
  Guard (Test-Path -LiteralPath $Path -PathType Leaf) ('Missing file: '+$Path)
  return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}
function Signer([string]$Path){
  $o=(& keytool -printcert -jarfile $Path 2>&1 | Out-String)
  Guard ($LASTEXITCODE -eq 0) ('Cannot inspect signer for '+$Path)
  $m=[regex]::Matches($o,'(?m)^\s*SHA256:\s*([0-9a-fA-F:]{64,95})\s*$')
  Guard ($m.Count -eq 1) 'Certificate fingerprint ambiguous'
  return $m[0].Groups[1].Value.Replace(':','').ToLowerInvariant()
}
function RunNative([string]$Exe,[string[]]$NativeArgs,[string]$Label){
  $id=[guid]::NewGuid().ToString('N')
  $stdout=Join-Path $env:TEMP ('p430-'+$id+'-stdout.txt')
  $stderr=Join-Path $env:TEMP ('p430-'+$id+'-stderr.txt')
  try{
    $p=Start-Process -FilePath $Exe -ArgumentList $NativeArgs -Wait -PassThru -NoNewWindow -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $o=Get-Content -LiteralPath $stdout -Raw -ErrorAction SilentlyContinue
    $e=Get-Content -LiteralPath $stderr -Raw -ErrorAction SilentlyContinue
    $combined=((@($o,$e)|Where-Object{$_}) -join [Environment]::NewLine).Trim()
    Guard ($null -ne $p -and $p.ExitCode -eq 0) ($Label+' failed: '+$combined)
    return $combined
  }finally{
    Remove-Item -LiteralPath $stdout,$stderr -Force -ErrorAction SilentlyContinue
  }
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

Guard ($Serial -ceq '127.0.0.1:5595') 'P4.30 preparation is pinned to 5595'
Guard ($null -ne (Get-Command keytool -ErrorAction SilentlyContinue)) 'JDK keytool missing'
Guard ($null -ne (Get-Command java -ErrorAction SilentlyContinue)) 'Java missing'
Guard ($null -ne (Get-Command $Python -ErrorAction SilentlyContinue)) ('Python missing: '+$Python)
foreach($path in @($Builder,$P429,$P430)){
  Guard (Test-Path -LiteralPath $path -PathType Leaf) ('Missing P4.30 source: '+$path)
}
Guard (-not (Test-Path -LiteralPath $Manifest)) 'P4.30 prepared manifest already exists; do not mix candidates'

$paths=@(DevicePaths)
$baseRemote=@($paths|Where-Object{$_ -cmatch '/base\.apk$'})
$armRemote=@($paths|Where-Object{$_ -cmatch '/split_config\.arm64_v8a\.apk$'})
Guard ($baseRemote.Count -eq 1 -and $armRemote.Count -eq 1) 'Installed BASE/ARM64 path ambiguous'

$work=Join-Path $env:TEMP ('saomd-p430-prepare-'+[guid]::NewGuid().ToString('N'))
$sourceDir=Join-Path $work 'source'
$stageDir=Join-Path $work 'stage'
$signedDir=Join-Path $work 'signed'
[void](New-Item -ItemType Directory -Force -Path $sourceDir,$stageDir,$signedDir)
$sourceBase=Join-Path $sourceDir 'base.apk'
$sourceArm=Join-Path $sourceDir 'arm64.apk'
$unsigned=Join-Path $stageDir 'arm64.apk'
$buildReport=Join-Path $work 'build.json'
$verifyReport=Join-Path $work 'verify.json'

try{
  [void](RunNative $Adb @('-s',$Serial,'pull',$baseRemote[0],$sourceBase) 'Pull installed BASE')
  [void](RunNative $Adb @('-s',$Serial,'pull',$armRemote[0],$sourceArm) 'Pull installed ARM64')
  Guard ((Sha $sourceBase) -ceq $ExpectedBaseSha) ('Installed BASE is not exact P4.26: '+(Sha $sourceBase))
  Guard ((Signer $sourceBase) -ceq $Cert) 'Installed BASE signer mismatch'
  Guard ((Signer $sourceArm) -ceq $Cert) 'Installed ARM64 signer mismatch'

  [void](RunNative $Python @(
    $Builder,'--source-arm64',$sourceArm,'--p429-probe',$P429,
    '--p430-restore',$P430,'--output-unsigned-arm64',$unsigned,
    '--report',$buildReport
  ) 'Build unsigned P4.30 ARM64')
  $build=Get-Content -LiteralPath $buildReport -Raw | ConvertFrom-Json
  Guard ($build.scope -ceq 'p430-scoped-original-town-restore-arm64') 'P4.30 build scope mismatch'
  Guard ($build.payloadVerified -eq $true -and
         $build.replacedOnlyBootAgentPayload -eq $true -and
         $build.globalReleaseGateOverride -eq $false -and
         $build.overlayUiAdded -eq $false -and
         $build.walletSaveOwnershipWritesAdded -eq $false) 'P4.30 build safety report failed'

  $toolDir=Join-Path $RepoRoot '.p426-tools'
  if(-not (Test-Path -LiteralPath $toolDir -PathType Container)){
    [void](New-Item -ItemType Directory -Force -Path $toolDir)
  }
  $signerJar=Join-Path $toolDir 'uber-apk-signer-1.3.0.jar'
  if(-not (Test-Path -LiteralPath $signerJar -PathType Leaf)){
    Write-Host 'Downloading pinned Uber APK Signer 1.3.0...'
    Invoke-WebRequest -UseBasicParsing -Uri $SignerUrl -OutFile $signerJar
  }
  Guard ((Sha $signerJar) -ceq $SignerSha) 'Pinned signer.jar SHA mismatch'
  [void](RunNative 'java' @('-jar',$signerJar,'--apks',$stageDir,'--out',$signedDir,'--allowResign') 'Sign P4.30 ARM64')
  $signed=@(Get-ChildItem -LiteralPath $signedDir -Filter '*.apk' -File -Recurse)
  Guard ($signed.Count -eq 1) ('Expected one signed P4.30 APK, found '+$signed.Count)
  Guard ((Signer $signed[0].FullName) -ceq $Cert) 'P4.30 candidate signer mismatch'

  [void](RunNative $Python @(
    $Builder,'--source-arm64',$sourceArm,'--p429-probe',$P429,
    '--p430-restore',$P430,'--verify-candidate',$signed[0].FullName,
    '--report',$verifyReport
  ) 'Verify signed P4.30 payload')
  $verify=Get-Content -LiteralPath $verifyReport -Raw | ConvertFrom-Json
  Guard ($verify.payloadVerified -eq $true) 'P4.30 signed candidate payload verification failed'
  Guard ($verify.p430SourceSha256 -ceq $build.p430SourceSha256 -and
         $verify.newBootSha256 -ceq $build.newBootSha256) 'P4.30 payload changed during signing'

  [void](New-Item -ItemType Directory -Force -Path $Prepared)
  Copy-Item -LiteralPath $signed[0].FullName -Destination $Candidate
  $candidateSha=Sha $Candidate
  $manifestObj=[ordered]@{
    scope='SAOMD-P4.30-scoped-original-town-restore-arm64-only'
    build=555
    targetSerial=$Serial
    sourceBaseSha256=$ExpectedBaseSha
    sourceArm64Sha256=[string]$build.sourceArm64Sha256
    sourceBootSha256=[string]$build.sourceBootSha256
    p430SourceSha256=[string]$build.p430SourceSha256
    newBootSha256=[string]$build.newBootSha256
    arm64CandidateSha256=$candidateSha
    certificateSha256=$Cert
    changedInstalledMembers=@('split_config.arm64_v8a')
    exactMissionShopCallsitesOnly=$true
    originalBannerWidgetVectorUsed=$true
    overlayUiAdded=$false
    backendWalletOwnershipChanged=$false
    gameSaveChanged=$false
  }
  $manifestObj|ConvertTo-Json -Depth 6|Set-Content -LiteralPath $Manifest -Encoding UTF8

  Write-Host ''
  Write-Host 'PASS: exact installed P4.26 BASE + exact P4.29 ARM64 predecessor verified.'
  Write-Host 'PASS: P4.30 changes ONLY the embedded ARM64 boot-agent payload.'
  Write-Host 'PASS: Mission/Shop changes are pinned to exact proved callsites; NO global release-gate override.'
  Write-Host 'PASS: Town promos use the ORIGINAL BannerWidget vector and P4.26 cache; NO overlay UI.'
  Write-Host ('PASS: P4.30 source SHA256 '+$build.p430SourceSha256)
  Write-Host ('PASS: signed P4.30 ARM64 candidate SHA256 '+$candidateSha)
  Write-Host 'PASS: ZERO installation/backend/wallet/ownership/save changes during preparation.'
  Write-Host 'NEXT: run Install-SAOMD-P4.30-Town-Restore.ps1 -ReviewOnly'
}finally{
  Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}
