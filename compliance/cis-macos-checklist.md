# CIS Apple macOS Benchmark Checklist

Reference: **CIS Apple macOS 14.0 Sonoma Benchmark v1.0 / macOS 15 Sequoia Benchmark v1.0**
Scope: Level 1 (essential) + selected Level 2 (defense-in-depth)

This checklist maps CIS recommendations to Jamf Pro implementation methods. Each item includes the control ID, description, implementation approach, and verification method.

---

## 1. Install Updates, Patches, and Additional Security Software

| #   | CIS Control                                                      | Level | Jamf Implementation                                                                                 | Status |
| --- | ---------------------------------------------------------------- | ----- | --------------------------------------------------------------------------------------------------- | ------ |
| 1.1 | Ensure all Apple-provided software is current                    | L1    | `enforce-macos-updates.sh` policy on recurring check-in; Jamf patch management for third-party apps | [ ]    |
| 1.2 | Ensure auto update is enabled                                    | L1    | Configuration Profile: `com.apple.SoftwareUpdate` > `AutomaticCheckEnabled = true`                  | [ ]    |
| 1.3 | Ensure download new updates when available is enabled            | L1    | Configuration Profile: `com.apple.SoftwareUpdate` > `AutomaticDownload = true`                      | [ ]    |
| 1.4 | Ensure install of macOS updates is enabled                       | L1    | Configuration Profile: `com.apple.SoftwareUpdate` > `AutomaticallyInstallMacOSUpdates = true`       | [ ]    |
| 1.5 | Ensure install application updates from the App Store is enabled | L1    | Configuration Profile: `com.apple.commerce` > `AutoUpdate = true`                                   | [ ]    |
| 1.6 | Ensure install security responses and system files is enabled    | L1    | Configuration Profile: `com.apple.SoftwareUpdate` > `CriticalUpdateInstall = true`                  | [ ]    |

## 2. System Preferences

### 2.1 Bluetooth

| #     | CIS Control                                             | Level | Jamf Implementation                                                                   | Status |
| ----- | ------------------------------------------------------- | ----- | ------------------------------------------------------------------------------------- | ------ |
| 2.1.1 | Ensure Bluetooth is disabled if no paired devices exist | L2    | Extension Attribute to detect paired devices; Smart Group + policy to disable if none | [ ]    |
| 2.1.2 | Ensure Bluetooth sharing is disabled                    | L1    | Configuration Profile: `com.apple.Bluetooth` > `PrefKeyServicesEnabled = false`       | [ ]    |

### 2.2 Date & Time

| #     | CIS Control                                       | Level | Jamf Implementation                                                            | Status |
| ----- | ------------------------------------------------- | ----- | ------------------------------------------------------------------------------ | ------ |
| 2.2.1 | Ensure set time and date automatically is enabled | L1    | Configuration Profile: `com.apple.timed` > `TMAutomaticTimeOnlyEnabled = true` | [ ]    |
| 2.2.2 | Ensure time is set within appropriate limits      | L1    | Configuration Profile: NTP server set to `time.apple.com` or corporate NTP     | [ ]    |

### 2.3 Desktop & Screen Saver

| #     | CIS Control                                                                         | Level | Jamf Implementation                                                         | Status |
| ----- | ----------------------------------------------------------------------------------- | ----- | --------------------------------------------------------------------------- | ------ |
| 2.3.1 | Ensure an inactivity interval of 20 minutes or less for the screen saver is enabled | L1    | Configuration Profile: `com.apple.screensaver` > `idleTime = 1200` (20 min) | [ ]    |
| 2.3.2 | Ensure screen saver corners are secured                                             | L2    | Configuration Profile: Disable hot corners that bypass screen saver         | [ ]    |

### 2.4 Sharing

