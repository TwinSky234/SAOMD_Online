[CmdletBinding()]
param(
  [string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe',
  [string]$Serial='127.0.0.1:5595',
  [string[]]$Archives
)

$ErrorActionPreference='Stop'
$Package='com.bandainamcoent.saomdeu'
$TargetDir='/sdcard/Android/data/com.bandainamcoent.saomdeu/files/banner-preview'
$Wanted=@(
  [pscustomobject]@{
    Name='20023_scout_top.png'
    Bytes=262294
    Sha256='599b9c622cd6ddd2a31fefdb3038f56148dbb0697d78f78fbe90b2bd0e503543'
  },
  [pscustomobject]@{
    Name='20091_scout_top_s.png'
    Bytes=257556
    Sha256='11712ae288f8035428b3dc5985941377908c0fea2cb6887c7670c54724d11a7b'
  }
)

function Guard([bool]$ok,[string]$message) {
  if(-not $ok) { throw ('STOP: '+$message) }
}
function Sha256([string]$Path) {
  return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

Guard ($Serial -ceq '127.0.0.1:5595') 'Pilot is pinned to BlueStacks 5595.'
Guard (Test-Path -LiteralPath $Adb -PathType Leaf) ('ADB not found: '+$Adb)

$state=(& $Adb -s $Serial get-state 2>$null | Out-String).Trim()
Guard ($LASTEXITCODE -eq 0 -and $state -ceq 'device') 'BlueStacks 5595 is not connected.'

$pid0=(& $Adb -s $Serial shell pidof $Package 2>$null | Out-String).Trim()
Guard ([string]::IsNullOrWhiteSpace($pid0)) 'Completely close SAOMD first. Do NOT Clear Data.'

if(-not $Archives -or $Archives.Count -eq 0) {
  $downloads='C:\Users\chio1\Downloads'
  $auto=@()
  foreach($name in @('Extracted.zip','Extracted2.zip','Extracted3.zip')) {
    $p=Join-Path $downloads $name
    if(Test-Path -LiteralPath $p -PathType Leaf){$auto+=$p}
  }
  if($auto.Count -eq 0) {
    $auto=@(Get-ChildItem -LiteralPath $downloads -File -Filter 'Extracted*.zip' -ErrorAction SilentlyContinue |
      Sort-Object FullName | ForEach-Object {$_.FullName})
  }
  $Archives=$auto
}
Guard ($Archives -and $Archives.Count -gt 0) 'No Extracted*.zip archive found. Pass -Archives with your extracted-art ZIP path(s).'
foreach($a in $Archives){ Guard (Test-Path -LiteralPath $a -PathType Leaf) ('Archive not found: '+$a) }

Add-Type -AssemblyName System.IO.Compression.FileSystem
$temp=Join-Path $env:TEMP ('saomd-p421-art-'+[guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $temp)

try {
  foreach($want in $Wanted) {
    $matches=@()
    foreach($archivePath in $Archives) {
      $zip=[System.IO.Compression.ZipFile]::OpenRead($archivePath)
      try {
        foreach($entry in $zip.Entries) {
          if([System.IO.Path]::GetFileName($entry.FullName) -ceq $want.Name) {
            $matches += [pscustomobject]@{
              Archive=$archivePath
              Entry=$entry.FullName
              Length=[int64]$entry.Length
            }
          }
        }
      } finally {$zip.Dispose()}
    }
    Guard ($matches.Count -eq 1) ($want.Name+': expected exactly one matching archived file, found '+$matches.Count+'.')

    $match=$matches[0]
    Guard ($match.Length -eq $want.Bytes) ($want.Name+': archived size mismatch.')

    $zip=[System.IO.Compression.ZipFile]::OpenRead($match.Archive)
    try {
      $entry=$zip.GetEntry($match.Entry)
      Guard ($null -ne $entry) ($want.Name+': archive entry disappeared.')
      $dest=Join-Path $temp $want.Name
      $input=$entry.Open()
      $output=[System.IO.File]::Create($dest)
      try {$input.CopyTo($output)} finally {$output.Dispose();$input.Dispose()}
    } finally {$zip.Dispose()}

    Guard ((Get-Item -LiteralPath $dest).Length -eq $want.Bytes) ($want.Name+': extracted size mismatch.')
    Guard ((Sha256 $dest) -ceq $want.Sha256) ($want.Name+': SHA256 mismatch; refusing upload.')
    Write-Host ('PASS: exact original verified: '+$want.Name)
  }

  & $Adb -s $Serial shell mkdir -p $TargetDir
  Guard ($LASTEXITCODE -eq 0) 'Failed creating banner-preview directory.'

  foreach($want in $Wanted) {
    $src=Join-Path $temp $want.Name
    & $Adb -s $Serial push $src ($TargetDir+'/'+$want.Name)
    Guard ($LASTEXITCODE -eq 0) ('ADB push failed: '+$want.Name)

    $remoteSize=(& $Adb -s $Serial shell "toybox stat -c %s '$TargetDir/$($want.Name)'" 2>$null | Out-String).Trim()
    Guard ($remoteSize -ceq [string]$want.Bytes) ($want.Name+': remote size mismatch.')

    $remoteHashLine=(& $Adb -s $Serial shell "sha256sum '$TargetDir/$($want.Name)'" 2>$null | Out-String).Trim()
    $remoteHash=($remoteHashLine -split '\s+')[0].ToLowerInvariant()
    Guard ($remoteHash -ceq $want.Sha256) ($want.Name+': remote SHA256 mismatch.')
    Write-Host ('PASS: exact original installed: '+$want.Name)
  }

  Write-Host ''
  Write-Host 'PASS: P4.21 content-art PILOT installed both exact scheduled Scout images.'
  Write-Host 'PASS: ZERO APK/backend/wallet/ownership changes.'
  Write-Host 'Next: launch P4.20 and run the scheduled-menu NO-DRAW test.'
}
finally {
  Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue
}
