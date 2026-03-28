#!/bin/bash
###############################################################################
# ea-battery-health.sh
# Jamf Pro Extension Attribute: Battery Health Percentage
# Reports the maximum battery capacity as a percentage of the original
# design capacity. Returns "N/A" for desktops without batteries.
#
# EA Configuration:
#   Data Type: String
#   Input Type: Script
#
# Author: Athanasius Wahbah <wahbah@me.com>
###############################################################################

# Check if the device has a battery (skip desktops)
BATTERY_INFO=$(ioreg -r -c AppleSmartBattery 2>/dev/null)

if [[ -z "${BATTERY_INFO}" ]]; then
	echo "<result>N/A</result>"
	exit 0
fi

# Get current max capacity and design capacity
MAX_CAPACITY=$(echo "${BATTERY_INFO}" | grep '"MaxCapacity"' | awk '{print $3}')
DESIGN_CAPACITY=$(echo "${BATTERY_INFO}" | grep '"DesignCapacity"' | awk '{print $3}')

if [[ -z "${MAX_CAPACITY}" || -z "${DESIGN_CAPACITY}" || "${DESIGN_CAPACITY}" -eq 0 ]]; then
	echo "<result>Unknown</result>"
	exit 0
fi

# Calculate health percentage
HEALTH_PCT=$(((MAX_CAPACITY * 100) / DESIGN_CAPACITY))

# Get cycle count for additional context
CYCLE_COUNT=$(echo "${BATTERY_INFO}" | grep '"CycleCount"' | awk '{print $3}')

echo "<result>${HEALTH_PCT}% (${CYCLE_COUNT:-0} cycles)</result>"
exit 0
