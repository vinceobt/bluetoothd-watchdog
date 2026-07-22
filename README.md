# bluetoothd watchdog

A tiny background job that fixes the "loud fan / slow Mac" caused by macOS's
`bluetoothd` getting stuck at 100%+ CPU. It is **not an app** — no window, no
dock icon. It's a shell script that macOS's built-in scheduler (`launchd`) runs
as root once a minute. When idle it costs nothing.

## What it does

Every 60 seconds it checks `bluetoothd`'s CPU. If it's **≥ 90% for two checks in
a row** (5s apart), it kills it — and `launchd` immediately relaunches a clean
`bluetoothd`. The double-check means a normal, brief spike (a device
reconnecting) never trips it.

Each restart is logged to `/var/log/bluetoothd-watchdog.log`.

## Files

| File | Purpose |
|------|---------|
| `watchdog.sh` | The check-and-restart script |
| `com.vince.bluetoothd-watchdog.plist` | launchd config (runs the script every 60s as root) |
| `install.sh` | Copies both into place and starts the job |
| `uninstall.sh` | Stops and removes it |

## Install

```sh
cd ~/bluetoothd-watchdog
sudo ./install.sh
```

Enter your Mac password once. That's it — it's now running and will survive
reboots.

## Check it's working

```sh
# Is it loaded?
sudo launchctl list | grep bluetoothd-watchdog

# See any restarts it has performed:
cat /var/log/bluetoothd-watchdog.log
```

An empty log is good — it means bluetoothd hasn't gotten stuck since install.

## Uninstall

```sh
cd ~/bluetoothd-watchdog
sudo ./uninstall.sh
```

## Tuning

Edit `watchdog.sh` then re-run `sudo ./install.sh`:

- `THRESHOLD=90` — lower it (e.g. `70`) to react sooner, raise it to be more
  conservative.
- Change `<integer>60</integer>` in the plist to check more/less often.

## Note

This is a safety net, not a cure. The root trigger is usually a flaky paired
Bluetooth device (a powered-off game controller, a cheap BLE gadget) that
bluetoothd keeps hunting for. Forgetting that device in
System Settings → Bluetooth stops the loop at the source; the watchdog just
guarantees you never sit with roaring fans for more than a minute if it happens
again.
