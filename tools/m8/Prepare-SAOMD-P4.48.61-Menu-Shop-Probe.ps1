[CmdletBinding()]
param(
  [string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe',
  [string]$SignerJar=''
)
$ErrorActionPreference='Stop'
$Serial='127.0.0.1:5595'
$Package='com.bandainamcoent.saomdeu'
$ExpectedBase='edb50c502fb016ef37bcf02a6d949c8db1f3e9a783ecc514acf699b6c66116ad'
$ExpectedLib='2c4a79131dc1846353c67a4cfa568e1870a11e373499f5c97c52bb9df3b17958'
$ExpectedCert='1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953'
function Guard([bool]$Ok,[string]$Message){if(-not $Ok){throw ('STOP: '+$Message)}}
function Sha([string]$Path){Guard(Test-Path -LiteralPath $Path -PathType Leaf)('Missing '+$Path);(Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()}
function Signer([string]$Path){
  $o=(& keytool -printcert -jarfile $Path 2>&1|Out-String)
  Guard($LASTEXITCODE -eq 0)('Cannot inspect signer: '+$Path)
  $m=[regex]::Matches($o,'(?m)^\s*SHA256:\s*([0-9a-fA-F:]{64,95})\s*$')
  Guard($m.Count -eq 1)'Certificate SHA256 ambiguous'
  $m[0].Groups[1].Value.Replace(':','').ToLowerInvariant()
}
function EntrySha([string]$Apk,[string]$Name){
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $z=[IO.Compression.ZipFile]::OpenRead($Apk)
  try{
    $e=$z.Entries|Where-Object FullName -ceq $Name
    Guard($null-ne $e)('Missing ZIP entry '+$Name)
    $s=$e.Open();try{$h=[Security.Cryptography.SHA256]::Create();try{([BitConverter]::ToString($h.ComputeHash($s))).Replace('-','').ToLowerInvariant()}finally{$h.Dispose()}}finally{$s.Dispose()}
  }finally{$z.Dispose()}
}
Guard(Test-Path -LiteralPath $Adb -PathType Leaf)('ADB missing '+$Adb)
Guard($null-ne(Get-Command python -ErrorAction SilentlyContinue))'python missing'
Guard($null-ne(Get-Command java -ErrorAction SilentlyContinue))'Java missing'
Guard($null-ne(Get-Command keytool -ErrorAction SilentlyContinue))'keytool missing'
$state=(& $Adb -s $Serial get-state 2>&1|Out-String).Trim()
Guard($LASTEXITCODE -eq 0 -and $state -ceq 'device')'BlueStacks 5595 is not connected'
$dump=(& $Adb -s $Serial shell dumpsys package $Package 2>&1|Out-String)
Guard($LASTEXITCODE -eq 0 -and $dump-match '\bversionCode=555\b')'Wrong package/version on 5595'
$paths=@(& $Adb -s $Serial shell pm path $Package 2>&1|ForEach-Object{([string]$_).Trim()})
$paths=@($paths|Where-Object{$_ -cmatch '^package:(/.+\.apk)$'}|ForEach-Object{$matches[1]})
Guard($paths.Count -eq 9)('Expected nine installed splits, got '+$paths.Count)
$base=@($paths|Where-Object{$_ -cmatch '/base\.apk$'})
$arm=@($paths|Where-Object{$_ -cmatch '/split_config\.arm64_v8a\.apk$'})
Guard($base.Count -eq 1 -and $arm.Count -eq 1)'BASE/ARM64 installed path not unique'
$Prepared=Join-Path $PSScriptRoot 'prepared\p44861'
if(Test-Path $Prepared){Remove-Item $Prepared -Recurse -Force}
[void](New-Item -ItemType Directory -Path $Prepared)
$SourceBase=Join-Path $Prepared 'source-base.apk'
$SourceArm=Join-Path $Prepared 'source-p44860-arm64.apk'
& $Adb -s $Serial pull $base[0] $SourceBase | Out-Null
Guard($LASTEXITCODE -eq 0)'Failed to pull installed BASE'
& $Adb -s $Serial pull $arm[0] $SourceArm | Out-Null
Guard($LASTEXITCODE -eq 0)'Failed to pull installed ARM64'
Guard((Sha $SourceBase)-ceq $ExpectedBase)'Installed BASE is not exact expected build555 BASE'
Guard((Signer $SourceArm)-ceq $ExpectedCert)'Installed ARM64 signer mismatch'
Guard((EntrySha $SourceArm 'lib/arm64-v8a/libcocos2dcpp.so')-ceq $ExpectedLib)'Installed libcocos is not exact P4.33 lineage'
$SourceArmSha=Sha $SourceArm
$SourceBootSha=EntrySha $SourceArm 'lib/arm64-v8a/libsaomd_boot.js.so'
$baseline=[ordered]@{
 milestone='P4.48.60-installed-baseline-capture'
 capturedAt=(Get-Date).ToString('o')
 serial=$Serial
 package=$Package
 versionCode=555
 baseSha256=(Sha $SourceBase)
 arm64Sha256=$SourceArmSha
 bootSha256=$SourceBootSha
 libcocosSha256=$ExpectedLib
 signerSha256=$ExpectedCert
 installedSplitCount=$paths.Count
}
$baseline|ConvertTo-Json -Depth 5|Set-Content (Join-Path $Prepared 'P4.48.60-INSTALLED-BASELINE.json') -Encoding UTF8
Write-Host ('PASS: exact installed P4.48.60 candidate baseline captured from 5595.')
Write-Host ('ARM64_SHA256: '+$SourceArmSha)
Write-Host ('BOOT_SHA256:  '+$SourceBootSha)
$Unsigned=Join-Path $Prepared 'p44861-arm64-unsigned.apk'
$Report=Join-Path $Prepared 'P4.48.61-CANDIDATE.json'
$Payload=Join-Path $PSScriptRoot 'payload\p44861_menu_shop_probe.js'
& python (Join-Path $PSScriptRoot 'tools\build_p44861_menu_shop_probe.py') --source $SourceArm --payload $Payload --output $Unsigned --report $Report
Guard($LASTEXITCODE -eq 0)'P4.48.61 builder failed'
if([string]::IsNullOrWhiteSpace($SignerJar)){
  $roots=@($PSScriptRoot,(Join-Path $env:USERPROFILE 'Downloads\SAOMD-BlueStacks-Bridge-Test'),(Join-Path $env:USERPROFILE 'Downloads'))|Where-Object{Test-Path $_}
  $hits=@();foreach($r in $roots){$hits+=@(Get-ChildItem -LiteralPath $r -Filter 'uber-apk-signer*.jar' -File -Recurse -ErrorAction SilentlyContinue)}
  $hits=@($hits|Sort-Object FullName -Unique)
  if($hits.Count -gt 0){$SignerJar=$hits[0].FullName}
}
if([string]::IsNullOrWhiteSpace($SignerJar)-or -not(Test-Path -LiteralPath $SignerJar -PathType Leaf)){
  Write-Warning 'Unsigned candidate prepared but uber-apk-signer was not found.'
  Write-Warning 'Re-run Prepare with -SignerJar "C:\path\to\uber-apk-signer.jar".'
  exit 2
}
$SignIn=Join-Path $Prepared 'sign-input';$SignOut=Join-Path $Prepared 'signed'
[void](New-Item -ItemType Directory -Path $SignIn);[void](New-Item -ItemType Directory -Path $SignOut)
Copy-Item $Unsigned (Join-Path $SignIn 'p44861-arm64.apk') -Force
& java -jar $SignerJar --apks $SignIn --out $SignOut --allowResign
Guard($LASTEXITCODE -eq 0)'APK signer failed'
$apks=@(Get-ChildItem $SignOut -Filter '*.apk' -File)
Guard($apks.Count -eq 1)('Expected one signed candidate, got '+$apks.Count)
$Final=Join-Path $Prepared 'P4.48.61-MENU-SHOP-READONLY-PROBE-arm64.apk'
Copy-Item $apks[0].FullName $Final -Force
Guard((Signer $Final)-ceq $ExpectedCert)'Signed candidate signer mismatch'
$m=Get-Content $Report -Raw|ConvertFrom-Json
$m|Add-Member -NotePropertyName signedCandidateSha256 -NotePropertyValue (Sha $Final) -Force
$m|Add-Member -NotePropertyName signedCandidateSignerSha256 -NotePropertyValue (Signer $Final) -Force
$m.status='SIGNED_PREPARED'
$m|ConvertTo-Json -Depth 8|Set-Content $Report -Encoding UTF8
Write-Host 'PASS: P4.48.61 read-only Menu/Shop candidate prepared and signed.'
Write-Host ('CANDIDATE: '+$Final)
Write-Host ('SHA256:   '+(Sha $Final))
Write-Host 'NEXT: run .\Review-P44861-Menu-Shop-Probe.ps1'
