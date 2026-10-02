[CmdletBinding()]
param(
  [Parameter(Mandatory=$true)]
  [string]$Token,

  [string]$Extracted2='',
  [string]$Extracted3='',

  [string]$ApiBase='https://dwttylsjxqgpukszxayf.supabase.co/functions/v1'
)

$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12

$RepoRoot=Split-Path -Parent $PSScriptRoot
$IndexPath=Join-Path $RepoRoot 'catalog\extracted_art_index.json'
$Reports=Join-Path $RepoRoot 'reports'
if(-not (Test-Path -LiteralPath $Reports -PathType Container)){
  [void](New-Item -ItemType Directory -Force -Path $Reports)
}
$Stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$ReportPath=Join-Path $Reports ('Scout-Art-BulkSeed-'+$Stamp+'.json')

function Guard([bool]$Ok,[string]$Message){
  if(-not $Ok){ throw ('STOP: '+$Message) }
}

function Resolve-Archive(
  [string]$Explicit,
  [string[]]$Candidates,
  [string]$Label
){
  if($Explicit){
    $p=(Resolve-Path -LiteralPath $Explicit -ErrorAction Stop).Path
    Guard (Test-Path -LiteralPath $p -PathType Leaf) ($Label+' archive is not a file: '+$p)
    return $p
  }

  $roots=@(
    $RepoRoot,
    (Split-Path -Parent $RepoRoot),
    (Join-Path $env:USERPROFILE 'Downloads'),
    (Join-Path $env:USERPROFILE 'Desktop'),
    (Join-Path $env:USERPROFILE 'OneDrive\Desktop'),
    (Join-Path $env:USERPROFILE 'OneDrive\Documents')
  ) | Where-Object { $_ -and (Test-Path -LiteralPath $_ -PathType Container) } | Select-Object -Unique

  foreach($root in $roots){
    foreach($name in $Candidates){
      $p=Join-Path $root $name
      if(Test-Path -LiteralPath $p -PathType Leaf){ return (Resolve-Path -LiteralPath $p).Path }
    }
  }

  foreach($root in @(
    (Join-Path $env:USERPROFILE 'Downloads'),
    (Join-Path $env:USERPROFILE 'Desktop'),
    (Join-Path $env:USERPROFILE 'OneDrive\Desktop')
  )){
    if(-not (Test-Path -LiteralPath $root -PathType Container)){ continue }
    foreach($name in $Candidates){
      $hit=Get-ChildItem -LiteralPath $root -Recurse -File -Filter $name -ErrorAction SilentlyContinue |
        Select-Object -First 1
      if($hit){ return $hit.FullName }
    }
  }

  throw ('STOP: Could not find '+$Label+'. Pass -'+$Label+' with the full ZIP path.')
}

Add-Type -AssemblyName System.IO.Compression.FileSystem
Add-Type -AssemblyName System.Net.Http

Guard (Test-Path -LiteralPath $IndexPath -PathType Leaf) 'catalog/extracted_art_index.json missing; git pull first'
Guard ($Token.Length -ge 32) 'Import token is too short'

$Extracted2=Resolve-Archive $Extracted2 @(
  'Extracted2(001 ownards).zip',
  '01-Extracted2-001-ownards-.zip',
  'Extracted2-001-ownards-.zip'
) 'Extracted2'

$Extracted3=Resolve-Archive $Extracted3 @(
  'Extracted3(051 ownards).zip',
  '02-Extracted3-051-ownards-.zip',
  'Extracted3-051-ownards-.zip'
) 'Extracted3'

Write-Host ''
Write-Host '=== SAOMD SCOUT ART BULK SOURCE SEED ==='
Write-Host ('Extracted2: '+$Extracted2)
Write-Host ('Extracted3: '+$Extracted3)
Write-Host 'Mode: source-library seed only. This does NOT publish all 546 files to the phone.'
Write-Host 'Only artwork referenced by an eligible scheduled banner is promoted into the P4.26 manifest.'
Write-Host ''

