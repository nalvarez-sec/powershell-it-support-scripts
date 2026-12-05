<#
.SYNOPSIS
    Creates Active Directory user accounts from a CSV file.

.DESCRIPTION
    Reads a CSV with these columns: FirstName, LastName, Username, Department, Title.
    For each row the script creates the user in the target OU, sets a temporary
    password that must be changed at first sign-in, and adds the user to the
    security group named in the Department column.
    Usernames that already exist are skipped. Results are shown on screen and
    saved to a log file next to the script.

.PARAMETER CsvPath
    Path to the CSV file.

.PARAMETER OuPath
    Distinguished name of the OU where the accounts are created.

.EXAMPLE
    .\Create-BulkUsers.ps1 -CsvPath .\users.csv -WhatIf
    Previews what would happen without creating anything.

.EXAMPLE
    .\Create-BulkUsers.ps1 -CsvPath .\users.csv
    Creates the accounts. Prompts for the temporary password.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [string]$CsvPath,

    [string]$OuPath = 'OU=Users,OU=Corp,DC=corp,DC=local'
)

Import-Module ActiveDirectory

if (-not (Test-Path -Path $CsvPath)) {
    Write-Error "CSV file not found: $CsvPath"
    return
}

$domain   = (Get-ADDomain).DNSRoot
$password = Read-Host 'Enter the temporary password for the new users' -AsSecureString
$logFile  = Join-Path -Path $PSScriptRoot -ChildPath ('BulkUsers_{0:yyyyMMdd_HHmmss}.log' -f (Get-Date))

function Write-Log {
    param(
        [string]$Message,
        [string]$Color = 'White'
    )
    $line = '{0:yyyy-MM-dd HH:mm:ss}  {1}' -f (Get-Date), $Message
    Write-Host $line -ForegroundColor $Color
    Add-Content -Path $logFile -Value $line -WhatIf:$false
}

$created = 0
$skipped = 0
$failed  = 0

if ($WhatIfPreference) { $createdLabel = 'WOULD CREATE' } else { $createdLabel = 'CREATED' }

$users = Import-Csv -Path $CsvPath

foreach ($u in $users) {
    $first = $u.FirstName.Trim()
    $last  = $u.LastName.Trim()
    $sam   = $u.Username.Trim()
    $dept  = $u.Department.Trim()
    $title = $u.Title.Trim()
    $name  = "$first $last"

    # Skip accounts that already exist
    if (Get-ADUser -Filter "SamAccountName -eq '$sam'" -ErrorAction SilentlyContinue) {
        Write-Log "SKIPPED       $sam already exists" 'Yellow'
        $skipped++
        continue
    }

    try {
        New-ADUser -Name $name `
                   -GivenName $first `
                   -Surname $last `
                   -SamAccountName $sam `
                   -UserPrincipalName "$sam@$domain" `
                   -Department $dept `
                   -Title $title `
                   -Path $OuPath `
                   -AccountPassword $password `
                   -Enabled $true `
                   -ChangePasswordAtLogon $true `
                   -ErrorAction Stop

        Add-ADGroupMember -Identity $dept -Members $sam -ErrorAction Stop

        Write-Log "$createdLabel  $sam ($name) in group $dept" 'Green'
        $created++
    }
    catch {
        Write-Log "FAILED        $sam : $($_.Exception.Message)" 'Red'
        $failed++
    }
}

Write-Host ''
Write-Log "Done. $created processed, $skipped skipped, $failed failed. Log: $logFile" 'Cyan'
