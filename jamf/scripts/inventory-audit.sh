#!/bin/bash
###############################################################################
# inventory-audit.sh
# Collects comprehensive hardware, software, and security posture data from
# a macOS device and outputs structured JSON for ingestion by inventory or
# SIEM systems.
#
# Deploy via: Jamf Pro Policy (recurring check-in, e.g., weekly)
# Output: JSON to stdout and /var/log/tillster/inventory-audit.json
# Logging: /var/log/tillster/inventory-audit.log
#
# Exit Codes:
#   0 - Audit completed successfully
#   1 - Error during audit
#   2 - Partial audit (some data unavailable)
#
# Author: Athanasius Wahbah <wahbah@me.com>
###############################################################################

set -uo pipefail

# ---------- Configuration ----------
LOG_DIR="/var/log/tillster"
LOG_FILE="${LOG_DIR}/inventory-audit.log"
OUTPUT_FILE="${LOG_DIR}/inventory-audit.json"
WARNINGS=0

# ---------- Logging setup ----------
mkdir -p "${LOG_DIR}"

log() {
	local level="$1"
	shift
	echo "$(date -u '+%Y-%m-%dT%H:%M:%SZ') [${level}] inventory-audit: $*" >>"${LOG_FILE}"
}

log "INFO" "=== Inventory audit started ==="

# ---------- Helper: safe command execution ----------
safe_cmd() {
	local result
	result=$(eval "$1" 2>/dev/null) || result="${2:-unknown}"
	echo "${result}"
}

# ---------- Hardware information ----------
log "INFO" "Collecting hardware information..."
SERIAL_NUMBER=$(safe_cmd "ioreg -l | grep IOPlatformSerialNumber | awk '{print \$4}' | tr -d '\"'" "unknown")
HARDWARE_MODEL=$(safe_cmd "sysctl -n hw.model" "unknown")
MODEL_NAME=$(safe_cmd "system_profiler SPHardwareDataType 2>/dev/null | awk -F': ' '/Model Name/{print \$2}'" "unknown")
CPU_TYPE=$(safe_cmd "sysctl -n machdep.cpu.brand_string" "unknown")
CPU_CORES=$(safe_cmd "sysctl -n hw.ncpu" "0")
TOTAL_RAM_BYTES=$(safe_cmd "sysctl -n hw.memsize" "0")
TOTAL_RAM_GB=$((TOTAL_RAM_BYTES / 1073741824))

# Disk info
DISK_SIZE=$(safe_cmd "diskutil info disk0 2>/dev/null | awk -F': ' '/Disk Size/{print \$2}' | awk '{print \$1, \$2}'" "unknown")
FREE_SPACE=$(safe_cmd "df -H / 2>/dev/null | awk 'NR==2{print \$4}'" "unknown")

# ---------- OS information ----------
log "INFO" "Collecting OS information..."
OS_VERSION=$(safe_cmd "sw_vers -productVersion" "unknown")
OS_BUILD=$(safe_cmd "sw_vers -buildVersion" "unknown")
OS_NAME=$(safe_cmd "sw_vers -productName" "macOS")

# ---------- Network ----------
log "INFO" "Collecting network information..."
HOSTNAME=$(hostname)
COMPUTER_NAME=$(safe_cmd "scutil --get ComputerName" "${HOSTNAME}")
LOCAL_IP=$(safe_cmd "ipconfig getifaddr en0" "unknown")
MAC_ADDRESS=$(safe_cmd "ifconfig en0 2>/dev/null | awk '/ether/{print \$2}'" "unknown")

# ---------- Security posture ----------
log "INFO" "Collecting security posture..."

# FileVault
FV_STATUS=$(safe_cmd "fdesetup status 2>/dev/null | head -1" "unknown")
if echo "${FV_STATUS}" | grep -q "On"; then
	FILEVAULT_ENABLED="true"
else
	FILEVAULT_ENABLED="false"
fi

# Firewall
FW_STATUS=$(safe_cmd "/usr/libexec/ApplicationFirewall/socketfilterfw --getglobalstate 2>/dev/null" "unknown")
if echo "${FW_STATUS}" | grep -q "enabled"; then
	FIREWALL_ENABLED="true"
else
	FIREWALL_ENABLED="false"
fi

