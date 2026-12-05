<#
.SYNOPSIS
    Deletes old files from the temp folders to free up disk space.

.DESCRIPTION
    Scans the current user's temp folder and C:\Windows\Temp (or folders you
    specify) and removes files that have not been modified in the last N days.
    Files that are in use or protected are skipped. Run with -WhatIf first to
    preview what would be deleted.
    Run as Administrator to clean C:\Windows\Temp.

.PARAMETER DaysOld
    Only files older than this many days are removed. Default is 7.

.PARAMETER Path
    One or more folders to clean. Default is the user temp folder and C:\Windows\Temp.

.EXAMPLE
    .\Clear-TempFiles.ps1 -WhatIf

.EXAMPLE
    .\Clear-TempFiles.ps1 -DaysOld 3
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [int]$DaysOld = 7,

    [string[]]$Path = @($env:TEMP, (Join-Path -Path $env:SystemRoot -ChildPath 'Temp'))
)

$principal = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
$isAdmin   = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Warning 'Not running as Administrator. Some files in C:\Windows\Temp may be skipped.'
}

$cutoff     = (Get-Date).AddDays(-$DaysOld)
$foundBytes = 0
$freedBytes = 0
$deleted    = 0
$skipped    = 0

foreach ($folder in $Path) {
    if (-not (Test-Path -Path $folder)) {
        Write-Warning "Folder not found: $folder"
        continue
    }

    Write-Host "Scanning $folder ..." -ForegroundColor Cyan

    $files = Get-ChildItem -Path $folder -Recurse -Force -File -ErrorAction SilentlyContinue |
             Where-Object { $_.LastWriteTime -lt $cutoff }

    foreach ($file in $files) {
        $foundBytes += $file.Length
        try {
            Remove-Item -LiteralPath $file.FullName -Force -ErrorAction Stop
            if (-not $WhatIfPreference) {
                $freedBytes += $file.Length
                $deleted++
            }
        }
        catch {
            $skipped++
        }
    }
}

Write-Host ''
if ($WhatIfPreference) {
    $foundMB = [math]::Round($foundBytes / 1MB, 2)
    Write-Host "Preview only. About $foundMB MB of files older than $DaysOld days found. Nothing was deleted." -ForegroundColor Yellow
}
else {
    $freedMB = [math]::Round($freedBytes / 1MB, 2)
    Write-Host "Deleted $deleted files and freed $freedMB MB. Skipped $skipped files (in use or protected)." -ForegroundColor Green
}
