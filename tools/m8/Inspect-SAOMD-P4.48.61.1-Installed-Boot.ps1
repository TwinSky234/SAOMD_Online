[CmdletBinding()]
param([string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe')
$ErrorActionPreference='Stop'
$Serial='127.0.0.1:5595'
$Package='com.bandainamcoent.saomdeu'
$Boot='lib/arm64-v8a/libsaomd_boot.js.so'
$Lib='lib/arm64-v8a/libcocos2dcpp.so'
$ExpectedLib='2c4a79131dc1846353c67a4cfa568e1870a11e373499f5c97c52bb9df3b17958'
$ExpectedCert='1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953'
function Guard([bool]$Ok,[string]$Message){if(-not $Ok){throw ('STOP: '+$Message)}}
function Sha([string]$Path){Guard(Test-Path -LiteralPath $Path -PathType Leaf)('Missing '+$Path);(Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()}
function HashBytes([byte[]]$Bytes){$h=[Security.Cryptography.SHA256]::Create();try{([BitConverter]::ToString($h.ComputeHash($Bytes))).Replace('-','').ToLowerInvariant()}finally{$h.Dispose()}}
function Signer([string]$Path){$o=(& keytool -printcert -jarfile $Path 2>&1|Out-String);Guard($LASTEXITCODE -eq 0)('Cannot inspect signer: '+$Path);$m=[regex]::Matches($o,'(?m)^\s*SHA256:\s*([0-9a-fA-F:]{64,95})\s*$');Guard($m.Count -eq 1)'Certificate SHA256 ambiguous';$m[0].Groups[1].Value.Replace(':','').ToLowerInvariant()}
function ContainsAscii([byte[]]$Bytes,[string]$Text){[byte[]]$needle=[Text.Encoding]::ASCII.GetBytes($Text);if($needle.Length -eq 0 -or $Bytes.Length -lt $needle.Length){return $false};for($i=0;$i -le $Bytes.Length-$needle.Length;$i++){$ok=$true;for($j=0;$j -lt $needle.Length;$j++){if($Bytes[$i+$j] -ne $needle[$j]){$ok=$false;break}};if($ok){return $true}};return $false}
Guard(Test-Path -LiteralPath $Adb -PathType Leaf)('ADB missing '+$Adb)
Guard($null-ne(Get-Command keytool -ErrorAction SilentlyContinue))'keytool missing'
$state=(& $Adb -s $Serial get-state 2>&1|Out-String).Trim();Guard($LASTEXITCODE -eq 0 -and $state -ceq 'device')'BlueStacks 5595 unavailable'
$dump=(& $Adb -s $Serial shell dumpsys package $Package 2>&1|Out-String);Guard($LASTEXITCODE-eq 0 -and $dump-match '\bversionCode=555\b')'Wrong package/version'
$paths=@(& $Adb -s $Serial shell pm path $Package 2>&1|ForEach-Object{([string]$_).Trim()})
$arm=@($paths|Where-Object{$_ -cmatch '^package:(/.*/split_config\.arm64_v8a\.apk)$'}|ForEach-Object{$matches[1]});Guard($arm.Count-eq 1)'Installed ARM64 path ambiguous'
$tmp=Join-Path $env:TEMP ('p448611-'+[guid]::NewGuid().ToString('N')+'.apk')
try{
 & $Adb -s $Serial pull $arm[0] $tmp|Out-Null;Guard($LASTEXITCODE-eq 0 -and (Test-Path -LiteralPath $tmp -PathType Leaf))'Failed to pull installed ARM64'
 $armSha=Sha $tmp;$cert=Signer $tmp;Guard($cert-ceq $ExpectedCert)('Signer mismatch: '+$cert)
 Add-Type -AssemblyName System.IO.Compression.FileSystem;$z=[IO.Compression.ZipFile]::OpenRead($tmp)
 try{
  $be=$z.GetEntry($Boot);$le=$z.GetEntry($Lib);Guard($null-ne $be -and $null-ne $le)'Required ARM64 entries missing'
  $bms=New-Object IO.MemoryStream;$bs=$be.Open();try{$bs.CopyTo($bms)}finally{$bs.Dispose()};[byte[]]$boot=$bms.ToArray();$bms.Dispose()
  $lms=New-Object IO.MemoryStream;$ls=$le.Open();try{$ls.CopyTo($lms)}finally{$ls.Dispose()};[byte[]]$lib=$lms.ToArray();$lms.Dispose()
  $bootSha=HashBytes $boot;$libSha=HashBytes $lib;Guard($libSha-ceq $ExpectedLib)('libcocos lineage changed: '+$libSha)
  $m61=ContainsAscii $boot 'SAOMDP44861MenuShopProbe';$tag61=ContainsAscii $boot 'SAOMD_MENU_P44861';$m59=ContainsAscii $boot 'SAOMDP44859PhotonClientLifecycleTrace';$m58=ContainsAscii $boot 'SAOMDP44858PhotonPreRoomStateTrace';$m55=ContainsAscii $boot 'multi-p44855-scene-gate-tag-20-forced-allowed-original-'
  $candidateReport=$null;$possible=@((Join-Path $PSScriptRoot 'prepared\p44861\P4.48.61-CANDIDATE.json'),(Join-Path (Split-Path $PSScriptRoot -Parent) 'SAOMD-P4.48.61-Menu-Shop-ReadOnly-Probe\prepared\p44861\P4.48.61-CANDIDATE.json'));foreach($p in $possible){if(Test-Path -LiteralPath $p -PathType Leaf){$candidateReport=$p;break}}
  $candidateExpectedBoot=$null;$bootMatchesCandidate=$null;if($candidateReport){$m=Get-Content $candidateReport -Raw|ConvertFrom-Json;$candidateExpectedBoot=[string]$m.candidateBootSha256;if(-not [string]::IsNullOrWhiteSpace($candidateExpectedBoot)){$bootMatchesCandidate=($bootSha-ceq $candidateExpectedBoot)}}
  $report=[ordered]@{milestone='P4.48.61.1-installed-boot-check';readOnly=$true;serial=$Serial;package=$Package;versionCode=555;installedArm64Sha256=$armSha;installedBootSha256=$bootSha;installedBootBytes=$boot.Length;libcocosSha256=$libSha;signerSha256=$cert;p44861ProbeMarkerPresent=$m61;p44861LogTagMarkerPresent=$tag61;p44859MarkerPresent=$m59;p44858MarkerPresent=$m58;p44855MarkerPresent=$m55;candidateReportFound=($null-ne $candidateReport);candidateExpectedBootSha256=$candidateExpectedBoot;installedBootMatchesPreparedCandidate=$bootMatchesCandidate}
  $out=Join-Path $PSScriptRoot ('P4.48.61.1-INSTALLED-BOOT-CHECK-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.json');$report|ConvertTo-Json -Depth 6|Set-Content $out -Encoding UTF8
  Write-Host ('INSTALLED_ARM64_SHA256: '+$armSha);Write-Host ('INSTALLED_BOOT_SHA256:  '+$bootSha);Write-Host ('P44861_PROBE_MARKER:     '+$m61);Write-Host ('P44861_LOG_TAG_MARKER:   '+$tag61);Write-Host ('P44859_MARKER:           '+$m59);Write-Host ('P44858_MARKER:           '+$m58);Write-Host ('P44855_MARKER:           '+$m55);Write-Host ('CANDIDATE_REPORT_FOUND:  '+($null-ne $candidateReport));Write-Host ('BOOT_MATCHES_CANDIDATE:  '+$bootMatchesCandidate);Write-Host ('PASS: READ ONLY. Report: '+$out)
 }finally{$z.Dispose()}
}finally{Remove-Item $tmp -Force -ErrorAction SilentlyContinue}
