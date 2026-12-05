# PowerShell Scripts for IT Support

Three small PowerShell scripts for common help desk and sysadmin tasks. I ran them in my [Active Directory home lab](https://github.com/nalvarez-sec/active-directory-home-lab): a Windows Server 2022 domain controller (DC01) and a Windows 11 client (Client01) running in VirtualBox.

|Script|What it does|
|-|-|
|`Create-BulkUsers.ps1`|Creates Active Directory users from a CSV file|
|`Clear-TempFiles.ps1`|Deletes old temp files and reports how much space was freed|
|`Get-HardwareInventory.ps1`|Collects hardware and OS details and saves them to a CSV|

## Requirements

* Windows PowerShell 5.1 or later
* `Create-BulkUsers.ps1`: run as a domain admin on a domain controller, or on a PC with the Active Directory module (RSAT)
* `Clear-TempFiles.ps1`: run as Administrator to clean `C:\\\\Windows\\\\Temp`
* `Get-HardwareInventory.ps1`: querying other computers needs PowerShell remoting enabled on them

If scripts are blocked, allow them for the current window only:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
```

\---

## 1\. Create-BulkUsers.ps1

Reads a CSV and creates each user in the `Corp > Users` OU, sets a temporary password, forces a password change at first sign-in, and adds the user to the security group named in the `Department` column.

**CSV format** (see `samples/users.csv`):

```csv
FirstName,LastName,Username,Department,Title
Maria,Lopez,mlopez,HR,HR Coordinator
David,Kim,dkim,Sales,Sales Associate
```

**Usage:**

```powershell
# Preview first, nothing is created
.\\\\Create-BulkUsers.ps1 -CsvPath .\\\\users.csv -WhatIf

# Create the accounts (prompts for the temporary password)
.\\\\Create-BulkUsers.ps1 -CsvPath .\\\\users.csv
```

How it works:

* The password is typed at a prompt and kept as a secure string, so it never appears in the script or the log.
* Usernames that already exist are skipped, so running the script twice doesn't create duplicates.
* If a row fails (for example, a group name that doesn't exist), it logs the error and keeps going.
* Everything is written to a timestamped log file.

**Result:** five accounts created and added to their groups (HR, Sales, IT, Helpdesk) in one run.

!\[Bulk user creation output](screenshots/01-bulk-users-output.png)
*The script creating five users from the CSV. The password prompt is hidden.*

!\[New users in Active Directory](screenshots/02-bulk-users-in-aduc.png)
*The new accounts in `Corp > Users` in Active Directory Users and Computers.*

## 2\. Clear-TempFiles.ps1

Removes files older than a set number of days (default 7) from the user temp folder and `C:\\\\Windows\\\\Temp`. Files that are in use are skipped.

```powershell
# Preview first
.\\\\Clear-TempFiles.ps1 -WhatIf

# Delete files older than 3 days
.\\\\Clear-TempFiles.ps1 -DaysOld 3
```

It only touches the temp folders, and only files past the age cutoff. The summary shows how many files were deleted and how many MB were freed.

**Result:** in my test I created 50 backdated test files (250 MB). The script deleted all 50 and none were left afterward.

!\[Temp cleanup output](screenshots/03-clear-temp-output.png)
*Before: 50 test files (250 MB). The script's summary. After: 0 test files. The warning appears because I ran it as a standard user.*

## 3\. Get-HardwareInventory.ps1

Collects computer name, domain, manufacturer, model, serial number, OS and build, CPU, RAM, C: drive size and free space, IP address, MAC address, and last boot time.

```powershell
# This computer
.\\\\Get-HardwareInventory.ps1

# Several computers (remoting must be enabled on the targets)
.\\\\Get-HardwareInventory.ps1 -ComputerName DC01, Client01
```

The results are shown on screen and saved to `HardwareInventory.csv`.

!\[Hardware inventory output](screenshots/04-inventory-output.png)
*Inventory for Client01. Serial number and MAC address are blurred.*

!\[Inventory CSV](screenshots/05-inventory-csv.png)
*The same data saved as a CSV that opens in Excel or any spreadsheet tool.*

\---

## Notes on how I wrote them

* Every script that changes something supports `-WhatIf`, so I can preview before running for real.
* I used `Get-CimInstance` for the inventory instead of the older `Get-WmiObject`, since the WMI cmdlets are deprecated.
* Test data in `samples/` is made up. No real passwords or personal data are in this repo, and the `.gitignore` keeps log files and inventory output out.

## What I learned

* Running a script in preview mode first shows exactly which accounts or files would be touched before anything changes. That's how I'd want to run something like this on a real server.
* Running the cleanup as a standard user gave me a warning that `C:\\\\Windows\\\\Temp` may be partly skipped. Cleaning system folders needs admin rights, so the script checks and warns instead of failing quietly.
* Reading the password from a prompt as a secure string kept it out of the script, the log, and my screenshots.
* In the inventory, a VM shows up as manufacturer `innotek GmbH` and model `VirtualBox`. That's a quick way to tell virtual machines from physical PCs in an inventory.

