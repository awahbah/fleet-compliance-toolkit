<#
.SYNOPSIS
    Detection script for Intune Proactive Remediation: identifies devices
    that have not been rebooted in 14 or more days.

.DESCRIPTION
    Checks the system uptime and exits with code 1 (non-compliant) if the
    device has not been rebooted in the specified threshold. Exit code 0
    means the device is compliant (recently rebooted).

.NOTES
    Author:  Athanasius Wahbah <wahbah@me.com>
    Deploy:  Intune > Devices > Remediations (Detection script)
    Run as:  SYSTEM

    Exit Codes:
        0 - Compliant (rebooted within threshold)
        1 - Non-compliant (stale reboot detected)
#>

[CmdletBinding()]
param()

$ThresholdDays = 14

try {
    $os = Get-CimInstance -ClassName Win32_OperatingSystem
    $lastBoot = $os.LastBootUpTime
    $uptimeDays = [math]::Round(((Get-Date) - $lastBoot).TotalDays, 1)

    if ($uptimeDays -ge $ThresholdDays) {
        Write-Output "NON-COMPLIANT: Device has not rebooted in $uptimeDays days (threshold: $ThresholdDays days). Last boot: $($lastBoot.ToString('yyyy-MM-dd HH:mm'))"
        exit 1
    }
    else {
        Write-Output "COMPLIANT: Device uptime is $uptimeDays days. Last boot: $($lastBoot.ToString('yyyy-MM-dd HH:mm'))"
        exit 0
    }
}
catch {
    Write-Output "ERROR: Could not determine uptime - $($_.Exception.Message)"
    exit 1
}
