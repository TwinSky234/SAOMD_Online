param(
    [Parameter(Mandatory=$true)][string]$Adb,
    [string]$Serial = '127.0.0.1:5575',
    [string]$Python = 'python'
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
$dialog = New-Object System.Windows.Forms.OpenFileDialog
$dialog.Title = 'Select BOTH Extracted2 and Extracted3 ZIP files'
$dialog.Filter = 'ZIP archives (*.zip)|*.zip'
$dialog.Multiselect = $true
if ($dialog.ShowDialog() -ne 'OK') { throw 'No archives selected.' }
$archives = @($dialog.FileNames)
$dialog.Dispose()
if ($archives.Count -ne 2) { throw 'Select exactly the two supplied image archives together.' }
& $Python "$PSScriptRoot\install_scout_assets.py" --archives @archives --adb $Adb --serial $Serial
if ($LASTEXITCODE -ne 0) { throw 'Asset verification or upload failed.' }