$parsedIndex=Get-Content -LiteralPath $IndexPath -Raw | ConvertFrom-Json
$index=@()
foreach($row in @($parsedIndex)){
  if($row.kind -ceq 'scout_top' -and $row.name -cmatch '^[A-Za-z0-9._-]+\.png
$indexByName=@{}
foreach($row in $index){
  Guard (-not $indexByName.ContainsKey([string]$row.name)) ('Duplicate indexed art file: '+$row.name)
  $indexByName[[string]$row.name]=$row
}

$archivePaths=@{
  '01-Extracted2-001-ownards-.zip'=$Extracted2
  '02-Extracted3-051-ownards-.zip'=$Extracted3
}
$zips=@{}
$entryMaps=@{}

foreach($canonical in $archivePaths.Keys){
  $zip=[System.IO.Compression.ZipFile]::OpenRead($archivePaths[$canonical])
  $zips[$canonical]=$zip
  $map=@{}
  foreach($entry in $zip.Entries){
    $key=$entry.FullName.Replace('\','/')
    if($map.ContainsKey($key)){ throw ('STOP: Duplicate ZIP entry: '+$key) }
    $map[$key]=$entry
  }
  $entryMaps[$canonical]=$map
}

$client=[System.Net.Http.HttpClient]::new()
$client.Timeout=[TimeSpan]::FromMinutes(5)
$client.DefaultRequestHeaders.Authorization=
  [System.Net.Http.Headers.AuthenticationHeaderValue]::new('Bearer',$Token)

function Invoke-JsonGet([string]$Relative){
  $r=$client.GetAsync($ApiBase+'/saomd-content-import'+$Relative).GetAwaiter().GetResult()
  $body=$r.Content.ReadAsStringAsync().GetAwaiter().GetResult()
  if(-not $r.IsSuccessStatusCode){
    throw ('STOP: GET '+$Relative+' failed HTTP '+[int]$r.StatusCode+': '+$body)
  }
  return ($body | ConvertFrom-Json)
}

function Invoke-Finish(){
  $content=[System.Net.Http.ByteArrayContent]::new([byte[]]@())
  try{
    $r=$client.PostAsync($ApiBase+'/saomd-content-import/finish',$content).GetAwaiter().GetResult()
    $body=$r.Content.ReadAsStringAsync().GetAwaiter().GetResult()
    if(-not $r.IsSuccessStatusCode){
      throw ('STOP: finish failed HTTP '+[int]$r.StatusCode+': '+$body)
    }
    return ($body | ConvertFrom-Json)
  } finally {
    $content.Dispose()
  }
}

function Read-ExactEntryBytes($Entry,[int64]$ExpectedBytes){
  Guard ([int64]$Entry.Length -eq $ExpectedBytes) (
    'ZIP entry byte length mismatch: '+$Entry.FullName+
    ' expected '+$ExpectedBytes+' got '+$Entry.Length
  )
  $stream=$Entry.Open()
  $ms=[System.IO.MemoryStream]::new()
  try{
    $stream.CopyTo($ms)
    $bytes=$ms.ToArray()
  } finally {
    $stream.Dispose()
    $ms.Dispose()
  }
  Guard ($bytes.Length -eq $ExpectedBytes) ('Read byte count mismatch: '+$Entry.FullName)
  return $bytes
}

function Sha256Bytes([byte[]]$Bytes){
  $h=[System.Security.Cryptography.SHA256]::Create()
  try{
    return ([BitConverter]::ToString($h.ComputeHash($Bytes))).Replace('-','').ToLowerInvariant()
  } finally {
    $h.Dispose()
  }
}

function Guard-Png([byte[]]$Bytes,[string]$Name){
  $sig=[byte[]](0x89,0x50,0x4e,0x47,0x0d,0x0a,0x1a,0x0a)
  Guard ($Bytes.Length -ge 8) ($Name+' is too short to be PNG')
  for($i=0;$i -lt 8;$i++){
    Guard ($Bytes[$i] -eq $sig[$i]) ($Name+' has invalid PNG signature')
  }
}

function Upload-Asset([string]$Name,[byte[]]$Bytes){
  $uri=$ApiBase+'/saomd-content-import/asset?name='+[Uri]::EscapeDataString($Name)
  $content=[System.Net.Http.ByteArrayContent]::new($Bytes)
  $content.Headers.ContentType=[System.Net.Http.Headers.MediaTypeHeaderValue]::new('image/png')
  try{
    $r=$client.PutAsync($uri,$content).GetAwaiter().GetResult()
    $body=$r.Content.ReadAsStringAsync().GetAwaiter().GetResult()
    if(-not $r.IsSuccessStatusCode){
      throw ('STOP: upload '+$Name+' failed HTTP '+[int]$r.StatusCode+': '+$body)
    }
    return ($body | ConvertFrom-Json)
  } finally {
    $content.Dispose()
  }
}

$report=[ordered]@{
  started_at=(Get-Date).ToString('o')
  extracted2=$Extracted2
  extracted3=$Extracted3
  server_indexed=0
  missing_before=0
  uploaded=0
  uploaded_bytes=0
  already_seeded=0
  remaining_after=$null
  finished=$false
  error=$null
}

try{
  $status=Invoke-JsonGet '/status'
  Guard ([int]$status.indexed -eq 546) ('Server catalog expected 546 entries, got '+$status.indexed)

  $missing=Invoke-JsonGet '/missing'
  $targets=@($missing.assets)
  $report.server_indexed=[int]$status.indexed
  $report.missing_before=$targets.Count

  Write-Host ('PASS: server source catalog = '+$status.indexed)
  Write-Host ('Missing source PNGs before this run: '+$targets.Count)
  Write-Host ''

  $n=0
  foreach($asset in $targets){
    $n++
    $name=[string]$asset.art_file
    Guard ($indexByName.ContainsKey($name)) ('Server requested file absent from local index: '+$name)
    $local=$indexByName[$name]

    Guard ([string]$local.sha256 -ceq [string]$asset.sha256) ($name+' SHA differs between local/server index')
    Guard ([int64]$local.bytes -eq [int64]$asset.size_bytes) ($name+' size differs between local/server index')
    Guard ([string]$local.archive -ceq [string]$asset.source_archive) ($name+' archive differs between local/server index')
    Guard ([string]$local.entry -ceq [string]$asset.source_entry) ($name+' ZIP entry differs between local/server index')

    $archive=[string]$asset.source_archive
    Guard ($entryMaps.ContainsKey($archive)) ('Unsupported indexed archive: '+$archive)
    $entryName=([string]$asset.source_entry).Replace('\','/')
    $map=$entryMaps[$archive]
    Guard ($map.ContainsKey($entryName)) ('ZIP entry missing: '+$entryName)

    $bytes=Read-ExactEntryBytes $map[$entryName] ([int64]$asset.size_bytes)
    Guard-Png $bytes $name
    $sha=Sha256Bytes $bytes
    Guard ($sha -ceq [string]$asset.sha256) ('Local ZIP SHA mismatch for '+$name)

    $result=Upload-Asset $name $bytes
    if($result.already_seeded -eq $true){
      $report.already_seeded++
    } else {
      $report.uploaded++
      $report.uploaded_bytes+=$bytes.Length
    }

    if(($n % 25) -eq 0 -or $n -eq $targets.Count){
      Write-Host ('Progress: '+$n+'/'+$targets.Count+
        ' checked; uploaded this run='+$report.uploaded+
        '; bytes='+$report.uploaded_bytes)
    }
  }

  $after=Invoke-JsonGet '/missing'
  $report.remaining_after=[int]$after.count
  Guard ([int]$after.count -eq 0) ('Server still reports '+$after.count+' missing source images; token remains active for resume')

  $finish=Invoke-Finish
  Guard ([int]$finish.remaining -eq 0) 'Finish response still reports missing source images'
  $report.finished=$true
  $report.finished_at=(Get-Date).ToString('o')

  Write-Host ''
  Write-Host 'PASS: all 546 indexed Scout PNG sources are now present in the private source library.'
  Write-Host 'PASS: import session closed; the one-time token is now disabled.'
  Write-Host 'PASS: future eligible schedules auto-promote only their referenced artwork into the P4.26 manifest.'
  Write-Host ('Uploaded this run: '+$report.uploaded+' files / '+$report.uploaded_bytes+' bytes')
  Write-Host ('Saved report: '+$ReportPath)
}
catch{
  $report.error=$_.Exception.Message
  $report.failed_at=(Get-Date).ToString('o')
  Write-Warning 'Bulk seed stopped safely. Successfully seeded files remain valid; rerun with the same token to resume while it is active.'
  throw
}
finally{
  foreach($zip in $zips.Values){
    try{$zip.Dispose()}catch{}
  }
  try{$client.Dispose()}catch{}
  $report | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $ReportPath -Encoding UTF8
}
){
    $index += $row
  }
}
Guard ($index.Count -eq 546) ('Expected exactly 546 indexed Scout PNGs, found '+$index.Count)

$indexByName=@{}
foreach($row in $index){
  Guard (-not $indexByName.ContainsKey([string]$row.name)) ('Duplicate indexed art file: '+$row.name)
  $indexByName[[string]$row.name]=$row
}

$archivePaths=@{
  '01-Extracted2-001-ownards-.zip'=$Extracted2
  '02-Extracted3-051-ownards-.zip'=$Extracted3
}
$zips=@{}
$entryMaps=@{}

foreach($canonical in $archivePaths.Keys){
  $zip=[System.IO.Compression.ZipFile]::OpenRead($archivePaths[$canonical])
  $zips[$canonical]=$zip
  $map=@{}
  foreach($entry in $zip.Entries){
    $key=$entry.FullName.Replace('\','/')
    if($map.ContainsKey($key)){ throw ('STOP: Duplicate ZIP entry: '+$key) }
    $map[$key]=$entry
  }
  $entryMaps[$canonical]=$map
}

$client=[System.Net.Http.HttpClient]::new()
$client.Timeout=[TimeSpan]::FromMinutes(5)
$client.DefaultRequestHeaders.Authorization=
  [System.Net.Http.Headers.AuthenticationHeaderValue]::new('Bearer',$Token)

function Invoke-JsonGet([string]$Relative){
  $r=$client.GetAsync($ApiBase+'/saomd-content-import'+$Relative).GetAwaiter().GetResult()
  $body=$r.Content.ReadAsStringAsync().GetAwaiter().GetResult()
  if(-not $r.IsSuccessStatusCode){
    throw ('STOP: GET '+$Relative+' failed HTTP '+[int]$r.StatusCode+': '+$body)
  }
  return ($body | ConvertFrom-Json)
}

function Invoke-Finish(){
  $content=[System.Net.Http.ByteArrayContent]::new([byte[]]@())
  try{
    $r=$client.PostAsync($ApiBase+'/saomd-content-import/finish',$content).GetAwaiter().GetResult()
    $body=$r.Content.ReadAsStringAsync().GetAwaiter().GetResult()
    if(-not $r.IsSuccessStatusCode){
      throw ('STOP: finish failed HTTP '+[int]$r.StatusCode+': '+$body)
    }
    return ($body | ConvertFrom-Json)
  } finally {
    $content.Dispose()
  }
}

function Read-ExactEntryBytes($Entry,[int64]$ExpectedBytes){
  Guard ([int64]$Entry.Length -eq $ExpectedBytes) (
    'ZIP entry byte length mismatch: '+$Entry.FullName+
    ' expected '+$ExpectedBytes+' got '+$Entry.Length
  )
  $stream=$Entry.Open()
  $ms=[System.IO.MemoryStream]::new()
  try{
    $stream.CopyTo($ms)
    $bytes=$ms.ToArray()
  } finally {
    $stream.Dispose()
    $ms.Dispose()
  }
  Guard ($bytes.Length -eq $ExpectedBytes) ('Read byte count mismatch: '+$Entry.FullName)
  return $bytes
}

function Sha256Bytes([byte[]]$Bytes){
  $h=[System.Security.Cryptography.SHA256]::Create()
  try{
    return ([BitConverter]::ToString($h.ComputeHash($Bytes))).Replace('-','').ToLowerInvariant()
  } finally {
    $h.Dispose()
  }
}

function Guard-Png([byte[]]$Bytes,[string]$Name){
  $sig=[byte[]](0x89,0x50,0x4e,0x47,0x0d,0x0a,0x1a,0x0a)
  Guard ($Bytes.Length -ge 8) ($Name+' is too short to be PNG')
  for($i=0;$i -lt 8;$i++){
    Guard ($Bytes[$i] -eq $sig[$i]) ($Name+' has invalid PNG signature')
  }
}

function Upload-Asset([string]$Name,[byte[]]$Bytes){
  $uri=$ApiBase+'/saomd-content-import/asset?name='+[Uri]::EscapeDataString($Name)
  $content=[System.Net.Http.ByteArrayContent]::new($Bytes)
  $content.Headers.ContentType=[System.Net.Http.Headers.MediaTypeHeaderValue]::new('image/png')
  try{
    $r=$client.PutAsync($uri,$content).GetAwaiter().GetResult()
    $body=$r.Content.ReadAsStringAsync().GetAwaiter().GetResult()
    if(-not $r.IsSuccessStatusCode){
      throw ('STOP: upload '+$Name+' failed HTTP '+[int]$r.StatusCode+': '+$body)
    }
    return ($body | ConvertFrom-Json)
  } finally {
    $content.Dispose()
  }
}

$report=[ordered]@{
  started_at=(Get-Date).ToString('o')
  extracted2=$Extracted2
  extracted3=$Extracted3
  server_indexed=0
  missing_before=0
  uploaded=0
  uploaded_bytes=0
  already_seeded=0
  remaining_after=$null
  finished=$false
  error=$null
}

try{
  $status=Invoke-JsonGet '/status'
  Guard ([int]$status.indexed -eq 546) ('Server catalog expected 546 entries, got '+$status.indexed)

  $missing=Invoke-JsonGet '/missing'
  $targets=@($missing.assets)
  $report.server_indexed=[int]$status.indexed
  $report.missing_before=$targets.Count

  Write-Host ('PASS: server source catalog = '+$status.indexed)
  Write-Host ('Missing source PNGs before this run: '+$targets.Count)
  Write-Host ''

  $n=0
  foreach($asset in $targets){
    $n++
    $name=[string]$asset.art_file
    Guard ($indexByName.ContainsKey($name)) ('Server requested file absent from local index: '+$name)
    $local=$indexByName[$name]

    Guard ([string]$local.sha256 -ceq [string]$asset.sha256) ($name+' SHA differs between local/server index')
    Guard ([int64]$local.bytes -eq [int64]$asset.size_bytes) ($name+' size differs between local/server index')
    Guard ([string]$local.archive -ceq [string]$asset.source_archive) ($name+' archive differs between local/server index')
    Guard ([string]$local.entry -ceq [string]$asset.source_entry) ($name+' ZIP entry differs between local/server index')

    $archive=[string]$asset.source_archive
    Guard ($entryMaps.ContainsKey($archive)) ('Unsupported indexed archive: '+$archive)
    $entryName=([string]$asset.source_entry).Replace('\','/')
    $map=$entryMaps[$archive]
    Guard ($map.ContainsKey($entryName)) ('ZIP entry missing: '+$entryName)

    $bytes=Read-ExactEntryBytes $map[$entryName] ([int64]$asset.size_bytes)
    Guard-Png $bytes $name
    $sha=Sha256Bytes $bytes
    Guard ($sha -ceq [string]$asset.sha256) ('Local ZIP SHA mismatch for '+$name)

    $result=Upload-Asset $name $bytes
    if($result.already_seeded -eq $true){
      $report.already_seeded++
    } else {
      $report.uploaded++
      $report.uploaded_bytes+=$bytes.Length
    }

    if(($n % 25) -eq 0 -or $n -eq $targets.Count){
      Write-Host ('Progress: '+$n+'/'+$targets.Count+
        ' checked; uploaded this run='+$report.uploaded+
        '; bytes='+$report.uploaded_bytes)
    }
  }

  $after=Invoke-JsonGet '/missing'
  $report.remaining_after=[int]$after.count
  Guard ([int]$after.count -eq 0) ('Server still reports '+$after.count+' missing source images; token remains active for resume')

  $finish=Invoke-Finish
  Guard ([int]$finish.remaining -eq 0) 'Finish response still reports missing source images'
  $report.finished=$true
  $report.finished_at=(Get-Date).ToString('o')

  Write-Host ''
  Write-Host 'PASS: all 546 indexed Scout PNG sources are now present in the private source library.'
  Write-Host 'PASS: import session closed; the one-time token is now disabled.'
  Write-Host 'PASS: future eligible schedules auto-promote only their referenced artwork into the P4.26 manifest.'
  Write-Host ('Uploaded this run: '+$report.uploaded+' files / '+$report.uploaded_bytes+' bytes')
  Write-Host ('Saved report: '+$ReportPath)
}
catch{
  $report.error=$_.Exception.Message
  $report.failed_at=(Get-Date).ToString('o')
  Write-Warning 'Bulk seed stopped safely. Successfully seeded files remain valid; rerun with the same token to resume while it is active.'
  throw
}
finally{
  foreach($zip in $zips.Values){
    try{$zip.Dispose()}catch{}
  }
  try{$client.Dispose()}catch{}
  $report | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $ReportPath -Encoding UTF8
}
