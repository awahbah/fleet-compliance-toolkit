<#
.SYNOPSIS
    Collects comprehensive hardware, software, and security posture data from
    a Windows device and outputs structured JSON.

.DESCRIPTION
    Gathers system hardware specs, OS info, installed software, security
    features (BitLocker, firewall, antivirus, TPM), and network details.
    Outputs JSON for ingestion by inventory or SIEM systems.

.NOTES
    Author:  Athanasius Wahbah <wahbah@me.com>
    Deploy:  Intune > Devices > Scripts (Run as SYSTEM, 64-bit PowerShell)
    Logging: C:\ProgramData\Tillster\Logs\Inventory-Audit.log
    Output:  C:\ProgramData\Tillster\Logs\Inventory-Audit.json

    Exit Codes:
        0 - Audit completed successfully
        1 - Error during audit
        2 - Partial audit (some data unavailable)
#>

[CmdletBinding()]
param()

$ErrorActionPreference = "SilentlyContinue"

# ---------- Configuration ----------
$LogDir     = "C:\ProgramData\Tillster\Logs"
$LogFile    = Join-Path $LogDir "Inventory-Audit.log"
$OutputFile = Join-Path $LogDir "Inventory-Audit.json"
$Warnings   = 0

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
    $entry = "$timestamp [$Level] Inventory-Audit: $Message"
    Add-Content -Path $LogFile -Value $entry -Force
}

