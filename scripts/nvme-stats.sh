#!/usr/bin/env bash
set -euo pipefail

DIR="/home/homelab/ansible-lab/deployed-apps/homepage/public-metrics"
mkdir -p "$DIR"
OUT="$DIR/nvme-stats.json"
TMP="${OUT}.tmp"

ONBOARD_TEMP="null"
for d in /sys/class/hwmon/hwmon*; do
if [ "$(cat "$d/name" 2>/dev/null || true)" = "nvme" ]; then
RAW=$(cat "$d/temp1_input" 2>/dev/null || true)
if [ -n "$RAW" ]; then
  ONBOARD_TEMP=$(awk "BEGIN {printf \"%.1f\", $RAW/1000}")
fi
break
fi
done

ONBOARD_SPACE=$(df -BG / | awk 'NR==2 {gsub(/G/,"",$3); print $3 "/" $2}')

HDD_DEV=$(ls -1 /dev/disk/by-id/ 2>/dev/null | grep -E 'ata-WDC_WD10SPZX|wwn-' | grep -v -- '-part' | head -n1 || true)
if [ -n "$HDD_DEV" ]; then
HDD_DEV="/dev/disk/by-id/$HDD_DEV"
elif [ -b /dev/sda ]; then
HDD_DEV="/dev/sda"
else
HDD_DEV=""
fi

HDD_TEMP="null"
HDD_HEALTH="Offline"
HDD_SPACE="Offline"

if [ -n "$HDD_DEV" ] && [ -e "$HDD_DEV" ]; then
SMART_OUT=$(smartctl -d sat -n standby -A -H "$HDD_DEV" 2>/dev/null || smartctl -d auto -n standby -A -H "$HDD_DEV" 2>/dev/null || true)
if printf '%s\n' "$SMART_OUT" | grep -q "STANDBY"; then
HDD_HEALTH="STANDBY"
if [ -f "$OUT" ]; then
  PREV_TEMP=$(python3 - <<PY 2>/dev/null || true
import json
try:
d = json.load(open("$OUT"))
v = d.get("hdd_temp", d.get("usb_temp"))
if isinstance(v, (int, float)):
    print(v)
except Exception:
pass
PY
)
  [ -n "${PREV_TEMP:-}" ] && HDD_TEMP="$PREV_TEMP"
fi
else
T=$(printf '%s\n' "$SMART_OUT" | awk '/Temperature_Celsius/ {print $10; exit}')
[ -n "$T" ] && HDD_TEMP="$T"
H=$(printf '%s\n' "$SMART_OUT" | awk -F': ' '/SMART overall-health/ {print $2; exit}')
[ -n "$H" ] && HDD_HEALTH="${H:-PASSED}"
fi
fi

if mountpoint -q /mnt/storage; then
HDD_SPACE=$(df -BG /mnt/storage | awk 'NR==2 {gsub(/G/,"",$3); print $3 "/" $2}')
fi

HDD_STATUS="OFF"
if [ "${HDD_HEALTH:-Offline}" = "PASSED" ]; then
  if [ "${HDD_POWER:-ACTIVE}" = "STANDBY" ]; then
    HDD_STATUS="OK (SBY)"
  else
    HDD_STATUS="OK"
  fi
elif [ "${HDD_HEALTH:-Offline}" = "STANDBY" ]; then
  HDD_STATUS="SBY"
elif [ "${HDD_HEALTH:-Offline}" != "Offline" ]; then
  HDD_STATUS="WARN"
fi

cat <<JSON > "$TMP"
{
"onboard_temp": $ONBOARD_TEMP,
"onboard_space": "$ONBOARD_SPACE",
"hdd_temp": $HDD_TEMP,
"hdd_space": "$HDD_SPACE",
"hdd_health": "$HDD_HEALTH",
  "hdd_status": "$HDD_STATUS"
}
JSON
mv "$TMP" "$OUT"
