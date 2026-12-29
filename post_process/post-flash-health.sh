#!/bin/bash
# Pass the host IP, or run with --device on the phone as root.
# No partition writes, retries, suspend or playback.
set -uo pipefail
if [[ ${1:-} != --device ]]; then
    exec ssh -o ConnectTimeout=10 "root@${1:-172.16.42.1}" bash -s -- --device < "$0"
fi
failed=0
check() {
    local label=$1
    shift
    if "$@"; then echo "PASS $label"; else echo "FAIL $label"; failed=1; fi
}
uname -a
check kernel test "$(uname -r)" = 7.4.0
uuid=$(findmnt -nro UUID /)
check uuid test -n "$uuid"
check root test "$uuid" = "$(cat /etc/armada-root-uuid)"
check cmdline grep -Fw "root=UUID=$uuid" /proc/cmdline
check primary grep -Fw nura.entry=0 /proc/cmdline
check modules test -L /lib
for m in ath12k ath12k_wifi7 uinput uhid; do check "$m" modprobe -n "$m"; done
check slot /usr/local/bin/qbootctl -h
check slot-service systemctl is-active qbootctl-meizu
check filesystem bash -o pipefail -c 'log=$(dmesg) && ! grep -Ei "EXT4-fs error|I/O error" <<< "$log"'
check services systemctl is-system-running
systemctl --failed --no-legend
check game-mode pgrep -x gamescope
check audio systemctl is-active meizu-audio-route
check cspl test -f /run/meizu-audio/verified
for amp in SPK RCV; do
    check "$amp DSP" bash -o pipefail -c "amixer -c MEIZU20 cget 'name=$amp DACPCM Source' | grep ': values=3$'"
    check "$amp CSPL" bash -o pipefail -c "amixer -c MEIZU20 cget 'name=$amp DSP1 Protection cd CSPL_STATE' | grep ': values=0x00,0x00,0x00,0x00$'"
done
check vulkan bash -o pipefail -c 'v=$(timeout 25 su armada -c "vulkaninfo --summary" 2>&1) && ! grep -qi "Invalid JSON" <<< "$v" && grep -i "deviceName.*Adreno\|deviceName.*Turnip" <<< "$v"'
cat /sys/class/power_supply/qcom-battmgr-bat/{status,capacity}
exit "$failed"
