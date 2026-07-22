# bluetoothd watchdog

A root-privileged macOS background service that detects and auto-recovers from
a stuck `bluetoothd` process — the cause of a real "fan won't stop, laptop is
crawling" problem on my own machine.

## The problem

My 2015 MacBook Pro started running hot and loud, seemingly at random. Using
`ps` and `log show` I traced it to `bluetoothd` (Apple's Bluetooth daemon)
pegged at 100%+ CPU, dragging `logd` up with it as it wrote the resulting
error spam. Digging into `system_profiler`'s Bluetooth record and matching MAC
address prefixes against the BLE "resolvable private address" spec showed the
daemon wasn't stuck on a single paired device — it was getting overwhelmed
processing a flood of nearby Bluetooth LE advertisements (privacy-rotating
addresses from other people's phones, watches, and BLE accessories), a known
failure mode on the older Broadcom Bluetooth stack in this hardware
generation.

A reboot fixes it. So does `sudo pkill bluetoothd` (`launchd` relaunches it
clean in under a second). But it recurs unpredictably, and I don't want to
notice by ear that my fans are roaring and go kill it by hand every time. So
this automates the fix: watch for the stuck state, restart the daemon before
it costs me anything.

## What it does

Every 60 seconds, a `launchd` job samples `bluetoothd`'s CPU usage twice, 5
seconds apart. If **both** samples are ≥ 90%, it kills the process —
`launchd` immediately relaunches a clean instance, exactly like the manual fix
above, just automatic. The two-sample check exists so a normal, brief spike
(e.g. a device reconnecting) never triggers a restart; only a genuinely stuck
daemon does.

It's not an app — no window, no dock icon, no GUI. It's a ~20-line shell
script scheduled by `launchd`, running as root because restarting a system
daemon requires it. When bluetoothd is healthy, the job costs nothing.

Every restart is logged with a timestamp, the killed PID, and the CPU samples
that triggered it, to `/var/log/bluetoothd-watchdog.log` — so there's an audit
trail, not just a silent fix.

## Files

| File | Purpose |
|------|---------|
| `watchdog.sh` | The check-and-restart script |
| `com.vince.bluetoothd-watchdog.plist` | `launchd` job definition — runs the script every 60s as root |
| `install.sh` | Installs the script + job definition and starts it |
| `uninstall.sh` | Stops and removes it |

## Install

```sh
git clone https://github.com/vinceobt/bluetoothd-watchdog.git
cd bluetoothd-watchdog
sudo ./install.sh
```

One password prompt. It's now running, and will survive reboots (`launchd`
loads it at system startup via the standard `/Library/LaunchDaemons`
mechanism).

## Verify it's running

```sh
# Confirm the job is loaded
sudo launchctl list | grep bluetoothd-watchdog

# Check whether it's had to restart anything
cat /var/log/bluetoothd-watchdog.log
```

An empty log is the expected healthy state — it means bluetoothd hasn't
gotten stuck since install.

## Uninstall

```sh
cd bluetoothd-watchdog
sudo ./uninstall.sh
```

## Tuning

Edit `watchdog.sh`, then re-run `sudo ./install.sh` to apply:

- `THRESHOLD=90` — the %CPU that counts as "stuck." Lower to react sooner
  (more false-positive risk), raise to be more conservative.
- The `<integer>60</integer>` interval in the `.plist` controls the check
  frequency.

## Design notes

- **Why a LaunchDaemon and not a LaunchAgent.** Restarting `bluetoothd`
  requires root, and a per-user LaunchAgent runs as that user, not root — so
  this has to be a system-level LaunchDaemon (`/Library/LaunchDaemons`,
  loaded via `launchctl bootstrap system`), installed by a script that
  refuses to run without `sudo`.
- **Why two consecutive samples, not one.** A single high reading is
  ambiguous — `bluetoothd` legitimately spikes CPU briefly during normal
  reconnects. Requiring two readings 5 seconds apart, both over threshold,
  filters that noise out without meaningfully delaying the real fix.
- **Why `pkill -9`.** A plain `SIGTERM` wasn't sufficient to stop the daemon
  in the state observed on this hardware — `SIGKILL` was required, confirmed
  by watching the PID actually change afterward.
- **This treats the symptom, deliberately.** The underlying trigger (ambient
  BLE advertisement traffic overwhelming an older Bluetooth chipset) isn't
  something a user-space script can fix — it's a hardware/driver-level
  limitation. Automatically clearing the stuck state within a minute is the
  practical mitigation available at this layer.