# SIP (System Integrity Protection)
SIP_STATUS=$(safe_cmd "csrutil status 2>/dev/null" "unknown")
if echo "${SIP_STATUS}" | grep -q "enabled"; then
	SIP_ENABLED="true"
else
	SIP_ENABLED="false"
fi

# Gatekeeper
GK_STATUS=$(safe_cmd "spctl --status 2>/dev/null" "unknown")
if echo "${GK_STATUS}" | grep -q "assessments enabled"; then
	GATEKEEPER_ENABLED="true"
else
	GATEKEEPER_ENABLED="false"
fi

# Remote Login (SSH)
SSH_STATUS=$(safe_cmd "systemsetup -getremotelogin 2>/dev/null" "unknown")
if echo "${SSH_STATUS}" | grep -qi "on"; then
	SSH_ENABLED="true"
else
	SSH_ENABLED="false"
fi

# XProtect version
XPROTECT_VERSION=$(safe_cmd "system_profiler SPInstallHistoryDataType 2>/dev/null | grep -A1 'XProtect' | tail -1 | awk -F': ' '{print \$2}'" "unknown")

# ---------- Installed applications ----------
log "INFO" "Collecting installed applications..."
APPS_JSON=$(system_profiler SPApplicationsDataType -json 2>/dev/null |
	/usr/bin/python3 -c "
import sys, json
try:
    data = json.load(sys.stdin)
    apps = data.get('SPApplicationsDataType', [])
    result = []
    for app in apps:
        name = app.get('_name', 'Unknown')
        version = app.get('version', 'Unknown')
        path = app.get('path', 'Unknown')
        result.append({'name': name, 'version': version, 'path': path})
    # Sort by name and limit to keep output manageable
    result.sort(key=lambda x: x['name'].lower())
    print(json.dumps(result))
except Exception as e:
    print('[]')
" 2>/dev/null || echo "[]")

# ---------- Last reboot ----------
LAST_BOOT=$(safe_cmd "sysctl -n kern.boottime | awk -F'[= ,]' '{print \$6}'" "0")
CURRENT_TIME=$(date +%s)
UPTIME_DAYS=$(((CURRENT_TIME - LAST_BOOT) / 86400))

# ---------- Build JSON output ----------
log "INFO" "Building JSON output..."

AUDIT_JSON=$(/usr/bin/python3 -c "
import json, sys
from datetime import datetime

audit = {
    'audit_timestamp': '$(date -u '+%Y-%m-%dT%H:%M:%SZ')',
    'device': {
        'serial_number': '${SERIAL_NUMBER}',
        'computer_name': '${COMPUTER_NAME}',
        'hostname': '${HOSTNAME}',
        'hardware_model': '${HARDWARE_MODEL}',
        'model_name': '${MODEL_NAME}',
        'cpu': '${CPU_TYPE}',
        'cpu_cores': ${CPU_CORES},
        'ram_gb': ${TOTAL_RAM_GB},
        'disk_size': '${DISK_SIZE}',
        'free_space': '${FREE_SPACE}'
    },
    'os': {
        'name': '${OS_NAME}',
        'version': '${OS_VERSION}',
        'build': '${OS_BUILD}'
    },
    'network': {
        'local_ip': '${LOCAL_IP}',
        'mac_address': '${MAC_ADDRESS}'
    },
    'security': {
        'filevault_enabled': ${FILEVAULT_ENABLED},
        'firewall_enabled': ${FIREWALL_ENABLED},
        'sip_enabled': ${SIP_ENABLED},
        'gatekeeper_enabled': ${GATEKEEPER_ENABLED},
        'ssh_enabled': ${SSH_ENABLED},
        'xprotect_version': '${XPROTECT_VERSION}'
    },
    'uptime_days': ${UPTIME_DAYS},
    'applications': ${APPS_JSON}
}

print(json.dumps(audit, indent=2))
" 2>/dev/null)

if [[ -z "${AUDIT_JSON}" ]]; then
	log "ERROR" "Failed to build JSON output"
	exit 1
fi

# Write to file and stdout
echo "${AUDIT_JSON}" >"${OUTPUT_FILE}"
echo "${AUDIT_JSON}"

log "INFO" "Audit output written to ${OUTPUT_FILE}"
log "INFO" "=== Inventory audit complete ==="

if [[ ${WARNINGS} -gt 0 ]]; then
	exit 2
fi
exit 0