| #      | CIS Control                                                | Level | Jamf Implementation                                                                  | Status |
| ------ | ---------------------------------------------------------- | ----- | ------------------------------------------------------------------------------------ | ------ |
| 2.4.1  | Ensure remote Apple events is disabled                     | L1    | Script/policy: `systemsetup -setremoteappleevents off`                               | [ ]    |
| 2.4.2  | Ensure internet sharing is disabled                        | L1    | Configuration Profile: `com.apple.MCX` > `forceInternetSharingOff = true`            | [ ]    |
| 2.4.3  | Ensure screen sharing is disabled                          | L1    | Script/policy: `launchctl disable system/com.apple.screensharing`                    | [ ]    |
| 2.4.4  | Ensure printer sharing is disabled                         | L1    | Script/policy: `cupsctl --no-share-printers`                                         | [ ]    |
| 2.4.5  | Ensure remote login (SSH) is disabled                      | L1    | Script/policy: `systemsetup -setremotelogin off`                                     | [ ]    |
| 2.4.6  | Ensure Bluetooth sharing is disabled                       | L1    | See 2.1.2                                                                            | [ ]    |
| 2.4.7  | Ensure file sharing is disabled                            | L1    | Script/policy: `launchctl disable system/com.apple.smbd`                             | [ ]    |
| 2.4.8  | Ensure remote management is disabled (unless Jamf managed) | L2    | Verify only Jamf ARD agent is active; disable other remote management                | [ ]    |
| 2.4.9  | Ensure content caching is disabled                         | L2    | Configuration Profile: `com.apple.applicationaccess` > `allowContentCaching = false` | [ ]    |
| 2.4.10 | Ensure media sharing is disabled                           | L2    | Configuration Profile: `com.apple.preferences.sharing.SharingPrefsExtension`         | [ ]    |

### 2.5 Security & Privacy

| #     | CIS Control                                        | Level | Jamf Implementation                                                                                                     | Status |
| ----- | -------------------------------------------------- | ----- | ----------------------------------------------------------------------------------------------------------------------- | ------ |
| 2.5.1 | Ensure FileVault is enabled                        | L1    | `enforce-filevault.sh` + Configuration Profile (FileVault payload) with escrow                                          | [ ]    |
| 2.5.2 | Ensure all user storage APFS volumes are encrypted | L1    | `inventory-audit.sh` to detect unencrypted volumes; alert via Smart Group                                               | [ ]    |
| 2.5.3 | Ensure Firewall is enabled                         | L1    | Configuration Profile: `com.apple.security.firewall` > `EnableFirewall = true`                                          | [ ]    |
| 2.5.4 | Ensure firewall stealth mode is enabled            | L1    | Configuration Profile: `com.apple.security.firewall` > `EnableStealthMode = true`                                       | [ ]    |
| 2.5.5 | Ensure location services is enabled                | L2    | Configuration Profile: restrict per-app location access                                                                 | [ ]    |
| 2.5.6 | Ensure limit ad tracking is enabled                | L1    | Configuration Profile: `com.apple.AdLib` > `forceLimitAdTracking = true`                                                | [ ]    |
| 2.5.7 | Ensure Gatekeeper is enabled                       | L1    | Configuration Profile: `com.apple.systempolicy.control` > `AllowIdentifiedDevelopers = true`, `EnableAssessment = true` | [ ]    |

### 2.6 Apple ID & iCloud

| #     | CIS Control                                                    | Level | Jamf Implementation                                                    | Status |
| ----- | -------------------------------------------------------------- | ----- | ---------------------------------------------------------------------- | ------ |
| 2.6.1 | Ensure iCloud Drive is disabled (if not corporate-approved)    | L2    | Configuration Profile: Restrictions > `allowCloudDocumentSync = false` | [ ]    |
| 2.6.2 | Ensure iCloud Keychain is disabled (if not corporate-approved) | L2    | Configuration Profile: Restrictions > `allowCloudKeychainSync = false` | [ ]    |

## 3. Logging and Auditing

| #   | CIS Control                                         | Level | Jamf Implementation                                                            | Status |
| --- | --------------------------------------------------- | ----- | ------------------------------------------------------------------------------ | ------ |
| 3.1 | Ensure security auditing is enabled                 | L1    | Script/policy: verify `launchctl list com.apple.auditd` returns active         | [ ]    |
| 3.2 | Ensure security auditing flags are configured       | L2    | Script/policy: set audit flags in `/etc/security/audit_control`                | [ ]    |
| 3.3 | Ensure install.log is retained for 365 or more days | L1    | Configuration Profile or script: set `ttl` in `/etc/asl/com.apple.install`     | [ ]    |
| 3.4 | Ensure access to audit records is controlled        | L2    | Script: verify `/var/audit` permissions are `440` owned by `root:wheel`        | [ ]    |
| 3.5 | Ensure firewall logging is enabled                  | L2    | Configuration Profile: `com.apple.security.firewall` > `LoggingEnabled = true` | [ ]    |

## 4. Network Configurations

