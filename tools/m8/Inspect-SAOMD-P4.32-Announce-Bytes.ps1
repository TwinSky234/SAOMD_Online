[CmdletBinding()]
param(
  [string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe',
  [string]$Serial='127.0.0.1:5595'
)

$ErrorActionPreference='Stop'
$Package='com.bandainamcoent.saomdeu'
$ExpectedP431Lib='32b6fd3f2251ff89b550bf33fea797a224a2200a5809e7f27f7b3ae7ca52a47f'
$ExpectedP420Boot='f3117b3a4fc4708dbeb43fca2572b72d3f53111d0bbe01936b618b471a157a69'
$Entry='lib/arm64-v8a/libcocos2dcpp.so'
$Boot='lib/arm64-v8a/libsaomd_boot.js.so'
$Start=0xFD5100
$Length=0x40

function Guard([bool]$Ok,[string]$Message){if(-not $Ok){throw ('STOP: '+$Message)}}
function HashBytes([byte[]]$Bytes){
  $h=[Security.Cryptography.SHA256]::Create()
  try{return ([BitConverter]::ToString($h.ComputeHash($Bytes))).Replace('-','').ToLowerInvariant()}
  finally{$h.Dispose()}
}

Guard (Test-Path -LiteralPath $Adb -PathType Leaf) ('ADB missing: '+$Adb)
$state=(& $Adb -s $Serial get-state 2>$null|Out-String).Trim()
Guard ($LASTEXITCODE -eq 0 -and $state -ceq 'device') 'BlueStacks 5595 is not connected'

$rows=@(& $Adb -s $Serial shell pm path $Package 2>$null)
Guard ($LASTEXITCODE -eq 0) 'pm path failed'
$arm=@()
foreach($row in $rows){
  $v=([string]$row).Trim()
  if($v -cmatch '^package:(/.*/split_config\.arm64_v8a\.apk)$'){$arm+=$matches[1]}
}
Guard ($arm.Count -eq 1) 'Installed ARM64 path ambiguous'

$tmp=Join-Path $env:TEMP ('saomd-p432-inspect-'+[guid]::NewGuid().ToString('N')+'.apk')
try{
  & $Adb -s $Serial pull $arm[0] $tmp | Out-Null
  Guard ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $tmp -PathType Leaf)) 'Failed to pull installed ARM64'

  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $zip=[IO.Compression.ZipFile]::OpenRead($tmp)
  try{
    $libEntry=$zip.GetEntry($Entry)
    $bootEntry=$zip.GetEntry($Boot)
    Guard ($null -ne $libEntry -and $null -ne $bootEntry) 'Required ARM64 ZIP entries missing'

    $ms=New-Object IO.MemoryStream
    $s=$libEntry.Open()
    try{$s.CopyTo($ms)}finally{$s.Dispose()}
    [byte[]]$lib=$ms.ToArray()
    $ms.Dispose()

    $bms=New-Object IO.MemoryStream
    $bs=$bootEntry.Open()
    try{$bs.CopyTo($bms)}finally{$bs.Dispose()}
    [byte[]]$boot=$bms.ToArray()
    $bms.Dispose()

    $libSha=HashBytes $lib
    $bootSha=HashBytes $boot
    Guard ($libSha -ceq $ExpectedP431Lib) ('Installed libcocos is not exact P4.31: '+$libSha)
    Guard ($bootSha -ceq $ExpectedP420Boot) ('Installed boot is not exact P4.20: '+$bootSha)
    Guard ($lib.Length -ge ($Start+$Length)) 'libcocos shorter than expected'

    Write-Host ('PASS: exact installed P4.31 libcocos SHA256 '+$libSha)
    Write-Host ('PASS: exact P4.20 boot SHA256 '+$bootSha)
    Write-Host ''
    Write-Host 'Exact raw file bytes around Announce visibility call:'
    for($off=$Start;$off -lt ($Start+$Length);$off+=4){
      $bytes=$lib[$off..($off+3)]
      $hex=($bytes|ForEach-Object{$_.ToString('x2')}) -join ' '
      $word=[BitConverter]::ToUInt32($bytes,0)
      Write-Host ('0x{0:X8}: {1}    word=0x{2:X8}' -f $off,$hex,$word)
    }
    Write-Host ''
    Write-Host 'READ ONLY: no APK install, no app-data/backend/wallet/save changes.'
  }finally{$zip.Dispose()}
}finally{
  Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
}