# ---------- Main ----------
try {
    Write-Log -Level INFO -Message "=== Inventory audit started ==="

    # ---------- Hardware ----------
    Write-Log -Level INFO -Message "Collecting hardware information..."
    $cs       = Get-CimInstance -ClassName Win32_ComputerSystem
    $bios     = Get-CimInstance -ClassName Win32_BIOS
    $cpu      = Get-CimInstance -ClassName Win32_Processor | Select-Object -First 1
    $disk     = Get-CimInstance -ClassName Win32_LogicalDisk -Filter "DeviceID='C:'"
    $baseboard = Get-CimInstance -ClassName Win32_BaseBoard

    $hardware = @{
        serial_number   = $bios.SerialNumber
        computer_name   = $env:COMPUTERNAME
        manufacturer    = $cs.Manufacturer
        model           = $cs.Model
        baseboard       = $baseboard.Product
        cpu             = $cpu.Name
        cpu_cores       = $cpu.NumberOfCores
        cpu_threads     = $cpu.NumberOfLogicalProcessors
        ram_gb          = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
        disk_size_gb    = [math]::Round($disk.Size / 1GB, 1)
        disk_free_gb    = [math]::Round($disk.FreeSpace / 1GB, 1)
    }

    # ---------- OS ----------
    Write-Log -Level INFO -Message "Collecting OS information..."
    $os = Get-CimInstance -ClassName Win32_OperatingSystem

    $osInfo = @{
        name           = $os.Caption
        version        = $os.Version
        build          = (Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion").DisplayVersion
        install_date   = $os.InstallDate.ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
        last_boot      = $os.LastBootUpTime.ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
    }

    # ---------- Network ----------
    Write-Log -Level INFO -Message "Collecting network information..."
    $adapters = Get-CimInstance -ClassName Win32_NetworkAdapterConfiguration -Filter "IPEnabled=True"
    $networkInfo = @()
    foreach ($adapter in $adapters) {
        $networkInfo += @{
            description  = $adapter.Description
            ip_addresses = @($adapter.IPAddress)
            mac_address  = $adapter.MACAddress
            dhcp_enabled = $adapter.DHCPEnabled
        }
    }

    # ---------- Security posture ----------
    Write-Log -Level INFO -Message "Collecting security posture..."

    # BitLocker
    $bitlockerEnabled = $false
    try {
        $blVolume = Get-BitLockerVolume -MountPoint $env:SystemDrive -ErrorAction Stop
        $bitlockerEnabled = ($blVolume.ProtectionStatus -eq "On")
        $bitlockerMethod  = $blVolume.EncryptionMethod.ToString()
    }
    catch {
        $bitlockerMethod = "Unknown"
        Write-Log -Level WARN -Message "Could not query BitLocker status: $($_.Exception.Message)"
        $script:Warnings++
    }

    # Firewall
    $firewallProfiles = @{}
    try {
        $fwProfiles = Get-NetFirewallProfile -ErrorAction Stop
        foreach ($profile in $fwProfiles) {
            $firewallProfiles[$profile.Name] = ($profile.Enabled -eq $true)
        }
    }
    catch {
        Write-Log -Level WARN -Message "Could not query firewall status."
        $script:Warnings++
    }

    # Antivirus
    $avInfo = @()
    try {
        $avProducts = Get-CimInstance -Namespace "root\SecurityCenter2" -ClassName AntiVirusProduct -ErrorAction Stop
        foreach ($av in $avProducts) {
            $avInfo += @{
                name   = $av.displayName
                state  = $av.productState
                path   = $av.pathToSignedProductExe
            }
        }
    }
    catch {
        Write-Log -Level WARN -Message "Could not query antivirus products (may be a server OS)."
        $script:Warnings++
    }

    # TPM
    $tpmInfo = @{ present = $false; ready = $false; version = "N/A" }
    try {
        $tpm = Get-Tpm -ErrorAction Stop
        $tpmInfo.present = $tpm.TpmPresent
        $tpmInfo.ready   = $tpm.TpmReady
        $tpmWmi = Get-CimInstance -Namespace "root\cimv2\Security\MicrosoftTpm" -ClassName Win32_Tpm -ErrorAction SilentlyContinue
        if ($tpmWmi) {
            $tpmInfo.version = $tpmWmi.SpecVersion
        }
    }
    catch {
        Write-Log -Level WARN -Message "Could not query TPM."
        $script:Warnings++
    }

    # Secure Boot
    $secureBoot = $false
    try {
        $secureBoot = Confirm-SecureBootUEFI -ErrorAction Stop
    }
    catch {
        Write-Log -Level WARN -Message "Could not determine Secure Boot status."
    }

    # Windows Defender status
    $defenderStatus = @{}
    try {
        $mpStatus = Get-MpComputerStatus -ErrorAction Stop
        $defenderStatus = @{
            realtime_protection = $mpStatus.RealTimeProtectionEnabled
            antivirus_enabled   = $mpStatus.AntivirusEnabled
            signature_date      = $mpStatus.AntivirusSignatureLastUpdated.ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
            engine_version      = $mpStatus.AMEngineVersion
        }
    }
    catch {
        Write-Log -Level WARN -Message "Could not query Windows Defender status."
        $script:Warnings++
    }

    $security = @{
        bitlocker_enabled    = $bitlockerEnabled
        bitlocker_method     = $bitlockerMethod
        firewall             = $firewallProfiles
        antivirus            = $avInfo
        tpm                  = $tpmInfo
        secure_boot          = $secureBoot
        windows_defender     = $defenderStatus
    }

    # ---------- Installed software ----------
    Write-Log -Level INFO -Message "Collecting installed software..."
    $software = @()
    $regPaths = @(
        "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*"
    )
    foreach ($path in $regPaths) {
        $apps = Get-ItemProperty $path -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName } |
            Select-Object DisplayName, DisplayVersion, Publisher, InstallDate
        foreach ($app in $apps) {
            $software += @{
                name         = $app.DisplayName
                version      = $app.DisplayVersion
                publisher    = $app.Publisher
                install_date = $app.InstallDate
            }
        }
    }
    # Deduplicate by name
    $software = $software | Sort-Object { $_["name"] } -Unique

    # ---------- Uptime ----------
    $uptimeDays = [math]::Round(((Get-Date) - $os.LastBootUpTime).TotalDays, 1)

    # ---------- Build output ----------
    Write-Log -Level INFO -Message "Building JSON output..."

    $audit = @{
        audit_timestamp = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
        device          = $hardware
        os              = $osInfo
        network         = $networkInfo
        security        = $security
        uptime_days     = $uptimeDays
        applications    = $software
    }

    $json = $audit | ConvertTo-Json -Depth 5
    $json | Out-File -FilePath $OutputFile -Encoding UTF8 -Force
    Write-Output $json

    Write-Log -Level INFO -Message "Audit output written to $OutputFile"
    Write-Log -Level INFO -Message "=== Inventory audit complete ==="

    if ($Warnings -gt 0) {
        exit 2
    }
    exit 0
}
catch {
    Write-Log -Level ERROR -Message "Unhandled exception: $($_.Exception.Message)"
    Write-Log -Level ERROR -Message "Stack trace: $($_.ScriptStackTrace)"
    exit 1
}
