[CmdletBinding()]
param(
  [string]$RepoRoot='C:\Users\chio1\OneDrive\Desktop\SAO-REPO\SAOMD_Online',
  [string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe',
  [string]$Serial='127.0.0.1:5595',
  [string]$TokenFile='C:\SAOMD-Bridge-Build\bridge\gadget-token.txt',
  [ValidateRange(60,900)][int]$Seconds=420
)
$ErrorActionPreference='Stop'

$helper=Join-Path $RepoRoot 'tools\Connect-BridgeProbe.ps1'
if(-not(Test-Path -LiteralPath $helper -PathType Leaf)){throw ('Missing helper: '+$helper)}
if(-not(Test-Path -LiteralPath $Adb -PathType Leaf)){throw ('ADB missing: '+$Adb)}
if(-not(Test-Path -LiteralPath $TokenFile -PathType Leaf)){throw ('Gadget token missing: '+$TokenFile)}
if($Serial -cne '127.0.0.1:5595'){throw 'P4.34 probe is pinned to BlueStacks 5595'}

$reports=Join-Path $RepoRoot 'reports'
if(-not(Test-Path -LiteralPath $reports -PathType Container)){
  [void](New-Item -ItemType Directory -Force -Path $reports)
}
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$out=Join-Path $reports ('SAOMD-P4.34-QUEST-PROGRESSION-'+$stamp+'.jsonl')

Write-Host ''
Write-Host 'P4.34 READ-ONLY QUEST PROGRESSION PROBE'
Write-Host 'No APK install. No backend write. No save write. No wallet/Scout/ownership change.'
Write-Host ''
Write-Host 'During the capture, please do this ONCE:'
Write-Host '  1) Reach Town and tap Mission once. Close the lock popup.'
Write-Host '  2) Open the normal story Quest list.'
Write-Host '  3) Select Quest 2-1 and complete it once.'
Write-Host '  4) Return to Town and tap Mission once again.'
Write-Host '  5) Then leave the game open until you stop/finish the capture.'
Write-Host ''
Write-Warning 'Do NOT Clear Data. Do NOT uninstall. Do NOT reinstall another APK. Do NOT open Scout during this probe.'
Write-Host ('Output: '+$out)
Write-Host ''

& $helper -TokenFile $TokenFile -Serial $Serial -Adb $Adb -Output $out -Seconds $Seconds -QuestProgressProbe
if($LASTEXITCODE -ne 0){throw 'P4.34 quest progression probe failed'}

Write-Host ''
Write-Host 'PASS: probe finished without performing a game-state write.'
Write-Host ('Upload this file: '+$out)
