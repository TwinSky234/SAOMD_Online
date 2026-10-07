[CmdletBinding()]param([string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe',[string]$Serial='127.0.0.1:5595',[string]$Python='python')
$ErrorActionPreference='Stop';$Package='com.bandainamcoent.saomdeu';$RepoRoot=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Builder=Join-Path $RepoRoot 'tools\build_p438_town_family_arm64.py';$Prepared=Join-Path $RepoRoot 'prepared\p438';$Unsigned=Join-Path $Prepared 'unsigned\p438-arm64.apk';$Candidate=Join-Path $Prepared 'p438-arm64.apk';$Manifest=Join-Path $Prepared 'P4.38-CANDIDATE.json'
$SignerSha='e1299fd6fcf4da527dd53735b56127e8ea922a321128123b9c32d619bba1d835';$SignerUrl='https://github.com/patrickfav/uber-apk-signer/releases/download/v1.3.0/uber-apk-signer-1.3.0.jar'
function G([bool]$x,[string]$m){if(!$x){throw "STOP: $m"}};function Get-Sha256([string]$Path){(Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()}
G(Test-Path $Adb)'ADB missing';G(Test-Path $Builder)'P4.38 builder missing';if(Test-Path $Manifest){throw 'STOP: P4.38 completed candidate already exists; do not mix candidates'}
Remove-Item $Prepared -Recurse -Force -ErrorAction SilentlyContinue
G(((& $Adb -s $Serial get-state 2>$null|Out-String).Trim())-eq'device')'BlueStacks 5595 not connected'
$dump=& $Adb -s $Serial shell dumpsys package $Package|Out-String;G($dump-match'versionCode=555')'Wrong package/version'
$paths=@(& $Adb -s $Serial shell pm path $Package);G($paths.Count-eq 9)'Expected nine installed APK paths'
$arm=($paths|?{$_-match'split_config.arm64_v8a.apk'});G($null-ne$arm)'ARM64 split missing';$arm=$arm.Substring(8)
New-Item -ItemType Directory -Force -Path (Split-Path $Unsigned)|Out-Null;$src=Join-Path $env:TEMP ('p438-source-'+[guid]::NewGuid()+'.apk')
try{
 & $Adb -s $Serial pull $arm $src|Out-Null;G($LASTEXITCODE-eq 0)'Pull ARM64 failed'
 & $Python $Builder --source-arm64 $src --output-unsigned $Unsigned;G($LASTEXITCODE-eq 0)'Build P4.38 failed'
 $tool=Join-Path $RepoRoot '.p426-tools';New-Item -ItemType Directory -Force -Path $tool|Out-Null;$jar=Join-Path $tool 'uber-apk-signer-1.3.0.jar'
 if(!(Test-Path $jar)){Invoke-WebRequest -UseBasicParsing $SignerUrl -OutFile $jar};G((Get-Sha256 $jar)-eq$SignerSha)'Signer jar SHA mismatch'
 $out=Join-Path $Prepared 'signed';Remove-Item $out -Recurse -Force -ErrorAction SilentlyContinue;New-Item -ItemType Directory -Force -Path $out|Out-Null
 $p=Start-Process -FilePath 'java' -ArgumentList @('-jar',$jar,'--apks',(Split-Path $Unsigned),'--out',$out,'--allowResign') -Wait -PassThru -NoNewWindow;G($p.ExitCode-eq 0)'Signing failed'
 $signed=@(Get-ChildItem $out -Filter '*.apk' -Recurse);G($signed.Count-eq 1)'Expected one signed APK';Copy-Item $signed[0].FullName $Candidate
 & $Python $Builder --source-arm64 $src --verify-candidate $Candidate --report (Join-Path $Prepared 'P4.38-VERIFY.json');G($LASTEXITCODE-eq 0)'Signed verification failed'
 $vr=Get-Content (Join-Path $Prepared 'P4.38-VERIFY.json') -Raw|ConvertFrom-Json
 [ordered]@{scope='SAOMD-P4.38-read-only-town-family';build=555;targetSerial=$Serial;sourceArm64Sha256=(Get-Sha256 $src);candidateSha256=(Get-Sha256 $Candidate);sourceBootSha256=$vr.sourceBootSha256;patchedBootSha256=$vr.patchedBootSha256;probeSha256=$vr.probeSha256;readOnly=$true;changedInstalledMembers=@('split_config.arm64_v8a');baseChanged=$false;libcocosChanged=$false}|ConvertTo-Json -Depth 5|Set-Content $Manifest -Encoding UTF8
 Write-Host 'PASS: exact installed P4.37 ARM64 lineage accepted.';Write-Host 'PASS: P4.38 appends READ-ONLY Town-family probe only.';Write-Host 'PASS: BASE and P4.33 libcocos are unchanged.';Write-Host ('PASS: signed ARM64 SHA256 '+(Get-Sha256 $Candidate));Write-Host 'PASS: ZERO installation/game-state changes during preparation.';Write-Host 'NEXT: Install-SAOMD-P4.38-Town-Family.ps1 -ReviewOnly'
}finally{Remove-Item $src -Force -ErrorAction SilentlyContinue}
