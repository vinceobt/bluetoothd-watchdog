#!/bin/zsh
#
# bluetoothd watchdog
# -------------------
# Restarts bluetoothd if it gets stuck pegging the CPU (the runaway-daemon bug
# that spins up the fans on Intel Macs). launchd relaunches bluetoothd cleanly
# within a second, so a kill is a "restart".
#
# Runs as root, once per minute, via com.vince.bluetoothd-watchdog.plist.
#
# It samples bluetoothd's CPU twice, 5s apart, and only restarts when BOTH
# samples are at/above THRESHOLD -- so a brief, normal spike (e.g. a device
# reconnecting) never triggers it.

THRESHOLD=90                              # %CPU that counts as "stuck"
LOG="/var/log/bluetoothd-watchdog.log"

# bluetoothd's current %CPU as a whole number (prints 0 if it isn't running).
bt_cpu() {
  ps -Aro pcpu,comm 2>/dev/null \
    | awk '$2 ~ /\/bluetoothd$/ { printf "%d\n", $1; found=1 }
           END { if (!found) print 0 }'
}

s1=$(bt_cpu)
sleep 5
s2=$(bt_cpu)

if [[ "$s1" -ge "$THRESHOLD" && "$s2" -ge "$THRESHOLD" ]]; then
  pid=$(pgrep -x bluetoothd)
  /usr/bin/pkill -9 -x bluetoothd
  printf '%s  restarted bluetoothd (pid %s, cpu %s%%/%s%%)\n' \
    "$(date '+%Y-%m-%d %H:%M:%S')" "${pid:-?}" "$s1" "$s2" >> "$LOG"
fi
