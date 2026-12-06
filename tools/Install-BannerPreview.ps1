param(
    [string]$Serial = '127.0.0.1:5575',
    [Parameter(Mandatory=$true)][string]$Adb
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$destination = '/sdcard/Android/data/com.bandainamcoent.saomdeu/files/banner-preview'
& $Adb connect $Serial
if ($LASTEXITCODE -ne 0) { throw 'ADB connection failed.' }
& $Adb -s $Serial shell mkdir -p $destination
if ($LASTEXITCODE -ne 0) { throw 'Cannot create the app external-files preview folder.' }
$manifest = Get-Content (Join-Path $root 'catalog\banner_pilot\scout_top_manifest.json') -Raw | ConvertFrom-Json
foreach ($entry in $manifest) {
    $file = Join-Path $root ("catalog\banner_pilot\" + $entry.file)
    if ((Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToLowerInvariant() -ne $entry.sha256) {
        throw "Image checksum mismatch: $($entry.file)"
    }
    & $Adb -s $Serial push $file "$destination/$($entry.file)"
    if ($LASTEXITCODE -ne 0) { throw "Failed to upload $($entry.file)" }
}
Write-Host 'Three original scout_top PNGs uploaded. Run Connect-BridgeProbe.ps1 with -BannerArtPreview. Draws are disabled.'
