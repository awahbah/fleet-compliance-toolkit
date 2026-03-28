<#
.SYNOPSIS
    Enforces BitLocker disk encryption on Windows devices.

.DESCRIPTION
    Checks BitLocker status on the OS drive, enables encryption with TPM protector
    if not active, and backs up the recovery key to Azure AD (Entra ID).
    Designed for deployment via Microsoft Intune.

.NOTES
    Author:  Athanasius Wahbah <wahbah@me.com>
    Deploy:  Intune > Devices > Scripts (Run as SYSTEM, 64-bit PowerShell)
    Logging: C:\ProgramData\Tillster\Logs\Enforce-BitLocker.log

    Exit Codes:
        0    - BitLocker enabled or already active
        1    - Error during enforcement
        3010 - Reboot required to complete encryption
#>

[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"

# ---------- Configuration ----------
$LogDir  = "C:\ProgramData\Tillster\Logs"
$LogFile = Join-Path $LogDir "Enforce-BitLocker.log"
$OSDrive = $env:SystemDrive  # Typically C:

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
    $entry = "$timestamp [$Level] Enforce-BitLocker: $Message"
    Add-Content -Path $LogFile -Value $entry -Force
    Write-Output $entry
}

# ---------- Main ----------
try {
    Write-Log -Level INFO -Message "=== BitLocker enforcement started ==="
    Write-Log -Level INFO -Message "Target drive: $OSDrive"

    # Check if BitLocker module is available
    if (-not (Get-Module -ListAvailable -Name BitLocker)) {
        Write-Log -Level ERROR -Message "BitLocker PowerShell module not available. Is this Windows Pro/Enterprise?"
        exit 1
    }

    Import-Module BitLocker -ErrorAction Stop

    # Check TPM availability
    $tpm = Get-Tpm -ErrorAction SilentlyContinue
    if (-not $tpm -or -not $tpm.TpmPresent) {
        Write-Log -Level ERROR -Message "TPM not found. BitLocker with TPM protector requires a TPM chip."
        exit 1
    }
    if (-not $tpm.TpmReady) {
        Write-Log -Level WARN -Message "TPM is present but not ready. Attempting to initialize..."
        Initialize-Tpm -ErrorAction SilentlyContinue
    }
    Write-Log -Level INFO -Message "TPM status: Present=$($tpm.TpmPresent), Ready=$($tpm.TpmReady)"

    # Get current BitLocker status
    $blStatus = Get-BitLockerVolume -MountPoint $OSDrive -ErrorAction Stop
    Write-Log -Level INFO -Message "Current protection status: $($blStatus.ProtectionStatus)"
    Write-Log -Level INFO -Message "Current encryption percentage: $($blStatus.EncryptionPercentage)%"
    Write-Log -Level INFO -Message "Volume status: $($blStatus.VolumeStatus)"

    # If fully encrypted and protection is on, just ensure key is escrowed
    if ($blStatus.ProtectionStatus -eq "On" -and $blStatus.EncryptionPercentage -eq 100) {
        Write-Log -Level INFO -Message "BitLocker is already fully enabled and protecting $OSDrive."

        # Ensure recovery key is backed up to Azure AD
        $recoveryProtector = $blStatus.KeyProtector | Where-Object { $_.KeyProtectorType -eq "RecoveryPassword" }
        if ($recoveryProtector) {
            foreach ($protector in $recoveryProtector) {
                try {
                    BackupToAAD-BitLockerKeyProtector -MountPoint $OSDrive -KeyProtectorId $protector.KeyProtectorId -ErrorAction Stop
                    Write-Log -Level INFO -Message "Recovery key escrowed to Azure AD (Protector ID: $($protector.KeyProtectorId))"
                }
                catch {
                    Write-Log -Level WARN -Message "Failed to escrow key to Azure AD: $($_.Exception.Message)"
                }
            }
        }
        else {
            Write-Log -Level WARN -Message "No recovery password protector found. Adding one..."
            $newProtector = Add-BitLockerKeyProtector -MountPoint $OSDrive -RecoveryPasswordProtector -ErrorAction Stop
            $protectorId = ($newProtector.KeyProtector | Where-Object { $_.KeyProtectorType -eq "RecoveryPassword" } | Select-Object -Last 1).KeyProtectorId
            BackupToAAD-BitLockerKeyProtector -MountPoint $OSDrive -KeyProtectorId $protectorId -ErrorAction Stop
            Write-Log -Level INFO -Message "Recovery password added and escrowed to Azure AD."
        }

        Write-Log -Level INFO -Message "=== BitLocker enforcement complete (already enabled) ==="
        exit 0
    }

    # If encryption is in progress, report and exit with reboot code
    if ($blStatus.VolumeStatus -eq "EncryptionInProgress") {
        Write-Log -Level INFO -Message "BitLocker encryption is in progress ($($blStatus.EncryptionPercentage)%)."
        Write-Log -Level INFO -Message "=== BitLocker enforcement complete (in progress) ==="
        exit 3010
    }

    # ---------- Enable BitLocker ----------
    Write-Log -Level INFO -Message "BitLocker is not enabled. Initiating encryption..."

    # Add TPM protector if not present
    $tpmProtector = $blStatus.KeyProtector | Where-Object { $_.KeyProtectorType -eq "Tpm" }
    if (-not $tpmProtector) {
        Write-Log -Level INFO -Message "Adding TPM protector..."
        Add-BitLockerKeyProtector -MountPoint $OSDrive -TpmProtector -ErrorAction Stop
        Write-Log -Level INFO -Message "TPM protector added."
    }

    # Add recovery password protector if not present
    $recoveryProtector = $blStatus.KeyProtector | Where-Object { $_.KeyProtectorType -eq "RecoveryPassword" }
    if (-not $recoveryProtector) {
        Write-Log -Level INFO -Message "Adding recovery password protector..."
        Add-BitLockerKeyProtector -MountPoint $OSDrive -RecoveryPasswordProtector -ErrorAction Stop
        Write-Log -Level INFO -Message "Recovery password protector added."
    }

    # Enable BitLocker encryption
    Write-Log -Level INFO -Message "Starting BitLocker encryption on $OSDrive..."
    Enable-BitLocker -MountPoint $OSDrive `
        -EncryptionMethod XtsAes256 `
        -UsedSpaceOnly `
        -TpmProtector `
        -ErrorAction Stop

    Write-Log -Level INFO -Message "BitLocker encryption initiated."

    # Back up recovery key to Azure AD
    $updatedStatus = Get-BitLockerVolume -MountPoint $OSDrive
    $recoveryProtectors = $updatedStatus.KeyProtector | Where-Object { $_.KeyProtectorType -eq "RecoveryPassword" }
    foreach ($protector in $recoveryProtectors) {
        try {
            BackupToAAD-BitLockerKeyProtector -MountPoint $OSDrive -KeyProtectorId $protector.KeyProtectorId -ErrorAction Stop
            Write-Log -Level INFO -Message "Recovery key backed up to Azure AD (Protector ID: $($protector.KeyProtectorId))"
        }
        catch {
            Write-Log -Level WARN -Message "Azure AD key backup failed: $($_.Exception.Message). Key will be escrowed at next sync."
        }
    }

    Write-Log -Level INFO -Message "=== BitLocker enforcement complete (encryption started) ==="

    # A reboot may be required to fully start encryption on some systems
    $finalStatus = Get-BitLockerVolume -MountPoint $OSDrive
    if ($finalStatus.VolumeStatus -eq "FullyDecrypted") {
        Write-Log -Level WARN -Message "Encryption did not start. A reboot may be required."
        exit 3010
    }

    exit 0
}
catch {
    Write-Log -Level ERROR -Message "Unhandled exception: $($_.Exception.Message)"
    Write-Log -Level ERROR -Message "Stack trace: $($_.ScriptStackTrace)"
    exit 1
}
