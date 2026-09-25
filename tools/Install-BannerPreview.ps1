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
foreach ($id in @(204,179,109)) {
    $file = Join-Path $root "catalog\banner_pilot\banner_$id.jpg"
    $metadata = Get-Content (Join-Path $root "catalog\banner_pilot\banner_$id.json") -Raw | ConvertFrom-Json
    if ((Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToLowerInvariant() -ne $metadata.image_sha256) {
        throw "Image checksum mismatch: $id"
    }
    & $Adb -s $Serial push $file "$destination/banner_$id.jpg"
    if ($LASTEXITCODE -ne 0) { throw "Failed to upload banner $id" }
}
Write-Host 'Three archived pictures uploaded. Run Connect-BridgeProbe.ps1 with -BannerArtPreview. Draws are disabled.'
