# Windows Update Service Repair

A one-click Windows repair script for common Windows Update service issues,
including error `0x80080005`.

## What it does

- Requests administrator privileges through UAC.
- Backs up the `BITS`, `wuauserv`, `UsoSvc`, and `WaaSMedicSvc` registry keys
  to the current user's Desktop.
- Removes invalid `WOW64` registry values from those service keys when present.
- Restores the expected startup types for `BITS`, `wuauserv`, and `UsoSvc`.
- Starts the three services and verifies their final status.
- Saves a timestamped repair log to the Desktop.

## Usage

1. Download both files from this repository and keep them in the same folder.
2. Double-click `Run-WindowsUpdateRepair.cmd`.
3. Select **Yes** when Windows displays the UAC prompt.
4. Review the final service status before closing the window.

The script creates `.reg` backups before changing the registry. Double-click a
backup file to restore that service key if rollback is needed.

## Files

- `Run-WindowsUpdateRepair.cmd`: one-click launcher.
- `Repair-WindowsUpdateServices.ps1`: repair and verification logic.

## Compatibility

Designed for Windows 10 and Windows 11 with Windows PowerShell 5.1 or later.

## Safety note

Only use this tool when Windows Update services are not running or Windows
Update reports a related service error. Review the script before running it in
managed or enterprise environments.
