param(
    [Parameter(Mandatory=$true)][string]$Adb,
    [ValidateRange(0,1000)][int]$ArtPage = 0,
    [string]$Serial = '127.0.0.1:5575',
    [string]$TokenFile = 'C:\SAOMD-Bridge-Build\bridge\gadget-token.txt'
)
$ErrorActionPreference = 'Stop'
if ($ArtPage -eq 0) { & "$PSScriptRoot\Install-BannerPreview.ps1" -Adb $Adb -Serial $Serial }
$output = Join-Path (Split-Path $PSScriptRoot -Parent) ("scout-art-v5-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.jsonl')
& "$PSScriptRoot\Connect-BridgeProbe.ps1" -Adb $Adb -Serial $Serial -TokenFile $TokenFile -Output $output -Seconds 120 -BannerArtPreview -ArtPage $ArtPage
