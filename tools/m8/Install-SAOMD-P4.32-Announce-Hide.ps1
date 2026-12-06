[CmdletBinding()]
param(
  [switch]$ReviewOnly,
  [switch]$Apply,
  [string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe',
  [string]$Serial='127.0.0.1:5595',
  [string]$Python='python'
)

$ErrorActionPreference='Stop'
$Package='com.bandainamcoent.saomdeu'
$Cert='1e08a903aef9c3a721510b64ec764d01d3d094eb954161b62544ea8f187b5953'
$ExpectedBaseSha='a6037d61e5b3312c6426f975aaaa57ea5795a23a2d9053fcb4d406964c05cea3'
$ExpectedP431Lib='32b6fd3f2251ff89b550bf33fea797a224a2200a5809e7f27f7b3ae7ca52a47f'
$ExpectedP420Boot='f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69'
$RepoRoot=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Builder=Join-Path $RepoRoot 'tools\build_p432_announce_hide_static.py'
$Prepared=Join-Path $RepoRoot 'prepared\p432'
$Manifest=Join-Path $Prepared 'P4.32-CANDIDATE.json'
$Candidate=Join-Path $Prepared 'p432-announce-hide-arm64.apk'
$Marker=Join-Path $Prepared 'P4.32-INSTALL-ATTEMPTED.txt'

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
function RunNative([string]$Exe,[string[]]$NativeArgs,[string]$Label,[string]$Log=''){
  $id=[guid]::NewGuid().ToString('N')
  $stdout=Join-Path $env:TEMP ('p432-install-'+$id+'-o.txt')
  $stderr=Join-Path $env:TEMP ('p432-install-'+$id+'-e.txt')
  try{
    $p=Start-Process -FilePath $Exe -ArgumentList $NativeArgs -Wait -PassThru -NoNewWindow -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $o=Get-Content -LiteralPath $stdout -Raw -ErrorAction SilentlyContinue
    $e=Get-Content -LiteralPath $stderr -Raw -ErrorAction SilentlyContinue
    $combined=((@($o,$e)|Where-Object{$_}) -join [Environment]::NewLine).Trim()
    if($Log -and $combined){
      try{
        $bytes=[Text.Encoding]::UTF8.GetBytes($combined+[Environment]::NewLine)
        $fs=[IO.File]::Open($Log,[IO.FileMode]::Append,[IO.FileAccess]::Write,[IO.FileShare]::ReadWrite)
        try{$fs.Write($bytes,0,$bytes.Length);$fs.Flush()}finally{$fs.Dispose()}
      }catch{Write-Warning ('Non-fatal installer report append failure: '+$_.Exception.Message)}
    }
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
function PullToTemp([string]$Remote,[string]$Label){
  $tmp=Join-Path $env:TEMP ('p432-'+$Label+'-'+[guid]::NewGuid().ToString('N')+'.apk')
  [void](RunNative $Adb @('-s',$Serial,'pull',$Remote,$tmp) ('Pull '+$Label))
  return $tmp
}
function VerifyCurrentSource(){
  $paths=@(DevicePaths)
  $base=@($paths|Where-Object{$_ -cmatch '/base\.apk$'})
  $arm=@($paths|Where-Object{$_ -cmatch '/split_config\.arm64_v8a\.apk$'})
  Guard ($base.Count -eq 1 -and $arm.Count -eq 1) 'BASE/ARM64 path ambiguous'
  $baseTmp=$null;$armTmp=$null
  try{
    $baseTmp=PullToTemp $base[0] 'BASE'
    $armTmp=PullToTemp $arm[0] 'ARM64'
    Guard ((Sha $baseTmp) -ceq $ExpectedBaseSha) 'Installed BASE is not exact P4.26'
    Guard ((Signer $baseTmp) -ceq $Cert) 'BASE signer mismatch'
    Guard ((Signer $armTmp) -ceq $Cert) 'ARM64 signer mismatch'
    Guard ((Sha $armTmp) -ceq [string]$M.sourceArm64Sha256) 'Installed ARM64 is no longer exact reviewed P4.31 predecessor'
    Guard ((ZipEntrySha $armTmp 'lib/arm64-v8a/libcocos2dcpp.so') -ceq $ExpectedP431Lib) 'Installed libcocos is not exact P4.31'
    Guard ((ZipEntrySha $armTmp 'lib/arm64-v8a/libsaomd_boot.js.so') -ceq $ExpectedP420Boot) 'Installed boot is not exact P4.20'
    return [pscustomobject]@{Paths=$paths;SourceArm=$armTmp}
  }catch{
    if($baseTmp){Remove-Item -LiteralPath $baseTmp -Force -ErrorAction SilentlyContinue}
    if($armTmp){Remove-Item -LiteralPath $armTmp -Force -ErrorAction SilentlyContinue}
    throw
  }finally{
    if($baseTmp){Remove-Item -LiteralPath $baseTmp -Force -ErrorAction SilentlyContinue}
  }
}

Guard ([bool]($ReviewOnly -xor $Apply)) 'Specify exactly -ReviewOnly OR -Apply'
Guard ($Serial -ceq '127.0.0.1:5595') 'P4.32 installer is pinned to 5595'
foreach($cmd in @('keytool',$Python)){Guard ($null -ne (Get-Command $cmd -ErrorAction SilentlyContinue)) ('Missing command: '+$cmd)}
Guard (Test-Path -LiteralPath $Manifest -PathType Leaf) 'Run Prepare-SAOMD-P4.32-Announce-Hide.ps1 first'
Guard (Test-Path -LiteralPath $Candidate -PathType Leaf) 'Prepared P4.32 candidate missing'
Guard (Test-Path -LiteralPath $Builder -PathType Leaf) 'P4.32 builder missing'

$M=Get-Content -LiteralPath $Manifest -Raw|ConvertFrom-Json
Guard ($M.scope -ceq 'SAOMD-P4.32-static-Announce-hide-ARM64-only') 'P4.32 manifest scope mismatch'
Guard ([int]$M.build -eq 555 -and $M.targetSerial -ceq $Serial -and $M.certificateSha256 -ceq $Cert) 'P4.32 target/build/cert mismatch'
Guard ([int]$M.changedLibcocosBytes -eq 4 -and
       $M.missionVisibilityPreserved -eq $true -and
       $M.missionClickRoutingChanged -eq $false -and
       $M.shopChanged -eq $false -and
       $M.announceHidden -eq $true -and
       $M.townPromoChanged -eq $false -and
       $M.scoutChanged -eq $false -and
       $M.backendWalletOwnershipChanged -eq $false -and
       $M.gameSaveChanged -eq $false) 'P4.32 safety manifest mismatch'
Guard ($M.sourceLibcocosSha256 -ceq $ExpectedP431Lib -and $M.p420BootSha256 -ceq $ExpectedP420Boot) 'P4.32 source/boot hashes mismatch'
Guard ($M.announceOldBytes -ceq 'e1030032' -and $M.announceNewBytes -ceq 'e1031f2a') 'P4.32 Announce instruction manifest mismatch'
Guard ($M.missionBytesPreserved -ceq '1f2003d5') 'P4.31 Mission instruction preservation mismatch'
Guard ([string]$M.patchedLibcocosSha256 -match '^[0-9a-f]{64}$') 'P4.32 patched libcocos hash malformed'
Guard ((Sha $Candidate) -ceq [string]$M.arm64CandidateSha256) 'Prepared P4.32 candidate changed'
Guard ((Signer $Candidate) -ceq $Cert) 'Prepared P4.32 candidate signer mismatch'
Guard ((ZipEntrySha $Candidate 'lib/arm64-v8a/libcocos2dcpp.so') -ceq [string]$M.patchedLibcocosSha256) 'Prepared libcocos hash mismatch'
Guard ((ZipEntrySha $Candidate 'lib/arm64-v8a/libsaomd_boot.js.so') -ceq $ExpectedP420Boot) 'P4.20 boot agent changed'
if($Apply){Guard (-not (Test-Path -LiteralPath $Marker)) 'P4.32 install-attempt marker exists; do not retry blindly'}

$state=VerifyCurrentSource
try{
  [void](RunNative $Python @($Builder,'--source-arm64',$state.SourceArm,'--verify-candidate',$Candidate,
    '--expected-patched-lib-sha',[string]$M.patchedLibcocosSha256) 'Verify exact P4.32 candidate against installed P4.31 source')
}finally{
  Remove-Item -LiteralPath $state.SourceArm -Force -ErrorAction SilentlyContinue
}
Write-Host 'PASS: exact installed P4.31 source + exact P4.26 BASE + signed P4.32 Announce-hide candidate verified.'
Write-Host 'PASS: candidate changes exactly 4 libcocos bytes; Mission stays visible; Shop/promo/Scout/click routing unchanged.'
if($ReviewOnly){
  Write-Host 'PASS: REVIEW ONLY. ZERO installation/backend/wallet/ownership/save changes.'
  exit 0
}

$gamePid=(& $Adb -s $Serial shell pidof $Package 2>$null|Out-String).Trim()
Guard ([string]::IsNullOrWhiteSpace($gamePid)) 'Completely close SAOMD before installation'
$phrase='INSTALL SAOMD P4.32 STATIC ANNOUNCE HIDE ARM64 ON 5595'
$approval=Read-Host ('Type EXACTLY ['+$phrase+']')
Guard ($approval -ceq $phrase) 'Authorization not given'

$fresh=VerifyCurrentSource
try{
  $priorPaths=@($fresh.Paths)
}finally{
  Remove-Item -LiteralPath $fresh.SourceArm -Force -ErrorAction SilentlyContinue
}
$priorNames=@($priorPaths|ForEach-Object{($_ -split '/')[-1]}|Sort-Object)

$reports=Join-Path $RepoRoot 'reports'
if(-not (Test-Path -LiteralPath $reports -PathType Container)){[void](New-Item -ItemType Directory -Force -Path $reports)}
$log=Join-Path $reports ('P4.32-install-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.log')
$remote='/data/local/tmp/saomd-p432-arm64.apk'
$session=$null;$committed=$false
try{
  [void](RunNative $Adb @('-s',$Serial,'push',$Candidate,$remote) 'ARM64 push' $log)
  Write-Host 'PASS: P4.32 ARM64 staged to device temporary storage.'
  $size=(Get-Item -LiteralPath $Candidate).Length
  'ONE P4.32 PackageManager install attempt started. KEEP THIS FILE.'|Set-Content -LiteralPath $Marker -Encoding ASCII
  $created=RunNative $Adb @('-s',$Serial,'shell','pm','install-create','-r','-t','-p',$Package,'-S',[string]$size) 'install-create' $log
  $hit=[regex]::Match($created,'\[(\d+)\]')
  Guard ($hit.Success -and $created -match 'Success') ('Unexpected install-create response: '+$created)
  $session=$hit.Groups[1].Value
  Write-Host ('Created PackageManager inherit session '+$session)
  $write=RunNative $Adb @('-s',$Serial,'shell','pm','install-write','-S',[string]$size,$session,'split_config.arm64_v8a',$remote) 'install-write' $log
  Guard ($write -match 'Success') ('Unexpected install-write response: '+$write)
  Write-Host 'PASS: P4.32 ARM64 written to inherited session.'
  $commit=RunNative $Adb @('-s',$Serial,'shell','pm','install-commit',$session) 'install-commit' $log
  Guard ($commit -match 'Success') ('Unexpected install-commit response: '+$commit)
  $committed=$true

  $after=@(DevicePaths)
  $afterNames=@($after|ForEach-Object{($_ -split '/')[-1]}|Sort-Object)
  Guard (($priorNames -join '|') -ceq ($afterNames -join '|')) 'Installed split names changed unexpectedly'
  $baseRemote=@($after|Where-Object{$_ -cmatch '/base\.apk$'})
  $armRemote=@($after|Where-Object{$_ -cmatch '/split_config\.arm64_v8a\.apk$'})
  Guard ($baseRemote.Count -eq 1 -and $armRemote.Count -eq 1) 'Post-install BASE/ARM64 path ambiguous'
  $baseTmp=$null;$armTmp=$null
  try{
    $baseTmp=PullToTemp $baseRemote[0] 'post-BASE'
    $armTmp=PullToTemp $armRemote[0] 'post-ARM64'
    Guard ((Sha $baseTmp) -ceq $ExpectedBaseSha) 'P4.26 BASE changed after P4.32 install'
    Guard ((Sha $armTmp) -ceq [string]$M.arm64CandidateSha256) 'Installed ARM64 is not exact P4.32 candidate'
    Guard ((Signer $armTmp) -ceq $Cert) 'Installed P4.32 signer mismatch'
    Guard ((ZipEntrySha $armTmp 'lib/arm64-v8a/libcocos2dcpp.so') -ceq [string]$M.patchedLibcocosSha256) 'Installed P4.32 libcocos mismatch'
    Guard ((ZipEntrySha $armTmp 'lib/arm64-v8a/libsaomd_boot.js.so') -ceq $ExpectedP420Boot) 'Installed P4.20 boot changed'
  }finally{
    Remove-Item -LiteralPath $baseTmp,$armTmp -Force -ErrorAction SilentlyContinue
  }

  Write-Host 'PASS: exact P4.32 static Announce-hide ARM64 installed through ONE inherited PackageManager session.'
  Write-Host 'PASS: P4.26 BASE unchanged; nine split names and signing certificate preserved.'
  Write-Host 'DO NOT rerun -Apply.'
  Write-Host 'NEXT: launch SAOMD normally. Verify Mission visible + Announce hidden + Town stable. Do NOT tap Mission yet.'
}catch{
  if($session -and -not $committed){
    Write-Warning ('PackageManager session '+$session+' MAY exist. DO NOT retry blindly. Preserve '+$log)
  }
  throw
}finally{
  try{[void](RunNative $Adb @('-s',$Serial,'shell','rm','-f',$remote) 'temp cleanup' $log)}catch{}
}
