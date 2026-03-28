#!/bin/bash
###############################################################################
# ea-last-reboot.sh
# Jamf Pro Extension Attribute: Days Since Last Reboot
# Reports the number of days since the device was last rebooted.
# Useful for compliance policies that require periodic reboots.
#
# EA Configuration:
#   Data Type: Integer
#   Input Type: Script
#
# Author: Athanasius Wahbah <wahbah@me.com>
###############################################################################

# Get the boot time epoch from sysctl
BOOT_EPOCH=$(sysctl -n kern.boottime 2>/dev/null | awk -F'[= ,]' '{print $6}')

if [[ -z "${BOOT_EPOCH}" || "${BOOT_EPOCH}" -eq 0 ]]; then
	echo "<result>-1</result>"
	exit 0
fi

CURRENT_EPOCH=$(date +%s)
DAYS_SINCE_REBOOT=$(((CURRENT_EPOCH - BOOT_EPOCH) / 86400))

echo "<result>${DAYS_SINCE_REBOOT}</result>"
exit 0