| #   | CIS Control                                     | Level | Jamf Implementation                                                                   | Status |
| --- | ----------------------------------------------- | ----- | ------------------------------------------------------------------------------------- | ------ |
| 4.1 | Ensure Bonjour advertising services is disabled | L2    | Configuration Profile: `com.apple.mDNSResponder` > `NoMulticastAdvertisements = true` | [ ]    |
| 4.2 | Ensure HTTP server is disabled                  | L1    | Script/policy: `launchctl disable system/org.apache.httpd`                            | [ ]    |
| 4.3 | Ensure NFS server is disabled                   | L1    | Script/policy: verify `/etc/exports` does not exist or `nfsd` is disabled             | [ ]    |

## 5. System Access, Authentication, and Authorization

| #    | CIS Control                                                              | Level | Jamf Implementation                                                                                           | Status |
| ---- | ------------------------------------------------------------------------ | ----- | ------------------------------------------------------------------------------------------------------------- | ------ |
| 5.1  | Ensure login window displays as name and password                        | L1    | Configuration Profile: `com.apple.loginwindow` > `SHOWFULLNAME = true`                                        | [ ]    |
| 5.2  | Ensure password hints are disabled                                       | L1    | Configuration Profile: `com.apple.loginwindow` > `RetriesUntilHint = 0`                                       | [ ]    |
| 5.3  | Ensure guest account is disabled                                         | L1    | Configuration Profile: `com.apple.loginwindow` > `GuestEnabled = false`                                       | [ ]    |
| 5.4  | Ensure guest access to shared folders is disabled                        | L1    | Configuration Profile: `com.apple.AppleFileServer` > `guestAccess = false`                                    | [ ]    |
| 5.5  | Ensure automatic login is disabled                                       | L1    | Configuration Profile: `com.apple.loginwindow` > `com.apple.login.mcx.DisableAutoLoginClient = true`          | [ ]    |
| 5.6  | Ensure a password is required to wake the computer                       | L1    | Configuration Profile: `com.apple.screensaver` > `askForPassword = 1`, `askForPasswordDelay = 5`              | [ ]    |
| 5.7  | Ensure an administrator password is required for system-wide preferences | L1    | Script: verify `authorizationdb` requires admin for system preferences                                        | [ ]    |
| 5.8  | Ensure a custom message for the login screen is set                      | L2    | Configuration Profile: `com.apple.loginwindow` > `LoginwindowText = "This device is managed by Tillster IT."` | [ ]    |
| 5.9  | Ensure password age is configured                                        | L1    | Configuration Profile: Passcode payload > `maxPINAgeInDays = 90` (or per policy)                              | [ ]    |
| 5.10 | Ensure password history is configured                                    | L1    | Configuration Profile: Passcode payload > `pinHistory = 15`                                                   | [ ]    |
| 5.11 | Ensure password minimum length is configured                             | L1    | Configuration Profile: Passcode payload > `minLength = 12`                                                    | [ ]    |
| 5.12 | Ensure complex password is required                                      | L1    | Configuration Profile: Passcode payload > `requireAlphanumeric = true`, `minComplexChars = 1`                 | [ ]    |

## 6. User Environment

| #   | CIS Control                                                  | Level | Jamf Implementation                                                         | Status |
| --- | ------------------------------------------------------------ | ----- | --------------------------------------------------------------------------- | ------ |
| 6.1 | Ensure home folders are secure                               | L1    | Script/policy: `chmod 700 /Users/<username>` for each user                  | [ ]    |
| 6.2 | Ensure show all filename extensions is enabled               | L1    | Configuration Profile: `NSGlobalDomain` > `AppleShowAllExtensions = true`   | [ ]    |
| 6.3 | Ensure automatic opening of safe files in Safari is disabled | L1    | Configuration Profile: `com.apple.Safari` > `AutoOpenSafeDownloads = false` | [ ]    |

---

## Implementation Priority

**Phase 1 (Week 1-2):** Items 1.x (updates), 2.5.1 (FileVault), 2.5.3-4 (firewall), 5.1-5.6 (auth)
**Phase 2 (Week 3-4):** Items 2.4.x (sharing), 5.7-5.12 (passwords), 3.x (logging)
**Phase 3 (Month 2):** Items 2.1-2.3, 4.x (network), 6.x (user env), remaining L2 controls

## Verification

- Use `inventory-audit.sh` for automated posture checks
- Jamf Smart Groups to identify non-compliant devices
- Quarterly manual audit of a sample set against this checklist
- Map findings to Jamf compliance reports for executive dashboards
