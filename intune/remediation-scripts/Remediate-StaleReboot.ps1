<#
.SYNOPSIS
    Remediation script for Intune Proactive Remediation: schedules a reboot
    with user notification for devices that have not rebooted recently.

.DESCRIPTION
    Notifies the logged-in user that a reboot is required for compliance,
    then schedules a graceful reboot with a configurable grace period.

.NOTES
    Author:  Athanasius Wahbah <wahbah@me.com>
    Deploy:  Intune > Devices > Remediations (Remediation script)
    Run as:  SYSTEM
    Logging: C:\ProgramData\Tillster\Logs\Remediate-StaleReboot.log

    Exit Codes:
        0 - Reboot scheduled successfully
        1 - Error scheduling reboot
#>

[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"

# ---------- Configuration ----------
$LogDir         = "C:\ProgramData\Tillster\Logs"
$LogFile        = Join-Path $LogDir "Remediate-StaleReboot.log"
$GraceMinutes   = 120  # 2-hour grace period before reboot

# ---------- Logging ----------
if (-not (Test-Path $LogDir)) {
    New-Item -Path $LogDir -ItemType Directory -Force | Out-Null
}

function Write-Log {
    param(
        [ValidateSet("INFO", "WARN", "ERROR")]
        [string]$Level = "INFO",
        [string]$Message
    )
    $timestamp = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
    $entry = "$timestamp [$Level] Remediate-StaleReboot: $Message"
    Add-Content -Path $LogFile -Value $entry -Force
    Write-Output $entry
}

# ---------- Main ----------
try {
    Write-Log -Level INFO -Message "=== Stale reboot remediation started ==="

    # Get uptime for logging
    $os = Get-CimInstance -ClassName Win32_OperatingSystem
    $lastBoot = $os.LastBootUpTime
    $uptimeDays = [math]::Round(((Get-Date) - $lastBoot).TotalDays, 1)
    Write-Log -Level INFO -Message "Current uptime: $uptimeDays days. Last boot: $($lastBoot.ToString('yyyy-MM-dd HH:mm'))"

    # Notify the user
    $loggedOnUser = (Get-CimInstance -ClassName Win32_ComputerSystem).UserName
    if ($loggedOnUser) {
        Write-Log -Level INFO -Message "Logged-on user: $loggedOnUser"

        $sessionId = (Get-Process -Name explorer -ErrorAction SilentlyContinue |
            Select-Object -First 1).SessionId
        if ($sessionId) {
            $message = "IT Security Notice: Your computer has not been restarted in $uptimeDays days.`n`nA restart is required for security compliance and will occur automatically in $GraceMinutes minutes.`n`nPlease save your work and restart at your earliest convenience to avoid interruption."
            msg.exe $sessionId /TIME:600 $message 2>$null
            Write-Log -Level INFO -Message "User notification sent."
        }
        else {
            Write-Log -Level WARN -Message "Could not find user session for notification."
        }
    }
    else {
        Write-Log -Level INFO -Message "No user logged in. Scheduling reboot without notification."
    }

    # Schedule the reboot
    $graceSeconds = $GraceMinutes * 60
    $rebootTime = (Get-Date).AddMinutes($GraceMinutes)

    shutdown.exe /r /t $graceSeconds /c "IT Policy: Your computer is restarting for security compliance. It has not been rebooted in $uptimeDays days." /d p:2:17

    if ($LASTEXITCODE -eq 0) {
        Write-Log -Level INFO -Message "Reboot scheduled for $($rebootTime.ToString('yyyy-MM-dd HH:mm')) ($GraceMinutes minute grace period)."
        Write-Log -Level INFO -Message "=== Stale reboot remediation complete ==="
        exit 0
    }
    else {
        # Exit code 1190 means a reboot is already pending
        if ($LASTEXITCODE -eq 1190) {
            Write-Log -Level INFO -Message "A system restart is already pending."
            exit 0
        }
        Write-Log -Level ERROR -Message "shutdown.exe returned exit code: $LASTEXITCODE"
        exit 1
    }
}
catch {
    Write-Log -Level ERROR -Message "Unhandled exception: $($_.Exception.Message)"
    Write-Log -Level ERROR -Message "Stack trace: $($_.ScriptStackTrace)"
    exit 1
}
