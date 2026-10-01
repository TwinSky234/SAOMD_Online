[CmdletBinding()]
param(
    [string]$Adb = 'C:\Users\chio1\Downloads\SAOMD-ADB-20260924-175149\platform-tools\adb.exe',
    [string]$Serial = '127.0.0.1:5595',
    [string[]]$Archives
)

$ErrorActionPreference = 'Stop'
$Package = 'com.bandainamcoent.saomdeu'
$RemoteDir = "/sdcard/Android/data/$Package/files/banner-preview"

function Stop-P421([string]$Message) {
    throw ("STOP: " + $Message)
}

if ($Serial -cne '127.0.0.1:5595') {
    Stop-P421 'This pilot is pinned to BlueStacks 5595.'
}
if (-not (Test-Path -LiteralPath $Adb -PathType Leaf)) {
    Stop-P421 ("ADB not found: " + $Adb)
}

$state = (& $Adb -s $Serial get-state 2>$null | Out-String).Trim()
if ($LASTEXITCODE -ne 0 -or $state -cne 'device') {
    Stop-P421 'BlueStacks 5595 is not connected.'
}

if (-not $Archives -or $Archives.Count -eq 0) {
    $downloads = Join-Path $env:USERPROFILE 'Downloads'
    $Archives = @(
        Get-ChildItem -LiteralPath $downloads -Filter 'Extracted*.zip' -File -Recurse -ErrorAction SilentlyContinue |
        Sort-Object Length -Descending |
        Select-Object -ExpandProperty FullName
    )
}
if (-not $Archives -or $Archives.Count -eq 0) {
    Stop-P421 'No Extracted*.zip archive found. Re-run with -Archives "C:\path\to\Extracted.zip".'
}
foreach ($archive in $Archives) {
    if (-not (Test-Path -LiteralPath $archive -PathType Leaf)) {
        Stop-P421 ("Archive not found: " + $archive)
    }
}

Add-Type -AssemblyName System.IO.Compression.FileSystem

$targets = @(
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

$tempRoot = Join-Path $env:TEMP ('saomd-p421-content-' + [guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $tempRoot)

try {
    foreach ($target in $targets) {
        $verifiedPath = $null
        foreach ($archive in $Archives) {
            Write-Host ("Scanning " + $archive + " for " + $target.Name + " ...")
            $zip = [System.IO.Compression.ZipFile]::OpenRead($archive)
            try {
                foreach ($entry in $zip.Entries) {
                    if ([System.IO.Path]::GetFileName($entry.FullName) -cne $target.Name) { continue }

                    $candidate = Join-Path $tempRoot $target.Name
                    if (Test-Path -LiteralPath $candidate) {
                        Remove-Item -LiteralPath $candidate -Force
                    }
                    [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $candidate, $true)

                    $size = (Get-Item -LiteralPath $candidate).Length
                    $hash = (Get-FileHash -LiteralPath $candidate -Algorithm SHA256).Hash.ToLowerInvariant()

                    if ($size -eq $target.Bytes -and $hash -ceq $target.Sha256) {
                        $verifiedPath = $candidate
                        Write-Host ("PASS: exact original verified: " + $target.Name)
                        break
                    }

                    Write-Warning ("Found a file named " + $target.Name + " but exact bytes/hash did not match; ignoring it.")
                    Remove-Item -LiteralPath $candidate -Force -ErrorAction SilentlyContinue
                }
            }
            finally {
                $zip.Dispose()
            }
            if ($verifiedPath) { break }
        }

        if (-not $verifiedPath) {
            Stop-P421 ("Exact original " + $target.Name + " was not found in the supplied/discovered archives.")
        }
    }

    & $Adb -s $Serial shell mkdir -p $RemoteDir
    if ($LASTEXITCODE -ne 0) { Stop-P421 'Could not create the app banner-preview directory.' }

    foreach ($target in $targets) {
        $local = Join-Path $tempRoot $target.Name
        $remote = "$RemoteDir/$($target.Name)"
        & $Adb -s $Serial push $local $remote
        if ($LASTEXITCODE -ne 0) { Stop-P421 ("ADB push failed for " + $target.Name) }

        $verifyDir = Join-Path $tempRoot ('verify-' + [guid]::NewGuid().ToString('N'))
        [void](New-Item -ItemType Directory -Path $verifyDir)
        & $Adb -s $Serial pull $remote $verifyDir
        if ($LASTEXITCODE -ne 0) { Stop-P421 ("ADB verification pull failed for " + $target.Name) }

        $pulled = Join-Path $verifyDir $target.Name
        if (-not (Test-Path -LiteralPath $pulled -PathType Leaf)) {
            Stop-P421 ("Verification copy missing for " + $target.Name)
        }
        $size = (Get-Item -LiteralPath $pulled).Length
        $hash = (Get-FileHash -LiteralPath $pulled -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($size -ne $target.Bytes -or $hash -cne $target.Sha256) {
            Stop-P421 ("Device verification failed for " + $target.Name)
        }
        Write-Host ("PASS: exact original installed: " + $target.Name)
        Remove-Item -LiteralPath $verifyDir -Recurse -Force
    }

    Write-Host ''
    Write-Host 'PASS: P4.21 content-art PILOT installed both exact scheduled Scout images.'
    Write-Host 'PASS: ZERO APK/backend/wallet/ownership changes.'
    Write-Host ''
    Write-Host 'Now launch SAOMD, open Scout, and DO NOT DRAW. Check both scheduled banner pictures.'
}
finally {
    Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
}
