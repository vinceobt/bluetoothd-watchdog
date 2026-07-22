#!/bin/zsh
#
# Removes the bluetoothd watchdog.
#   sudo ./uninstall.sh
#
PLIST_DST="/Library/LaunchDaemons/com.vince.bluetoothd-watchdog.plist"

if [[ $EUID -ne 0 ]]; then
  echo "Run me with sudo:  sudo ./uninstall.sh" >&2
  exit 1
fi

launchctl bootout system "$PLIST_DST" 2>/dev/null || true
rm -f "$PLIST_DST" /usr/local/bin/bluetoothd-watchdog.sh

echo "Uninstalled. (Log at /var/log/bluetoothd-watchdog.log left in place.)"
