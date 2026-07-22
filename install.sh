#!/bin/zsh
#
# Installs the bluetoothd watchdog as a root LaunchDaemon.
#   sudo ./install.sh
#
set -e

HERE="${0:A:h}"                                   # folder this script lives in
SCRIPT_DST="/usr/local/bin/bluetoothd-watchdog.sh"
PLIST_DST="/Library/LaunchDaemons/com.vince.bluetoothd-watchdog.plist"

if [[ $EUID -ne 0 ]]; then
  echo "Run me with sudo:  sudo ./install.sh" >&2
  exit 1
fi

# Copy the script somewhere root-owned (a root job must not run a user-writable
# file), and the plist into the system LaunchDaemons folder.
install -d -m 755 /usr/local/bin
install -m 755 -o root -g wheel "$HERE/watchdog.sh"                          "$SCRIPT_DST"
install -m 644 -o root -g wheel "$HERE/com.vince.bluetoothd-watchdog.plist"  "$PLIST_DST"

# Reload cleanly if it was already installed.
launchctl bootout   system "$PLIST_DST" 2>/dev/null || true
launchctl bootstrap system "$PLIST_DST"

echo "Installed and running (checks bluetoothd every 60s)."
echo "It only acts when bluetoothd is stuck >= 90% CPU for two checks in a row."
echo "Restarts get logged to:  /var/log/bluetoothd-watchdog.log"
