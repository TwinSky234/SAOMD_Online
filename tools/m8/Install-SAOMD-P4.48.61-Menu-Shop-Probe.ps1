[CmdletBinding()]
param([switch]$Apply,[string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe')
$ErrorActionPreference='Stop'
$Serial='127.0.0.1:5595';$Package='com.bandainamcoent.saomdeu';$ExpectedCert='1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953'
function Guard([bool]$Ok,[string]$Message){if(-not $Ok){throw ('STOP: '+$Message)}}
function Sha([string]$Path){Guard(Test-Path -LiteralPath $Path -PathType Leaf)('Missing '+$Path);(Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()}
function Signer([string]$Path){$o=(& keytool -printcert -jarfile $Path 2>&1|Out-String);Guard($LASTEXITCODE-eq 0)('Cannot inspect '+$Path);$m=[regex]::Matches($o,'(?m)^\s*SHA256:\s*([0-9a-fA-F:]{64,95})\s*$');Guard($m.Count-eq 1)'Certificate ambiguous';$m[0].Groups[1].Value.Replace(':','').ToLowerInvariant()}
Guard($Apply)'Installer does nothing without -Apply'
$P=Join-Path $PSScriptRoot 'prepared\p44861';$Source=Join-Path $P 'source-p44860-arm64.apk';$Candidate=Join-Path $P 'P4.48.61-MENU-SHOP-READONLY-PROBE-arm64.apk';$Report=Join-Path $P 'P4.48.61-CANDIDATE.json';$Marker=Join-Path $P 'P4.48.61-INSTALL-ATTEMPTED.txt'
Guard(Test-Path $Report)'Run Prepare first';$m=Get-Content $Report -Raw|ConvertFrom-Json
Guard($m.status -ceq 'SIGNED_PREPARED')'Candidate not signed/prepared';Guard((Sha $Candidate)-ceq $m.signedCandidateSha256)'Candidate changed';Guard((Signer $Candidate)-ceq $ExpectedCert)'Candidate signer mismatch';Guard(-not(Test-Path $Marker))'Install already attempted from this kit; do not retry blindly'
Guard(Test-Path -LiteralPath $Adb -PathType Leaf)('ADB missing '+$Adb);$state=(& $Adb -s $Serial get-state 2>&1|Out-String).Trim();Guard($LASTEXITCODE-eq 0-and $state-ceq 'device')'5595 unavailable'
$dump=(& $Adb -s $Serial shell dumpsys package $Package 2>&1|Out-String);Guard($LASTEXITCODE-eq 0-and $dump-match '\bversionCode=555\b')'Wrong package/version'
$gamePid=(& $Adb -s $Serial shell pidof $Package 2>$null|Out-String).Trim();Guard([string]::IsNullOrWhiteSpace($gamePid))'Completely close SAOMD manually first; installer will not force-stop it'
$paths=@(& $Adb -s $Serial shell pm path $Package 2>&1|ForEach-Object{([string]$_).Trim()});$arm=@($paths|Where-Object{$_ -cmatch '^package:(/.*/split_config\.arm64_v8a\.apk)$'}|ForEach-Object{$matches[1]});Guard($arm.Count-eq 1)'Installed ARM64 path ambiguous'
$tmp=Join-Path $env:TEMP ('p44861-install-'+[guid]::NewGuid().ToString('N')+'.apk')
try{
 & $Adb -s $Serial pull $arm[0] $tmp|Out-Null;Guard($LASTEXITCODE-eq 0)'Installed ARM64 pull failed';Guard((Sha $tmp)-ceq $m.sourceArm64Sha256)'Installed ARM64 no longer matches captured P4.48.60 baseline; rerun Prepare'
 $phrase='INSTALL SAOMD P4.48.61 MENU SHOP READONLY PROBE ON 5595';$typed=Read-Host('Type EXACTLY ['+$phrase+']');Guard($typed-ceq $phrase)'Authorization phrase did not match'
 'ONE P4.48.61 ARM64 install attempt started. DO NOT RETRY BLINDLY.'|Set-Content $Marker -Encoding ASCII
 $stdout=Join-Path $env:TEMP ('p44861-stdout-'+[guid]::NewGuid().ToString('N')+'.txt');$stderr=Join-Path $env:TEMP ('p44861-stderr-'+[guid]::NewGuid().ToString('N')+'.txt')
 try{
  $args='-s "'+$Serial+'" install-multiple -r -p "'+$Package+'" "'+$Candidate+'"'
  $proc=Start-Process -FilePath $Adb -ArgumentList $args -Wait -PassThru -NoNewWindow -RedirectStandardOutput $stdout -RedirectStandardError $stderr
  $t=(Get-Content $stdout -Raw -ErrorAction SilentlyContinue)+"`n"+(Get-Content $stderr -Raw -ErrorAction SilentlyContinue)
  Guard($proc.ExitCode-eq 0-and $t-match '(?m)^\s*Success\s*$'-and $t-notmatch '(?i)Failure\s*\[')('PackageManager did not uniquely report Success: '+$t)
 }finally{Remove-Item $stdout,$stderr -Force -ErrorAction SilentlyContinue}
 Write-Host 'PASS: P4.48.61 inherited ARM64-only READ-ONLY probe installed on 5595.'
 Write-Host 'Launch SAOMD manually. Enter Town, open MENU once, leave it open 5-10 seconds, close it, open MENU once more, then collect. Do NOT tap grey buttons yet.'
}finally{Remove-Item $tmp -Force -ErrorAction SilentlyContinue}
