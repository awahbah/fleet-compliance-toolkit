# CIS Microsoft Windows 11 Enterprise Benchmark Checklist

Reference: **CIS Microsoft Windows 11 Enterprise Benchmark v2.0**
Scope: Level 1 (essential) + selected Level 2 (defense-in-depth)

This checklist maps CIS recommendations to Microsoft Intune implementation methods. Each item includes the control ID, description, implementation approach, and verification method.

---

## 1. Account Policies

### 1.1 Password Policy

| #     | CIS Control                                                    | Level | Intune Implementation                                                      | Status |
| ----- | -------------------------------------------------------------- | ----- | -------------------------------------------------------------------------- | ------ |
| 1.1.1 | Ensure password history is set to 24 or more                   | L1    | Settings Catalog: `Enforce password history = 24`                          | [ ]    |
| 1.1.2 | Ensure maximum password age is set to 365 or fewer days        | L1    | Settings Catalog: `Maximum password age = 90` (Tillster standard)          | [ ]    |
| 1.1.3 | Ensure minimum password age is set to 1 or more days           | L1    | Settings Catalog: `Minimum password age = 1`                               | [ ]    |
| 1.1.4 | Ensure minimum password length is set to 14 or more            | L1    | Settings Catalog: `Minimum password length = 14`                           | [ ]    |
| 1.1.5 | Ensure password must meet complexity requirements              | L1    | Settings Catalog: `Password must meet complexity requirements = Enabled`   | [ ]    |
| 1.1.6 | Ensure relax minimum password length limits is enabled         | L1    | Settings Catalog: `Relax minimum password length limits = Enabled`         | [ ]    |
| 1.1.7 | Ensure store passwords using reversible encryption is disabled | L1    | Settings Catalog: `Store passwords using reversible encryption = Disabled` | [ ]    |

### 1.2 Account Lockout Policy

| #     | CIS Control                                                             | Level | Intune Implementation                                             | Status |
| ----- | ----------------------------------------------------------------------- | ----- | ----------------------------------------------------------------- | ------ |
| 1.2.1 | Ensure account lockout duration is set to 15 or more minutes            | L1    | Settings Catalog: `Account lockout duration = 30`                 | [ ]    |
| 1.2.2 | Ensure account lockout threshold is set to 5 or fewer                   | L1    | Settings Catalog: `Account lockout threshold = 5`                 | [ ]    |
| 1.2.3 | Ensure allow administrator account lockout is enabled                   | L1    | Settings Catalog: `Allow Administrator account lockout = Enabled` | [ ]    |
| 1.2.4 | Ensure reset account lockout counter after is set to 15 or more minutes | L1    | Settings Catalog: `Reset account lockout counter after = 30`      | [ ]    |

## 2. Local Policies

### 2.2 User Rights Assignment

| #     | CIS Control                                                          | Level | Intune Implementation                                       | Status |
| ----- | -------------------------------------------------------------------- | ----- | ----------------------------------------------------------- | ------ |
| 2.2.1 | Ensure access this computer from the network is set properly         | L1    | Settings Catalog > User Rights Assignment or custom OMA-URI | [ ]    |
| 2.2.2 | Ensure act as part of the operating system is set to No One          | L1    | Settings Catalog > User Rights Assignment                   | [ ]    |
| 2.2.3 | Ensure deny access to this computer from the network includes Guests | L1    | Settings Catalog > User Rights Assignment                   | [ ]    |
| 2.2.4 | Ensure deny log on locally includes Guests                           | L1    | Settings Catalog > User Rights Assignment                   | [ ]    |

### 2.3 Security Options

| #     | CIS Control                                                                       | Level | Intune Implementation                                                                             | Status |
| ----- | --------------------------------------------------------------------------------- | ----- | ------------------------------------------------------------------------------------------------- | ------ |
| 2.3.1 | Ensure accounts: administrator account status is disabled                         | L1    | Settings Catalog: `Accounts: Administrator account status = Disabled`                             | [ ]    |
| 2.3.2 | Ensure accounts: guest account status is disabled                                 | L1    | Settings Catalog: `Accounts: Guest account status = Disabled`                                     | [ ]    |
| 2.3.3 | Ensure accounts: limit local account use of blank passwords to console logon only | L1    | Settings Catalog: `Limit blank password use = Enabled`                                            | [ ]    |
| 2.3.4 | Ensure interactive logon: do not display last signed-in                           | L1    | Settings Catalog: `Interactive logon: Don't display last signed-in = Enabled`                     | [ ]    |
| 2.3.5 | Ensure interactive logon: machine inactivity limit is set to 900 or fewer seconds | L1    | Settings Catalog: `Interactive logon: Machine inactivity limit = 900`                             | [ ]    |
| 2.3.6 | Ensure UAC: run all administrators in Admin Approval Mode                         | L1    | Settings Catalog: `User Account Control: Run all administrators in Admin Approval Mode = Enabled` | [ ]    |
| 2.3.7 | Ensure UAC: behavior of the elevation prompt for admins                           | L1    | Settings Catalog: `Prompt for consent on the secure desktop`                                      | [ ]    |
| 2.3.8 | Ensure UAC: detect application installations and prompt for elevation             | L1    | Settings Catalog: `Detect application installations and prompt for elevation = Enabled`           | [ ]    |

