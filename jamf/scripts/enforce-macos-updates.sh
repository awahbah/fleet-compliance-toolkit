#!/bin/bash
###############################################################################
# enforce-macos-updates.sh
# Enforces macOS software updates by checking the current version against a
# minimum required version, managing user deferrals, and forcing install
# when deferrals are exhausted.
#
# Deploy via: Jamf Pro Policy (recurring check-in, e.g., daily)
# Parameters:
#   $4 - Minimum required macOS version (e.g., "14.4.1")
#   $5 - Maximum allowed deferrals (default: 5)
#   $6 - Deferral counter plist path (optional)
#
# Logging: /var/log/tillster/enforce-macos-updates.log
#
# Exit Codes:
#   0 - System is compliant or update initiated
#   1 - Error
#   2 - User deferred the update
#
# Author: Athanasius Wahbah <wahbah@me.com>
###############################################################################

set -euo pipefail

# ---------- Configuration ----------
LOG_DIR="/var/log/tillster"
LOG_FILE="${LOG_DIR}/enforce-macos-updates.log"
MIN_OS_VERSION="${4:-14.4.1}"
MAX_DEFERRALS="${5:-5}"
DEFERRAL_PLIST="${6:-/Library/Preferences/com.tillster.update-deferral.plist}"

# ---------- Logging setup ----------
mkdir -p "${LOG_DIR}"

log() {
	local level="$1"
	shift
	echo "$(date -u '+%Y-%m-%dT%H:%M:%SZ') [${level}] enforce-macos-updates: $*" | tee -a "${LOG_FILE}"
}

log "INFO" "=== macOS update enforcement started ==="
log "INFO" "Minimum required version: ${MIN_OS_VERSION}"
log "INFO" "Maximum deferrals: ${MAX_DEFERRALS}"

# ---------- Preflight ----------
if [[ $(id -u) -ne 0 ]]; then
	log "ERROR" "Script must run as root"
	exit 1
fi

# ---------- Version comparison ----------
# Returns 0 if $1 >= $2, 1 otherwise
version_gte() {
	# Use sort -V for version comparison
	local highest
	highest=$(printf '%s\n%s' "$1" "$2" | sort -V | tail -n1)
	[[ "$1" == "${highest}" ]]
}

CURRENT_VERSION=$(sw_vers -productVersion)
log "INFO" "Current macOS version: ${CURRENT_VERSION}"

if version_gte "${CURRENT_VERSION}" "${MIN_OS_VERSION}"; then
	log "INFO" "System is compliant (${CURRENT_VERSION} >= ${MIN_OS_VERSION})."
	# Reset deferral counter since we're compliant
	defaults delete "${DEFERRAL_PLIST}" deferralCount 2>/dev/null || true
	log "INFO" "=== macOS update enforcement complete (compliant) ==="
	exit 0
fi

log "WARN" "System is NOT compliant (${CURRENT_VERSION} < ${MIN_OS_VERSION})."

# ---------- Deferral management ----------
CURRENT_DEFERRALS=$(defaults read "${DEFERRAL_PLIST}" deferralCount 2>/dev/null || echo "0")
log "INFO" "Current deferral count: ${CURRENT_DEFERRALS}/${MAX_DEFERRALS}"

REMAINING=$((MAX_DEFERRALS - CURRENT_DEFERRALS))

# Get the logged-in user for notifications
CURRENT_USER=$(stat -f "%Su" /dev/console 2>/dev/null || echo "")

if [[ ${REMAINING} -gt 0 && -n "${CURRENT_USER}" && "${CURRENT_USER}" != "root" && "${CURRENT_USER}" != "loginwindow" ]]; then
	# Offer deferral to the user
	log "INFO" "Offering deferral to user ${CURRENT_USER} (${REMAINING} remaining)."

	DIALOG_RESULT=$(
		/usr/bin/osascript <<APPLESCRIPT 2>/dev/null || echo "deferred"
        set theResult to button returned of (display dialog "A required macOS update is available.

Your Mac is running macOS ${CURRENT_VERSION}, but version ${MIN_OS_VERSION} or later is required by IT policy.

You have ${REMAINING} deferral(s) remaining before the update is installed automatically.

Would you like to update now or defer?" ¬
            buttons {"Defer", "Update Now"} ¬
            default button "Update Now" ¬
            with title "IT Security - Required macOS Update" ¬
            with icon caution ¬
            giving up after 300)
APPLESCRIPT
	)

	if [[ "${DIALOG_RESULT}" == "Defer" || "${DIALOG_RESULT}" == "deferred" ]]; then
		NEW_COUNT=$((CURRENT_DEFERRALS + 1))
		defaults write "${DEFERRAL_PLIST}" deferralCount -int "${NEW_COUNT}"
		log "INFO" "User deferred update. Deferral count now: ${NEW_COUNT}/${MAX_DEFERRALS}"
		log "INFO" "=== macOS update enforcement complete (deferred) ==="
		exit 2
	fi

	log "INFO" "User chose to update now."
else
	if [[ ${REMAINING} -le 0 ]]; then
		log "WARN" "Deferrals exhausted. Forcing update."
		# Notify user that update is mandatory
		if [[ -n "${CURRENT_USER}" && "${CURRENT_USER}" != "root" && "${CURRENT_USER}" != "loginwindow" ]]; then
			/usr/bin/osascript -e "display notification \"Your macOS update deferrals have been exhausted. The update will begin shortly. Please save your work.\" with title \"IT Security\" subtitle \"Mandatory Update\"" 2>/dev/null || true
			# Give user 60 seconds to save work
			sleep 60
		fi
	fi
fi

# ---------- Download and install updates ----------
log "INFO" "Checking for available software updates..."

# List available updates
AVAILABLE_UPDATES=$(softwareupdate -l 2>&1)
log "INFO" "Available updates: ${AVAILABLE_UPDATES}"

if echo "${AVAILABLE_UPDATES}" | grep -q "No new software available"; then
	log "WARN" "No updates available from Apple. The required version may not be available for this hardware."
	log "INFO" "=== macOS update enforcement complete (no updates available) ==="
	exit 0
fi

# Download all available updates first
log "INFO" "Downloading available updates..."
softwareupdate --download --all 2>&1 | while read -r line; do
	log "INFO" "softwareupdate: ${line}"
done

# Install updates (--restart will reboot if needed)
log "INFO" "Installing updates with restart flag..."
softwareupdate --install --all --restart 2>&1 | while read -r line; do
	log "INFO" "softwareupdate: ${line}"
done

INSTALL_RESULT=${PIPESTATUS[0]}
if [[ ${INSTALL_RESULT} -eq 0 ]]; then
	# Reset deferral counter on successful install
	defaults delete "${DEFERRAL_PLIST}" deferralCount 2>/dev/null || true
	log "INFO" "Update installation initiated. System may restart."
	log "INFO" "=== macOS update enforcement complete (update installed) ==="
	exit 0
else
	log "ERROR" "softwareupdate failed with exit code ${INSTALL_RESULT}"
	exit 1
fi
