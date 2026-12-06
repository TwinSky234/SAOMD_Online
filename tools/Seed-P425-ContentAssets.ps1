[CmdletBinding()]
param(
  [string[]]$Archives,
  [string]$ContentBase='https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-content'
)

$ErrorActionPreference='Stop'

function Stop-P425([string]$Message) {
  throw ('STOP: ' + $Message)
}

if(-not $Archives -or $Archives.Count -eq 0) {
  $downloads=Join-Path $env:USERPROFILE 'Downloads'
  $Archives=@(
    Get-ChildItem -LiteralPath $downloads -Filter 'Extracted*.zip' -File -Recurse -ErrorAction SilentlyContinue |
    Sort-Object Length -Descending |
    Select-Object -ExpandProperty FullName
  )
}

if(-not $Archives -or $Archives.Count -eq 0) {
  Stop-P425 'No Extracted*.zip archive found. Re-run with -Archives "C:\path\to\Extracted.zip".'
}

foreach($archive in $Archives) {
  if(-not (Test-Path -LiteralPath $archive -PathType Leaf)) {
    Stop-P425 ('Archive not found: ' + $archive)
  }
}

Add-Type -AssemblyName System.IO.Compression.FileSystem

$targets=@(
  [pscustomobject]@{
    Name='20023_scout_top.png'
    Path='banner-preview/20023_scout_top.png'
    Bytes=262294
    Sha256='599b9c622cd6ddd2a31fefdb3038f56148dbb0697d78f78fbe90b2bd0e503543'
  },
  [pscustomobject]@{
    Name='20091_scout_top_s.png'
    Path='banner-preview/20091_scout_top_s.png'
    Bytes=257556
    Sha256='11712ae288f8035428b3dc5985941377908c0fea2cb6887c7670c54724d11a7b'
  }
)

$tempRoot=Join-Path $env:TEMP ('saomd-p425-content-seed-' + [guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $tempRoot)

try {
  foreach($target in $targets) {
    $verified=$null

    foreach($archive in $Archives) {
      Write-Host ('Scanning ' + $archive + ' for ' + $target.Name + ' ...')
      $zip=[System.IO.Compression.ZipFile]::OpenRead($archive)
      try {
        foreach($entry in $zip.Entries) {
          if([System.IO.Path]::GetFileName($entry.FullName) -cne $target.Name) {
            continue
          }

          $candidate=Join-Path $tempRoot $target.Name
          if(Test-Path -LiteralPath $candidate) {
            Remove-Item -LiteralPath $candidate -Force
          }
          [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry,$candidate,$true)

          $size=(Get-Item -LiteralPath $candidate).Length
          $hash=(Get-FileHash -LiteralPath $candidate -Algorithm SHA256).Hash.ToLowerInvariant()

          if($size -eq $target.Bytes -and $hash -ceq $target.Sha256) {
            $verified=$candidate
            Write-Host ('PASS: exact original verified: ' + $target.Name)
            break
          }

          Write-Warning ('Found ' + $target.Name + ' but exact bytes/hash did not match; ignoring it.')
          Remove-Item -LiteralPath $candidate -Force -ErrorAction SilentlyContinue
        }
      }
      finally {
        $zip.Dispose()
      }

      if($verified) { break }
    }

    if(-not $verified) {
      Stop-P425 ('Exact original ' + $target.Name + ' was not found.')
    }

    $headers=@{'X-SAOMD-Content-Path'=$target.Path}
    $uri=$ContentBase.TrimEnd('/') + '/seed'
    Write-Host ('Uploading verified asset to SAOMD content service: ' + $target.Path)

    $reply=Invoke-RestMethod -Method Post -Uri $uri -Headers $headers -ContentType 'application/octet-stream' -InFile $verified

    if(-not $reply.ok -or $reply.path -cne $target.Path -or $reply.sha256 -cne $target.Sha256 -or [int64]$reply.size_bytes -ne [int64]$target.Bytes) {
      Stop-P425 ('Content service did not confirm exact asset: ' + $target.Name)
    }

    Write-Host ('PASS: backend accepted exact asset: ' + $target.Name)
  }

  $manifest=Invoke-RestMethod -Method Get -Uri ($ContentBase.TrimEnd('/') + '/manifest')
  if($manifest.scope -cne 'saomd-content-manifest-v1') {
    Stop-P425 'Unexpected content manifest scope.'
  }

  foreach($target in $targets) {
    $row=@($manifest.assets | Where-Object {$_.path -ceq $target.Path}) | Select-Object -First 1
    if(-not $row -or -not $row.ready -or $row.sha256 -cne $target.Sha256 -or [int64]$row.size_bytes -ne [int64]$target.Bytes) {
      Stop-P425 ('Manifest does not show exact ready asset: ' + $target.Name)
    }
    Write-Host ('PASS: manifest ready: ' + $target.Path)
  }

  Write-Host ''
  Write-Host 'PASS: P4.25 backend content seed complete.'
  Write-Host 'PASS: BOTH exact original scheduled Scout images are now server-hosted and manifest-ready.'
  Write-Host 'PASS: ZERO APK/wallet/ownership changes.'
}
finally {
  Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
}