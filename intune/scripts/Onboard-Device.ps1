<#
.SYNOPSIS
    Windows device onboarding script for Microsoft Intune.

.DESCRIPTION
    Performs zero-touch onboarding: sets computer name convention, configures
    power settings, installs core software via winget, enables BitLocker,
    and logs completion status.

.PARAMETER DeptCode
    Department code for naming convention (e.g., ENG, MKT, IT, OPS).
    Default: GEN

.PARAMETER AssetTag
    Asset tag number for naming convention. Default: 00000

.NOTES
    Author:  Athanasius Wahbah <wahbah@me.com>
    Deploy:  Intune > Devices > Scripts (Run as SYSTEM, 64-bit PowerShell)
    Logging: C:\ProgramData\Tillster\Logs\Onboard-Device.log

    Exit Codes:
        0    - Onboarding completed successfully
        1    - Critical error during onboarding
        2    - Partial success (non-critical steps failed)
        3010 - Onboarding complete, reboot required
#>

[CmdletBinding()]
param(
    [string]$DeptCode = "GEN",
    [string]$AssetTag = "00000"
)

$ErrorActionPreference = "Stop"

# ---------- Configuration ----------
$LogDir     = "C:\ProgramData\Tillster\Logs"
$LogFile    = Join-Path $LogDir "Onboard-Device.log"
$NamePrefix = "TILL-WIN"
$Warnings   = 0

# Core software to install via winget (ID format)
$CoreSoftware = @(
    "Google.Chrome",
    "SlackTechnologies.Slack",
    "Zoom.Zoom",
    "AgileBits.1Password",
    "Microsoft.VisualStudioCode"
)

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
    $entry = "$timestamp [$Level] Onboard-Device: $Message"
    Add-Content -Path $LogFile -Value $entry -Force
    Write-Output $entry
}

# ---------- Main ----------
$rebootRequired = $false

