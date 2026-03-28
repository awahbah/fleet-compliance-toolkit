#!/bin/bash
###############################################################################
# onboard-device.sh
# Zero-touch macOS onboarding script for Jamf Pro.
# Sets computer name, configures local admin, installs core apps, enrolls
# in FileVault, and sends a completion notification.
#
# Deploy via: Jamf Pro Policy (Enrollment trigger or custom trigger)
# Parameters:
#   $4 - Department code (e.g., "ENG", "MKT", "IT", "OPS")
#   $5 - Asset tag number (e.g., "00142")
#   $6 - Local admin username (default: "tilladmin")
#
# Logging: /var/log/tillster/onboard-device.log
#
# Exit Codes:
#   0 - Onboarding completed successfully
#   1 - Critical error during onboarding
#   2 - Partial success (non-critical steps failed)
#
# Author: Athanasius Wahbah <wahbah@me.com>
###############################################################################

set -uo pipefail

# ---------- Configuration ----------
LOG_DIR="/var/log/tillster"
LOG_FILE="${LOG_DIR}/onboard-device.log"
DEPT_CODE="${4:-GEN}"
ASSET_TAG="${5:-00000}"
LOCAL_ADMIN_USER="${6:-tilladmin}"
COMPUTER_NAME_PREFIX="TILL-MAC"
WARNINGS=0

# Core app install policies (Jamf policy custom triggers)
CORE_POLICIES=(
	"install-chrome"
	"install-slack"
	"install-zoom"
	"install-1password"
	"install-crowdstrike"
)

# ---------- Logging setup ----------
mkdir -p "${LOG_DIR}"

log() {
	local level="$1"
	shift
	echo "$(date -u '+%Y-%m-%dT%H:%M:%SZ') [${level}] onboard-device: $*" | tee -a "${LOG_FILE}"
}

log "INFO" "========================================"
log "INFO" "=== macOS device onboarding started ===="
log "INFO" "========================================"
log "INFO" "Department: ${DEPT_CODE}"
log "INFO" "Asset tag: ${ASSET_TAG}"

# ---------- Preflight ----------
if [[ $(id -u) -ne 0 ]]; then
	log "ERROR" "Script must run as root"
	exit 1
fi

if ! command -v jamf &>/dev/null; then
	log "ERROR" "Jamf binary not found. Is the device enrolled?"
	exit 1
fi

# ---------- Step 1: Set computer name ----------
log "INFO" "[1/5] Setting computer name..."
SERIAL=$(ioreg -l | grep IOPlatformSerialNumber | awk '{print $4}' | tr -d '"')
COMPUTER_NAME="${COMPUTER_NAME_PREFIX}-${DEPT_CODE}-${ASSET_TAG}"

scutil --set ComputerName "${COMPUTER_NAME}"
scutil --set HostName "${COMPUTER_NAME}"
scutil --set LocalHostName "${COMPUTER_NAME}"
dscacheutil -flushcache

log "INFO" "Computer name set to: ${COMPUTER_NAME}"
log "INFO" "Serial number: ${SERIAL}"

# Update Jamf inventory with new name
jamf setComputerName -name "${COMPUTER_NAME}" 2>&1 | while read -r line; do
	log "INFO" "jamf: ${line}"
done

# ---------- Step 2: Configure local admin account ----------
log "INFO" "[2/5] Configuring local admin account..."

if id "${LOCAL_ADMIN_USER}" &>/dev/null; then
	log "INFO" "Local admin account '${LOCAL_ADMIN_USER}' already exists."
else
	log "INFO" "Creating local admin account '${LOCAL_ADMIN_USER}'..."

	# Generate a random password (will be rotated by LAPS or Jamf Connect)
	TEMP_PASSWORD=$(openssl rand -base64 24 | tr -dc 'A-Za-z0-9' | head -c 20)

	sysadminctl -addUser "${LOCAL_ADMIN_USER}" \
		-fullName "Tillster IT Admin" \
		-password "${TEMP_PASSWORD}" \
		-admin 2>&1 | while read -r line; do
		log "INFO" "sysadminctl: ${line}"
	done

	if id "${LOCAL_ADMIN_USER}" &>/dev/null; then
		log "INFO" "Local admin account created successfully."
		# Hide the account from the login window
		dscl . create "/Users/${LOCAL_ADMIN_USER}" IsHidden 1
		log "INFO" "Account hidden from login window."
	else
		log "ERROR" "Failed to create local admin account."
		WARNINGS=$((WARNINGS + 1))
	fi

	# Clear the password variable
	unset TEMP_PASSWORD
