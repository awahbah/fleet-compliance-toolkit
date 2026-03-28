<#
.SYNOPSIS
    Forces pending Windows updates with user notification and reboot scheduling.

.DESCRIPTION
    Searches for pending Windows updates, downloads and installs them, notifies
    the user, and schedules a reboot if required. Uses the Windows Update COM
    objects for broad compatibility.

.NOTES
    Author:  Athanasius Wahbah <wahbah@me.com>
    Deploy:  Intune > Devices > Scripts (Run as SYSTEM, 64-bit PowerShell)
    Logging: C:\ProgramData\Tillster\Logs\Enforce-WindowsUpdates.log

    Exit Codes:
        0    - All updates installed, no reboot needed
        1    - Error during update process
        3010 - Updates installed, reboot required
#>

[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"

# ---------- Configuration ----------
$LogDir         = "C:\ProgramData\Tillster\Logs"
$LogFile        = Join-Path $LogDir "Enforce-WindowsUpdates.log"
$RebootGraceMins = 120  # Minutes before forced reboot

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
    $entry = "$timestamp [$Level] Enforce-WindowsUpdates: $Message"
    Add-Content -Path $LogFile -Value $entry -Force
    Write-Output $entry
}

function Send-UserNotification {
    param([string]$Title, [string]$Body)
    try {
        # Use BurntToast if available, otherwise fall back to msg.exe
        $loggedOnUser = (Get-CimInstance -ClassName Win32_ComputerSystem).UserName
        if ($loggedOnUser) {
            $sessionId = (Get-Process -Name explorer -ErrorAction SilentlyContinue |
                Select-Object -First 1).SessionId
            if ($sessionId) {
                msg.exe $sessionId /TIME:300 "$Title`n`n$Body" 2>$null
            }
        }
    }
    catch {
        Write-Log -Level WARN -Message "Could not send user notification: $($_.Exception.Message)"
    }
}

# ---------- Main ----------
try {
    Write-Log -Level INFO -Message "=== Windows Update enforcement started ==="

    # Create Windows Update session
    Write-Log -Level INFO -Message "Creating Windows Update session..."
    $updateSession = New-Object -ComObject Microsoft.Update.Session
    $updateSearcher = $updateSession.CreateUpdateSearcher()

    # Search for pending updates
    Write-Log -Level INFO -Message "Searching for pending updates..."
    $searchResult = $updateSearcher.Search("IsInstalled=0 and Type='Software' and IsHidden=0")

    if ($searchResult.Updates.Count -eq 0) {
        Write-Log -Level INFO -Message "No pending updates found. System is up to date."
        Write-Log -Level INFO -Message "=== Windows Update enforcement complete (up to date) ==="
        exit 0
    }

    Write-Log -Level INFO -Message "Found $($searchResult.Updates.Count) pending update(s):"
    foreach ($update in $searchResult.Updates) {
        Write-Log -Level INFO -Message "  - $($update.Title) [KB$($update.KBArticleIDs -join ',')]"
    }

    # Create update collection
    $updatesToInstall = New-Object -ComObject Microsoft.Update.UpdateColl
    foreach ($update in $searchResult.Updates) {
        # Accept EULA if required
        if (-not $update.EulaAccepted) {
            $update.AcceptEula()
        }
        $updatesToInstall.Add($update) | Out-Null
    }

    # Download updates
    Write-Log -Level INFO -Message "Downloading $($updatesToInstall.Count) update(s)..."
    $downloader = $updateSession.CreateUpdateDownloader()
    $downloader.Updates = $updatesToInstall
    $downloadResult = $downloader.Download()

    switch ($downloadResult.ResultCode) {
        2 { Write-Log -Level INFO -Message "Download completed successfully." }
        3 { Write-Log -Level WARN -Message "Download completed with errors." }
        4 { Write-Log -Level ERROR -Message "Download failed."; exit 1 }
        5 { Write-Log -Level ERROR -Message "Download aborted."; exit 1 }
        default { Write-Log -Level INFO -Message "Download result code: $($downloadResult.ResultCode)" }
    }

    # Install updates
    Write-Log -Level INFO -Message "Installing $($updatesToInstall.Count) update(s)..."
    Send-UserNotification -Title "IT Security - Windows Updates" `
        -Body "Required security updates are being installed. Your computer may need to restart in $RebootGraceMins minutes."

    $installer = $updateSession.CreateUpdateInstaller()
    $installer.Updates = $updatesToInstall
    $installResult = $installer.Install()

    Write-Log -Level INFO -Message "Installation result code: $($installResult.ResultCode)"
    Write-Log -Level INFO -Message "Reboot required: $($installResult.RebootRequired)"

    # Log individual update results
    for ($i = 0; $i -lt $updatesToInstall.Count; $i++) {
        $updateResult = $installResult.GetUpdateResult($i)
        $updateTitle = $updatesToInstall.Item($i).Title
        Write-Log -Level INFO -Message "  $updateTitle - Result: $($updateResult.ResultCode)"
    }

    # Handle reboot if required
    if ($installResult.RebootRequired) {
        Write-Log -Level WARN -Message "Reboot required. Scheduling reboot in $RebootGraceMins minutes."

        Send-UserNotification -Title "IT Security - Restart Required" `
            -Body "Windows updates have been installed. Your computer will restart in $RebootGraceMins minutes. Please save your work."

        # Schedule a graceful reboot
        $rebootTime = (Get-Date).AddMinutes($RebootGraceMins)
        shutdown.exe /r /t ($RebootGraceMins * 60) /c "IT Policy: Restarting to complete Windows updates. Save your work." /d p:2:17

        Write-Log -Level INFO -Message "Reboot scheduled for $($rebootTime.ToString('yyyy-MM-dd HH:mm'))"
        Write-Log -Level INFO -Message "=== Windows Update enforcement complete (reboot scheduled) ==="
        exit 3010
    }

    Write-Log -Level INFO -Message "=== Windows Update enforcement complete (no reboot needed) ==="
    exit 0
}
catch {
    Write-Log -Level ERROR -Message "Unhandled exception: $($_.Exception.Message)"
    Write-Log -Level ERROR -Message "Stack trace: $($_.ScriptStackTrace)"
    exit 1
}
