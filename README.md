# Fleet Compliance Toolkit

[![Platform: macOS](https://img.shields.io/badge/Platform-macOS-blue)](https://www.apple.com/macos/)
[![Platform: iOS](https://img.shields.io/badge/Platform-iOS-lightgrey)](https://www.apple.com/ios/)
[![Platform: Windows](https://img.shields.io/badge/Platform-Windows-0078D6)](https://www.microsoft.com/windows)
[![MDM: Jamf Pro](https://img.shields.io/badge/MDM-Jamf%20Pro-purple)](https://www.jamf.com/)
[![MDM: Intune](https://img.shields.io/badge/MDM-Microsoft%20Intune-0078D6)](https://learn.microsoft.com/en-us/mem/intune/)
[![CIS Benchmarks](https://img.shields.io/badge/CIS-Benchmarks-green)](https://www.cisecurity.org/cis-benchmarks)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

A production-ready collection of **Jamf Pro** and **Microsoft Intune** scripts for endpoint compliance enforcement, device lifecycle automation, and fleet management. Designed for enterprise IT teams managing mixed macOS/iOS and Windows fleets.

---

## Directory Structure

```
fleet-compliance-toolkit/
├── jamf/
│   ├── scripts/
│   │   ├── enforce-filevault.sh        # FileVault enforcement + key escrow
│   │   ├── enforce-macos-updates.sh    # macOS update enforcement with deferrals
│   │   ├── inventory-audit.sh          # Hardware/software/security audit (JSON)
│   │   └── onboard-device.sh           # Zero-touch macOS onboarding
│   └── extension-attributes/
│       ├── ea-battery-health.sh        # Battery health percentage EA
│       └── ea-last-reboot.sh           # Days since last reboot EA
├── intune/
│   ├── scripts/
│   │   ├── Enforce-BitLocker.ps1       # BitLocker enforcement + AAD key escrow
│   │   ├── Enforce-WindowsUpdates.ps1  # Windows Update enforcement
│   │   ├── Inventory-Audit.ps1         # Hardware/software/security audit (JSON)
│   │   └── Onboard-Device.ps1          # Windows device onboarding
│   ├── detection-rules/
│   │   └── Detect-StaleReboot.ps1      # Detects machines not rebooted in 14+ days
│   └── remediation-scripts/
│       └── Remediate-StaleReboot.ps1   # Schedules reboot with user notification
├── compliance/
│   ├── cis-macos-checklist.md          # CIS macOS benchmark checklist
│   └── cis-windows-checklist.md        # CIS Windows benchmark checklist
├── .gitignore
├── LICENSE
└── README.md
```

## Supported Platforms

| Platform                             | MDM              | Scripts              |
| ------------------------------------ | ---------------- | -------------------- |
| macOS 13+ (Ventura, Sonoma, Sequoia) | Jamf Pro 10.x+   | Bash                 |
| iOS 16+                              | Jamf Pro 10.x+   | Extension Attributes |
| Windows 10 22H2+ / Windows 11        | Microsoft Intune | PowerShell 5.1+      |

## Prerequisites

### Jamf Pro (macOS/iOS)

- **Jamf Pro** 10.35 or later with API access
- Devices enrolled via **Automated Device Enrollment** (ADE/DEP)
- **Bootstrap Token** escrowed for FileVault management
- macOS management framework (MDM profile) approved
- Scripts uploaded to **Jamf Pro > Settings > Scripts**
- Extension Attributes configured under **Jamf Pro > Settings > Extension Attributes**

### Microsoft Intune (Windows)

- **Microsoft Intune** license (standalone or as part of Microsoft 365 E3/E5)
- Devices enrolled via **Windows Autopilot** or manual enrollment
- **Azure AD Premium P1** or higher (for Conditional Access integration)
- PowerShell execution policy: `RemoteSigned` or `Bypass` (Intune handles this)
- Scripts deployed via **Intune > Devices > Scripts** or **Proactive Remediations**

## Deployment

### Deploying Jamf Scripts

1. In Jamf Pro, navigate to **Settings > Computer Management > Scripts**
2. Click **New** and paste the script contents
3. Set **Priority** to `After` (for most scripts) or `Before` (for onboarding)
4. Create a **Policy** scoped to the appropriate Smart Group
5. Set the trigger (recurring check-in, enrollment, or custom)
6. For Extension Attributes: **Settings > Extension Attributes > New** (Shell script, Data Type as appropriate)

### Deploying Intune Scripts

1. In the **Microsoft Intune admin center**, go to **Devices > Scripts**
2. Click **Add > Windows 10 and later**
3. Upload the `.ps1` file
4. Set **Run this script using the logged on credentials**: No (run as SYSTEM)
5. Set **Run script in 64 bit PowerShell Host**: Yes
6. Assign to the appropriate Azure AD group

### Deploying Proactive Remediations (Intune)

1. Go to **Devices > Remediations** (formerly Proactive Remediations)
2. Click **Create script package**
3. Upload `Detect-StaleReboot.ps1` as the detection script
4. Upload `Remediate-StaleReboot.ps1` as the remediation script
5. Set **Run this script using the logged on credentials**: No
6. Set schedule (e.g., daily) and assign to a device group

## CIS Benchmark Reference

The `compliance/` directory contains implementation checklists mapped to:

- **CIS Apple macOS Benchmark v3.0** -- with Jamf-specific implementation notes
- **CIS Microsoft Windows 11 Enterprise Benchmark v2.0** -- with Intune-specific implementation notes

These checklists cover Level 1 (essential) and selected Level 2 (defense-in-depth) controls with practical deployment guidance.

## Logging

All scripts write structured logs to consistent locations:

| Platform | Log Path                                        |
| -------- | ----------------------------------------------- |
| macOS    | `/var/log/tillster/<script-name>.log`           |
| Windows  | `C:\ProgramData\Tillster\Logs\<ScriptName>.log` |

## Exit Codes

| Code   | Meaning                                     |
| ------ | ------------------------------------------- |
| `0`    | Success                                     |
| `1`    | Failure / error                             |
| `2`    | Partial success (warnings)                  |
| `3010` | Reboot required (Windows/Intune convention) |

## Contributing

1. Fork the repository
2. Create a feature branch (`feature/description`)
3. Follow the existing script conventions (headers, logging, exit codes)
4. Test on a pilot device group before submitting
5. Open a pull request with a description of the change

## Author

**Athanasius Wahbah** -- Director of IT
wahbah@me.com

## License

This project is licensed under the MIT License. See [LICENSE](LICENSE) for details.