## 5. System Services

| #   | CIS Control                                                             | Level | Intune Implementation                                                      | Status |
| --- | ----------------------------------------------------------------------- | ----- | -------------------------------------------------------------------------- | ------ |
| 5.1 | Ensure Bluetooth Audio Gateway Service is disabled (if not needed)      | L2    | Settings Catalog or custom OMA-URI: service startup type = Disabled        | [ ]    |
| 5.2 | Ensure Bluetooth Support Service is disabled (if not needed)            | L2    | Settings Catalog or custom OMA-URI: service startup type = Disabled        | [ ]    |
| 5.3 | Ensure Print Spooler service is disabled (if not needed)                | L2    | Settings Catalog: `Configure Print Spooler = Disabled` (non-print servers) | [ ]    |
| 5.4 | Ensure Remote Desktop Services is disabled (if not needed)              | L2    | Settings Catalog: `Do not allow remote desktop connections`                | [ ]    |
| 5.5 | Ensure Remote Registry service is disabled                              | L1    | Settings Catalog: `Remote Registry service = Disabled`                     | [ ]    |
| 5.6 | Ensure Windows Remote Management (WinRM) service is configured properly | L2    | Settings Catalog: disable WinRM client/service if not needed               | [ ]    |

## 9. Windows Defender Firewall

| #     | CIS Control                                            | Level | Intune Implementation                                                       | Status |
| ----- | ------------------------------------------------------ | ----- | --------------------------------------------------------------------------- | ------ |
| 9.1.1 | Ensure Domain Profile firewall state is on             | L1    | Endpoint Security > Firewall: Domain profile = On                           | [ ]    |
| 9.1.2 | Ensure Domain Profile inbound connections are blocked  | L1    | Endpoint Security > Firewall: Domain inbound = Block                        | [ ]    |
| 9.2.1 | Ensure Private Profile firewall state is on            | L1    | Endpoint Security > Firewall: Private profile = On                          | [ ]    |
| 9.2.2 | Ensure Private Profile inbound connections are blocked | L1    | Endpoint Security > Firewall: Private inbound = Block                       | [ ]    |
| 9.3.1 | Ensure Public Profile firewall state is on             | L1    | Endpoint Security > Firewall: Public profile = On                           | [ ]    |
| 9.3.2 | Ensure Public Profile inbound connections are blocked  | L1    | Endpoint Security > Firewall: Public inbound = Block                        | [ ]    |
| 9.3.3 | Ensure Public Profile firewall logging is configured   | L1    | Endpoint Security > Firewall: Log dropped packets, log file size = 16384 KB | [ ]    |

## 17. Advanced Audit Policy Configuration

| #      | CIS Control                                                             | Level | Intune Implementation                                                     | Status |
| ------ | ----------------------------------------------------------------------- | ----- | ------------------------------------------------------------------------- | ------ |
| 17.1.1 | Ensure audit credential validation is set to success and failure        | L1    | Settings Catalog: `Audit Credential Validation = Success, Failure`        | [ ]    |
| 17.2.1 | Ensure audit application group management is set to success and failure | L1    | Settings Catalog: `Audit Application Group Management = Success, Failure` | [ ]    |
| 17.3.1 | Ensure audit security state change is set to include success            | L1    | Settings Catalog: `Audit Security State Change = Success`                 | [ ]    |
| 17.5.1 | Ensure audit account lockout is set to include failure                  | L1    | Settings Catalog: `Audit Account Lockout = Failure`                       | [ ]    |
| 17.5.2 | Ensure audit logon is set to success and failure                        | L1    | Settings Catalog: `Audit Logon = Success, Failure`                        | [ ]    |
| 17.5.3 | Ensure audit other logon/logoff events is set to success and failure    | L1    | Settings Catalog: `Audit Other Logon/Logoff Events = Success, Failure`    | [ ]    |
| 17.6.1 | Ensure audit removable storage is set to success and failure            | L1    | Settings Catalog: `Audit Removable Storage = Success, Failure`            | [ ]    |

## 18. Administrative Templates

### 18.1 BitLocker Drive Encryption

| #      | CIS Control                                       | Level | Intune Implementation                                                                      | Status |
| ------ | ------------------------------------------------- | ----- | ------------------------------------------------------------------------------------------ | ------ |
| 18.1.1 | Ensure BitLocker is enabled on OS drive           | L1    | `Enforce-BitLocker.ps1` + Endpoint Security > Disk Encryption policy                       | [ ]    |
| 18.1.2 | Ensure BitLocker encryption method is XTS-AES 256 | L1    | Endpoint Security > Disk Encryption: `XTS-AES 256-bit`                                     | [ ]    |
| 18.1.3 | Ensure recovery key is escrowed to Azure AD       | L1    | Endpoint Security > Disk Encryption: `Save BitLocker recovery info to Azure AD = Required` | [ ]    |
| 18.1.4 | Ensure BitLocker recovery options are configured  | L1    | Endpoint Security > Disk Encryption: Recovery password + Recovery key                      | [ ]    |

