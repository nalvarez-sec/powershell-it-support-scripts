<#
.SYNOPSIS
    Collects basic hardware and OS information and saves it to a CSV file.

.DESCRIPTION
    Gathers computer name, domain, manufacturer, model, serial number, OS,
    CPU, RAM, C: drive size and free space, IP address, MAC address, and last
    boot time. Works on the local computer by default. To query other computers,
    pass their names; remote computers need PowerShell remoting enabled
    (run Enable-PSRemoting -Force on them) and you need admin rights there.

.PARAMETER ComputerName
    One or more computer names. Default is the local computer.

.PARAMETER OutputPath
    Where to save the CSV. Default is HardwareInventory.csv next to the script.

.EXAMPLE
    .\Get-HardwareInventory.ps1

.EXAMPLE
    .\Get-HardwareInventory.ps1 -ComputerName DC01, Client01
#>
[CmdletBinding()]
param(
    [string[]]$ComputerName = $env:COMPUTERNAME,

    [string]$OutputPath = (Join-Path -Path $PSScriptRoot -ChildPath 'HardwareInventory.csv')
)

$results = foreach ($pc in $ComputerName) {
    Write-Host "Collecting data from $pc ..." -ForegroundColor Cyan
    $session = $null

    try {
        if ($pc -eq $env:COMPUTERNAME -or $pc -eq 'localhost' -or $pc -eq '.') {
            $cimArgs = @{}
        }
        else {
            $session = New-CimSession -ComputerName $pc -ErrorAction Stop
            $cimArgs = @{ CimSession = $session }
        }

        $cs   = Get-CimInstance -ClassName Win32_ComputerSystem @cimArgs
        $bios = Get-CimInstance -ClassName Win32_BIOS @cimArgs
        $os   = Get-CimInstance -ClassName Win32_OperatingSystem @cimArgs
        $cpu  = Get-CimInstance -ClassName Win32_Processor @cimArgs | Select-Object -First 1
        $disk = Get-CimInstance -ClassName Win32_LogicalDisk -Filter "DeviceID='C:'" @cimArgs
        $nic  = Get-CimInstance -ClassName Win32_NetworkAdapterConfiguration -Filter 'IPEnabled=True' @cimArgs |
                Select-Object -First 1

        [PSCustomObject]@{
            ComputerName = $cs.Name
            Domain       = $cs.Domain
            Manufacturer = $cs.Manufacturer
            Model        = $cs.Model
            SerialNumber = $bios.SerialNumber
            OS           = $os.Caption
            OSBuild      = $os.BuildNumber
            CPU          = $cpu.Name.Trim()
            Cores        = $cpu.NumberOfCores
            RAM_GB       = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
            DiskC_SizeGB = [math]::Round($disk.Size / 1GB, 1)
            DiskC_FreeGB = [math]::Round($disk.FreeSpace / 1GB, 1)
            IPAddress    = ($nic.IPAddress | Where-Object { $_ -match '^\d+\.\d+\.\d+\.\d+$' } | Select-Object -First 1)
            MACAddress   = $nic.MACAddress
            LastBoot     = $os.LastBootUpTime
        }
    }
    catch {
        Write-Warning "Could not query ${pc}: $($_.Exception.Message)"
    }
    finally {
        if ($session) { Remove-CimSession -CimSession $session }
    }
}

if ($results) {
    $results | Format-List
    $results | Export-Csv -Path $OutputPath -NoTypeInformation
    Write-Host "Saved inventory for $(@($results).Count) computer(s) to $OutputPath" -ForegroundColor Green
}
else {
    Write-Warning 'No data collected.'
}