fi

# ---------- Step 3: Install core applications ----------
log "INFO" "[3/5] Installing core applications..."

for policy_trigger in "${CORE_POLICIES[@]}"; do
	log "INFO" "Running Jamf policy: ${policy_trigger}"
	if jamf policy -event "${policy_trigger}" 2>&1 | while read -r line; do
		log "INFO" "jamf (${policy_trigger}): ${line}"
	done; then
		log "INFO" "Policy '${policy_trigger}' completed successfully."
	else
		log "WARN" "Policy '${policy_trigger}' failed or not available. Continuing."
		WARNINGS=$((WARNINGS + 1))
	fi
done

# ---------- Step 4: FileVault enrollment ----------
log "INFO" "[4/5] Configuring FileVault enrollment..."

FV_STATUS=$(fdesetup status 2>&1)
if echo "${FV_STATUS}" | grep -q "FileVault is On."; then
	log "INFO" "FileVault is already enabled."
else
	log "INFO" "Configuring FileVault deferred enablement..."
	fdesetup enable -defer /Library/Preferences/com.apple.fdesetup.plist \
		-forceatlogin 0 -dontaskatlogout 2>&1 | while read -r line; do
		log "INFO" "fdesetup: ${line}"
	done

	if [[ ${PIPESTATUS[0]} -eq 0 ]]; then
		log "INFO" "FileVault deferred enablement configured."
	else
		log "WARN" "FileVault configuration may have failed. Will retry via policy."
		WARNINGS=$((WARNINGS + 1))
	fi
fi

# ---------- Step 5: Final inventory update and notification ----------
log "INFO" "[5/5] Finalizing onboarding..."

# Run a full Jamf recon to update inventory
log "INFO" "Running Jamf inventory update..."
jamf recon 2>&1 | while read -r line; do
	log "INFO" "jamf recon: ${line}"
done

# Configure basic power settings
log "INFO" "Configuring power management..."
pmset -a displaysleep 15 2>/dev/null || true
pmset -a sleep 30 2>/dev/null || true
pmset -a disksleep 10 2>/dev/null || true
pmset -c powernap 1 2>/dev/null || true

# Enable firewall
/usr/libexec/ApplicationFirewall/socketfilterfw --setglobalstate on 2>/dev/null || true
log "INFO" "Firewall enabled."

# Enable automatic updates
defaults write /Library/Preferences/com.apple.SoftwareUpdate AutomaticCheckEnabled -bool true
defaults write /Library/Preferences/com.apple.SoftwareUpdate AutomaticDownload -bool true
defaults write /Library/Preferences/com.apple.SoftwareUpdate CriticalUpdateInstall -bool true
log "INFO" "Automatic software updates configured."

# Send completion notification to user
CURRENT_USER=$(stat -f "%Su" /dev/console 2>/dev/null || echo "")
if [[ -n "${CURRENT_USER}" && "${CURRENT_USER}" != "root" && "${CURRENT_USER}" != "loginwindow" ]]; then
	/usr/bin/osascript -e "display notification \"Your Mac (${COMPUTER_NAME}) has been configured by IT. You may need to restart to complete disk encryption setup.\" with title \"Welcome to Tillster\" subtitle \"Device Setup Complete\"" 2>/dev/null || true
	log "INFO" "Completion notification sent to user ${CURRENT_USER}."
fi

# ---------- Summary ----------
log "INFO" "========================================"
log "INFO" "Onboarding Summary"
log "INFO" "  Computer Name: ${COMPUTER_NAME}"
log "INFO" "  Serial: ${SERIAL}"
log "INFO" "  Department: ${DEPT_CODE}"
log "INFO" "  Asset Tag: ${ASSET_TAG}"
log "INFO" "  Warnings: ${WARNINGS}"
log "INFO" "========================================"

if [[ ${WARNINGS} -gt 0 ]]; then
	log "WARN" "Onboarding completed with ${WARNINGS} warning(s). Review log."
	exit 2
fi

log "INFO" "=== macOS device onboarding complete ==="
exit 0