try {
    Write-Log -Level INFO -Message "========================================"
    Write-Log -Level INFO -Message "=== Windows device onboarding started ==="
    Write-Log -Level INFO -Message "========================================"
    Write-Log -Level INFO -Message "Department: $DeptCode"
    Write-Log -Level INFO -Message "Asset Tag: $AssetTag"

    $serialNumber = (Get-CimInstance -ClassName Win32_BIOS).SerialNumber
    Write-Log -Level INFO -Message "Serial Number: $serialNumber"

    # ---------- Step 1: Set computer name ----------
    Write-Log -Level INFO -Message "[1/5] Setting computer name..."
    $newName = "$NamePrefix-$DeptCode-$AssetTag"

    if ($env:COMPUTERNAME -eq $newName) {
        Write-Log -Level INFO -Message "Computer name already set to $newName."
    }
    else {
        try {
            Rename-Computer -NewName $newName -Force -ErrorAction Stop
            Write-Log -Level INFO -Message "Computer renamed to: $newName (effective after reboot)"
            $rebootRequired = $true
        }
        catch {
            Write-Log -Level ERROR -Message "Failed to rename computer: $($_.Exception.Message)"
            $Warnings++
        }
    }

    # ---------- Step 2: Configure power settings ----------
    Write-Log -Level INFO -Message "[2/5] Configuring power settings..."
    try {
        # Plugged in: display off after 15 min, sleep after 30 min
        powercfg /change monitor-timeout-ac 15
        powercfg /change standby-timeout-ac 30
        # On battery: display off after 10 min, sleep after 20 min
        powercfg /change monitor-timeout-dc 10
        powercfg /change standby-timeout-dc 20
        # Disable hibernate to save disk space
        powercfg /hibernate off
        Write-Log -Level INFO -Message "Power settings configured."
    }
    catch {
        Write-Log -Level WARN -Message "Failed to configure power settings: $($_.Exception.Message)"
        $Warnings++
    }

    # ---------- Step 3: Install core software ----------
    Write-Log -Level INFO -Message "[3/5] Installing core software..."

    # Check if winget is available
    $wingetPath = Get-Command winget -ErrorAction SilentlyContinue
    if ($wingetPath) {
        foreach ($appId in $CoreSoftware) {
            Write-Log -Level INFO -Message "Installing: $appId"
            try {
                $result = winget install --id $appId --accept-package-agreements --accept-source-agreements --silent 2>&1
                if ($LASTEXITCODE -eq 0) {
                    Write-Log -Level INFO -Message "  $appId installed successfully."
                }
                elseif ($LASTEXITCODE -eq -1978335189) {
                    Write-Log -Level INFO -Message "  $appId is already installed."
                }
                else {
                    Write-Log -Level WARN -Message "  $appId installation returned code: $LASTEXITCODE"
                    $Warnings++
                }
            }
            catch {
                Write-Log -Level WARN -Message "  Failed to install $($appId): $($_.Exception.Message)"
                $Warnings++
            }
        }
    }
    else {
        Write-Log -Level WARN -Message "winget not available. Skipping software installation."
        Write-Log -Level WARN -Message "Software will need to be deployed via Intune Win32 apps or Company Portal."
        $Warnings++
    }

    # ---------- Step 4: Enable BitLocker ----------
    Write-Log -Level INFO -Message "[4/5] Enabling BitLocker..."
    try {
        Import-Module BitLocker -ErrorAction Stop
        $blStatus = Get-BitLockerVolume -MountPoint $env:SystemDrive -ErrorAction Stop

        if ($blStatus.ProtectionStatus -eq "On") {
            Write-Log -Level INFO -Message "BitLocker is already enabled."
        }
        else {
            # Check TPM
            $tpm = Get-Tpm -ErrorAction Stop
            if ($tpm.TpmPresent -and $tpm.TpmReady) {
                Enable-BitLocker -MountPoint $env:SystemDrive `
                    -EncryptionMethod XtsAes256 `
                    -UsedSpaceOnly `
                    -TpmProtector `
                    -ErrorAction Stop

                # Add recovery password and escrow to AAD
                $bl = Add-BitLockerKeyProtector -MountPoint $env:SystemDrive `
                    -RecoveryPasswordProtector -ErrorAction Stop
                $protectorId = ($bl.KeyProtector | Where-Object {
                    $_.KeyProtectorType -eq "RecoveryPassword"
                } | Select-Object -Last 1).KeyProtectorId

                BackupToAAD-BitLockerKeyProtector -MountPoint $env:SystemDrive `
                    -KeyProtectorId $protectorId -ErrorAction SilentlyContinue

                Write-Log -Level INFO -Message "BitLocker enabled and recovery key escrowed."
                $rebootRequired = $true
            }
            else {
                Write-Log -Level WARN -Message "TPM not available. BitLocker will be configured via Intune policy."
                $Warnings++
            }
        }
    }
    catch {
        Write-Log -Level WARN -Message "BitLocker configuration failed: $($_.Exception.Message)"
        Write-Log -Level WARN -Message "BitLocker will be enforced via separate Intune policy."
        $Warnings++
    }

    # ---------- Step 5: Final configuration and logging ----------
    Write-Log -Level INFO -Message "[5/5] Finalizing onboarding..."

    # Enable Windows Firewall on all profiles
    try {
        Set-NetFirewallProfile -Profile Domain, Public, Private -Enabled True -ErrorAction Stop
        Write-Log -Level INFO -Message "Windows Firewall enabled on all profiles."
    }
    catch {
        Write-Log -Level WARN -Message "Failed to configure firewall: $($_.Exception.Message)"
        $Warnings++
    }

    # Enable automatic Windows Updates
    try {
        $auKey = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update"
        if (-not (Test-Path $auKey)) {
            New-Item -Path $auKey -Force | Out-Null
        }
        Set-ItemProperty -Path $auKey -Name "AUOptions" -Value 4 -Type DWord  # Auto download and schedule install
        Write-Log -Level INFO -Message "Automatic Windows Updates configured."
    }
    catch {
        Write-Log -Level WARN -Message "Failed to configure auto-updates: $($_.Exception.Message)"
        $Warnings++
    }

    # Set timezone to auto
    try {
        Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\tzautoupdate" -Name "Start" -Value 3 -Type DWord
        Write-Log -Level INFO -Message "Automatic timezone configured."
    }
    catch {
        Write-Log -Level WARN -Message "Failed to configure timezone: $($_.Exception.Message)"
    }

    # ---------- Summary ----------
    Write-Log -Level INFO -Message "========================================"
    Write-Log -Level INFO -Message "Onboarding Summary"
    Write-Log -Level INFO -Message "  Computer Name: $newName"
    Write-Log -Level INFO -Message "  Serial: $serialNumber"
    Write-Log -Level INFO -Message "  Department: $DeptCode"
    Write-Log -Level INFO -Message "  Asset Tag: $AssetTag"
    Write-Log -Level INFO -Message "  Warnings: $Warnings"
    Write-Log -Level INFO -Message "  Reboot Required: $rebootRequired"
    Write-Log -Level INFO -Message "========================================"

    if ($rebootRequired) {
        Write-Log -Level INFO -Message "=== Windows device onboarding complete (reboot required) ==="
        exit 3010
    }

    if ($Warnings -gt 0) {
        Write-Log -Level WARN -Message "Onboarding completed with $Warnings warning(s). Review log."
        exit 2
    }

    Write-Log -Level INFO -Message "=== Windows device onboarding complete ==="
    exit 0
}
catch {
    Write-Log -Level ERROR -Message "Unhandled exception: $($_.Exception.Message)"
    Write-Log -Level ERROR -Message "Stack trace: $($_.ScriptStackTrace)"
    exit 1
}
