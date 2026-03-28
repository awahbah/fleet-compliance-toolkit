#!/bin/bash
###############################################################################
# enforce-filevault.sh
# Enforces FileVault 2 disk encryption on macOS.
# Checks current status, enables if inactive, and escrows the recovery key
# to Jamf Pro via the management framework.
#
# Deploy via: Jamf Pro Policy (recurring check-in or custom trigger)
# Requires: Bootstrap Token escrowed, MDM profile approved
# Logging: /var/log/tillster/enforce-filevault.log
#
# Exit Codes:
#   0 - FileVault already enabled or successfully enabled
#   1 - Error occurred during enforcement
#   2 - Pending (FileVault encryption in progress)
#
# Author: Athanasius Wahbah <wahbah@me.com>
###############################################################################

set -euo pipefail

# ---------- Configuration ----------
LOG_DIR="/var/log/tillster"
LOG_FILE="${LOG_DIR}/enforce-filevault.log"
FILEVAULT_PLIST="/Library/Preferences/com.apple.fdesetup.plist"

# ---------- Logging setup ----------
mkdir -p "${LOG_DIR}"

log() {
	local level="$1"
	shift
	echo "$(date -u '+%Y-%m-%dT%H:%M:%SZ') [${level}] enforce-filevault: $*" | tee -a "${LOG_FILE}"
}

log "INFO" "=== FileVault enforcement started ==="

# ---------- Preflight checks ----------
if [[ $(id -u) -ne 0 ]]; then
	log "ERROR" "Script must run as root"
	exit 1
fi

# Verify macOS (not applicable to other platforms)
OS_TYPE=$(uname -s)
if [[ "${OS_TYPE}" != "Darwin" ]]; then
	log "ERROR" "Not a macOS device (${OS_TYPE}). Exiting."
	exit 1
fi

# ---------- Check FileVault status ----------
FV_STATUS=$(fdesetup status 2>&1)
log "INFO" "FileVault status: ${FV_STATUS}"

if echo "${FV_STATUS}" | grep -q "FileVault is On."; then
	log "INFO" "FileVault is already enabled and active."

	# Ensure recovery key is escrowed to Jamf
	if command -v jamf &>/dev/null; then
		log "INFO" "Validating recovery key escrow with Jamf..."
		# Redirect the existing key to Jamf if not already escrowed
		if fdesetup validaterecovery 2>&1 | grep -q "true"; then
			log "INFO" "Recovery key is valid. Sending escrow to Jamf."
			jamf recon 2>&1 | while read -r line; do log "INFO" "jamf recon: ${line}"; done
		else
			log "WARN" "Recovery key validation failed. Issuing new recovery key."
			fdesetup changerecovery -personal -outputplist 2>&1 | tee -a "${LOG_FILE}"
			jamf recon 2>&1 | while read -r line; do log "INFO" "jamf recon: ${line}"; done
		fi
	fi

	log "INFO" "=== FileVault enforcement complete (already enabled) ==="
	exit 0
fi

if echo "${FV_STATUS}" | grep -q "Encryption in progress"; then
	log "INFO" "FileVault encryption is currently in progress."
	PERCENT=$(fdesetup status 2>&1 | grep -o '[0-9]*%' || echo "unknown")
	log "INFO" "Encryption progress: ${PERCENT}"
	log "INFO" "=== FileVault enforcement complete (in progress) ==="
	exit 2
fi

if echo "${FV_STATUS}" | grep -q "Decryption in progress"; then
	log "ERROR" "FileVault decryption is in progress. Cannot enable."
	exit 1
fi

# ---------- Enable FileVault ----------
log "INFO" "FileVault is not enabled. Initiating enablement."

# Get the currently logged-in user (skip loginwindow and root)
CURRENT_USER=$(stat -f "%Su" /dev/console 2>/dev/null || echo "")
if [[ -z "${CURRENT_USER}" || "${CURRENT_USER}" == "root" || "${CURRENT_USER}" == "loginwindow" ]]; then
	log "ERROR" "No valid user logged in. FileVault requires an authenticated user. Deferring."
	exit 1
fi

log "INFO" "Current console user: ${CURRENT_USER}"
CURRENT_USER_UID=$(id -u "${CURRENT_USER}" 2>/dev/null || echo "0")

# Check if the user is a FileVault-enabled user (has a SecureToken)
if sysadminctl -secureTokenStatus "${CURRENT_USER}" 2>&1 | grep -q "ENABLED"; then
	log "INFO" "User ${CURRENT_USER} has a SecureToken."
else
	log "WARN" "User ${CURRENT_USER} does NOT have a SecureToken. Attempting enablement anyway (Bootstrap Token may handle this)."
fi

# Use Jamf MDM command to enable FileVault (preferred method)
if command -v jamf &>/dev/null; then
	log "INFO" "Issuing FileVault enablement via Jamf management framework..."

	# Create a deferral-free enablement via profiles/MDM
	# The preferred approach is to use a Jamf policy with FileVault payload,
	# but this script acts as a fallback enforcement mechanism.
	fdesetup enable -defer "${FILEVAULT_PLIST}" -forceatlogin 0 -dontaskatlogout 2>&1 | while read -r line; do
		log "INFO" "fdesetup: ${line}"
	done

	ENABLE_RESULT=$?
	if [[ ${ENABLE_RESULT} -eq 0 ]]; then
		log "INFO" "FileVault deferred enablement configured. Will activate at next login/logout."

		# Notify the user
		/usr/bin/osascript -e "display notification \"FileVault disk encryption will be enabled at your next login. Please restart when convenient.\" with title \"IT Security\" subtitle \"Disk Encryption Required\"" 2>/dev/null || true

		# Trigger Jamf recon to update inventory
		jamf recon 2>&1 | while read -r line; do log "INFO" "jamf recon: ${line}"; done

		log "INFO" "=== FileVault enforcement complete (deferred enablement) ==="
		exit 0
	else
		log "ERROR" "fdesetup enable failed with exit code ${ENABLE_RESULT}"
		exit 1
	fi
else
	log "ERROR" "Jamf binary not found. Cannot manage FileVault escrow without MDM."
	exit 1
fi
