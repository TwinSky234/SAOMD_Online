[CmdletBinding()]
param([string]$Adb='C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe')
$ErrorActionPreference='Stop';$Serial='127.0.0.1:5595'
if(-not(Test-Path -LiteralPath $Adb -PathType Leaf)){throw 'STOP: ADB missing'}
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss';$out=Join-Path $PSScriptRoot ('P4.48.61-MENU-SHOP-READONLY-'+$stamp+'.log')
& $Adb -s $Serial logcat -d -v threadtime 2>&1 | Where-Object {$_ -match 'SAOMD_MENU_P44861|SAOMD_TOWN_P429|multi-p44855|SAOMD_MULTI|AndroidRuntime|FATAL EXCEPTION|Fatal signal|SIGSEGV|com\.bandainamcoent\.saomdeu'} | Set-Content $out -Encoding UTF8
Write-Host ('PASS: collected '+$out)
Write-Host 'Upload this log. Also send one screenshot of MENU if the visual state differs from before.'
