[CmdletBinding()]
param(
    [switch]$Pause
)

$ErrorActionPreference = 'Stop'

function Test-IsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Wait-BeforeExit {
    if ($Pause) {
        Write-Host ''
        [void](Read-Host 'Press Enter to close this window')
    }
}

if (-not (Test-IsAdministrator)) {
    Write-Host 'Requesting administrator privileges...'

    $argumentList = @(
        '-NoProfile'
        '-ExecutionPolicy', 'Bypass'
        '-File', ('"{0}"' -f $PSCommandPath)
    )
    if ($Pause) {
        $argumentList += '-Pause'
    }

    try {
        $process = Start-Process -FilePath 'powershell.exe' -Verb RunAs `
            -ArgumentList $argumentList -Wait -PassThru
        exit $process.ExitCode
    }
    catch {
        Write-Host "Administrator authorization was not granted: $($_.Exception.Message)" -ForegroundColor Red
        Wait-BeforeExit
        exit 1
    }
}

$desktop = [Environment]::GetFolderPath('Desktop')
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$logPath = Join-Path $desktop "WindowsUpdate-Service-Repair-$stamp.log"
$serviceNames = @('BITS', 'wuauserv', 'UsoSvc', 'WaaSMedicSvc')
$transcriptStarted = $false
$exitCode = 1

try {
    Start-Transcript -Path $logPath -Force | Out-Null
    $transcriptStarted = $true

    Write-Host 'Windows Update service repair' -ForegroundColor Cyan
    Write-Host "Registry backups and log folder: $desktop"
    Write-Host ''

    Write-Host '[1/5] Backing up service registry keys...' -ForegroundColor Yellow
    foreach ($serviceName in $serviceNames) {
        $registryKey = "HKLM\SYSTEM\CurrentControlSet\Services\$serviceName"
        $backupPath = Join-Path $desktop "$serviceName-$stamp.reg"

        & reg.exe export $registryKey $backupPath /y | Out-Host
        if ($LASTEXITCODE -ne 0) {
            throw "Failed to back up $serviceName. No system settings were changed."
        }
    }

    Write-Host ''
    Write-Host '[2/5] Removing invalid WOW64 values...' -ForegroundColor Yellow
    foreach ($serviceName in $serviceNames) {
        $registryKey = "HKLM\SYSTEM\CurrentControlSet\Services\$serviceName"
        & reg.exe query $registryKey /v WOW64 *> $null

        if ($LASTEXITCODE -eq 0) {
            & reg.exe delete $registryKey /v WOW64 /f | Out-Host
            if ($LASTEXITCODE -ne 0) {
                throw "Failed to delete the WOW64 value for $serviceName."
            }
        }
        else {
            Write-Host "  ${serviceName}: WOW64 value is not present; no change needed."
        }
    }

    Write-Host ''
    Write-Host '[3/5] Restoring service startup types...' -ForegroundColor Yellow
    $startupSettings = @(
        @('UsoSvc', 'demand')
        @('wuauserv', 'demand')
        @('BITS', 'delayed-auto')
    )

    foreach ($setting in $startupSettings) {
        & sc.exe config $setting[0] start= $setting[1] | Out-Host
        if ($LASTEXITCODE -ne 0) {
            throw "Failed to configure the startup type for $($setting[0])."
        }
    }

    Write-Host ''
    Write-Host '[4/5] Starting services...' -ForegroundColor Yellow
    foreach ($serviceName in @('UsoSvc', 'wuauserv', 'BITS')) {
        $service = Get-Service -Name $serviceName
        if ($service.Status -ne 'Running') {
            Start-Service -Name $serviceName
        }
    }

    Start-Sleep -Seconds 2

    Write-Host ''
    Write-Host '[5/5] Checking final service status...' -ForegroundColor Yellow
    $results = Get-Service -Name BITS, wuauserv, UsoSvc |
        Select-Object Name, Status, StartType
    $results | Format-Table -AutoSize | Out-Host

    $notRunning = @($results | Where-Object Status -ne 'Running')
    if ($notRunning.Count -gt 0) {
        throw "Repair finished, but these services are not running: $($notRunning.Name -join ', ')."
    }

    Write-Host 'Repair completed successfully.' -ForegroundColor Green
    $exitCode = 0
}
catch {
    Write-Host ''
    Write-Host "Repair failed: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "See the log for details: $logPath" -ForegroundColor Yellow
}
finally {
    if ($transcriptStarted) {
        Stop-Transcript | Out-Null
    }
}

Wait-BeforeExit
exit $exitCode