### 18.3 MS Security Guide

| #      | CIS Control                               | Level | Intune Implementation                                               | Status |
| ------ | ----------------------------------------- | ----- | ------------------------------------------------------------------- | ------ |
| 18.3.1 | Ensure SMBv1 client driver is disabled    | L1    | Settings Catalog: `Configure SMB v1 client driver = Disable driver` | [ ]    |
| 18.3.2 | Ensure SMBv1 server is disabled           | L1    | Settings Catalog: `Configure SMB v1 server = Disabled`              | [ ]    |
| 18.3.3 | Ensure WDigest Authentication is disabled | L1    | Settings Catalog: `WDigest Authentication = Disabled`               | [ ]    |

### 18.4 Network

| #      | CIS Control                                          | Level | Intune Implementation                                            | Status |
| ------ | ---------------------------------------------------- | ----- | ---------------------------------------------------------------- | ------ |
| 18.4.1 | Ensure DNS over HTTPS is enabled                     | L2    | Settings Catalog: `Configure DNS over HTTPS = Enabled`           | [ ]    |
| 18.4.2 | Ensure hardened UNC paths are configured             | L1    | Settings Catalog: custom OMA-URI for hardened UNC paths          | [ ]    |
| 18.4.3 | Ensure multicast name resolution is disabled (LLMNR) | L1    | Settings Catalog: `Turn off multicast name resolution = Enabled` | [ ]    |

### 18.5 Windows Defender / Microsoft Defender

| #      | CIS Control                                          | Level | Intune Implementation                                                              | Status |
| ------ | ---------------------------------------------------- | ----- | ---------------------------------------------------------------------------------- | ------ |
| 18.5.1 | Ensure real-time protection is enabled               | L1    | Endpoint Security > Antivirus: `Real-time protection = Enabled`                    | [ ]    |
| 18.5.2 | Ensure behavior monitoring is enabled                | L1    | Endpoint Security > Antivirus: `Behavior monitoring = Enabled`                     | [ ]    |
| 18.5.3 | Ensure cloud-delivered protection is enabled         | L1    | Endpoint Security > Antivirus: `Cloud protection = Enabled`                        | [ ]    |
| 18.5.4 | Ensure PUA protection is enabled                     | L1    | Endpoint Security > Antivirus: `PUA Protection = Block`                            | [ ]    |
| 18.5.5 | Ensure controlled folder access is enabled           | L2    | Endpoint Security > Attack Surface Reduction: `Controlled folder access = Enabled` | [ ]    |
| 18.5.6 | Ensure network protection is enabled                 | L1    | Endpoint Security > Attack Surface Reduction: `Network protection = Enabled`       | [ ]    |
| 18.5.7 | Ensure Attack Surface Reduction rules are configured | L1    | Endpoint Security > Attack Surface Reduction: enable recommended rules             | [ ]    |

### 18.9 Windows Update

| #      | CIS Control                                     | Level | Intune Implementation                                                 | Status |
| ------ | ----------------------------------------------- | ----- | --------------------------------------------------------------------- | ------ |
| 18.9.1 | Ensure automatic updates are enabled            | L1    | Windows Update rings: `Auto download and schedule install`            | [ ]    |
| 18.9.2 | Ensure feature update deferral is configured    | L1    | Windows Update rings: `Feature update deferral = 30 days`             | [ ]    |
| 18.9.3 | Ensure quality update deferral is configured    | L1    | Windows Update rings: `Quality update deferral = 7 days`              | [ ]    |
| 18.9.4 | Ensure updates are installed in a timely manner | L1    | `Enforce-WindowsUpdates.ps1` + Update rings with deadline enforcement | [ ]    |

---

## Implementation Priority

**Phase 1 (Week 1-2):** BitLocker (18.1.x), Firewall (9.x), Defender (18.5.x), Windows Update (18.9.x)
**Phase 2 (Week 3-4):** Account policies (1.x), Security options (2.3.x), Audit policies (17.x)
**Phase 3 (Month 2):** User rights (2.2.x), Services (5.x), Network hardening (18.3-18.4), L2 controls

## Deployment Strategy

1. Create **Intune Settings Catalog** profiles for each policy group
2. Assign to a **test ring** Azure AD group first (IT pilot devices)
3. Monitor **Compliance reports** in Intune for 1 week
4. Expand to **broad deployment** group
5. Use **Proactive Remediations** (like `Detect-StaleReboot.ps1`) for ongoing drift detection

## Verification

- `Inventory-Audit.ps1` for automated posture checks
- Intune Compliance policies with custom compliance scripts
- Microsoft Defender for Endpoint Security Baselines comparison
- Quarterly manual audit of a sample set against this checklist
- Compliance dashboard in Intune admin center for executive reporting
