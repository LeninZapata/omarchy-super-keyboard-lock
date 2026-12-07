<p align="center"><img src="docs/hero.jpg" alt="Three shots of the same notes window and bar popup: typing on a keyboard, that keyboard locked so nothing it types arrives while the mouse still works, and five right clicks later the typing arrives again" width="900"></p>

# Super Keyboard Lock

Lock one keyboard (or one mouse) in the Omarchy shell and keep using everything else. Lock it by
hand from the bar, or give it rules: when the computer is idle, while another keyboard is
connected, while a chosen app is in front, or during a time window. Unlock it your way, with a few
mouse clicks or by holding a key combination, and never get stuck without a keyboard.

**Status: v0.1.1.** Per-device locks by hand and by rule (idle, another keyboard, an app, a time
window on chosen days), unlock with mouse clicks or a held key combination, an optional maximum
lock time, a rules window behind your system password, and a safety net that turns everything
back on when the screen locks or the shell stops.

> **This is a convenience lock, not a security one.** It keeps a cat, a child or a cleaning cloth
> from typing into your session. Anyone at your desk can still unlock it from the bar popup or with
> the mouse clicks, which need no password.

## See it

**Lock a keyboard by hand.** Turn its switch on in the bar popup and press its lock: typing stops
on that keyboard, the mouse keeps working, and five quick right clicks bring the keyboard back.

![A keyboard types into a notes window; it is armed and locked from the bar popup, what it types no longer arrives while the mouse still moves, and five right clicks bring it back](docs/demo/lock.gif)

**Lock it when you walk away.** Give the keyboard the idle rule and leave: after the minutes you
chose without keyboard or mouse it locks by itself, and a notification says how to unlock it.

![The idle rule set to 1 minute for a keyboard; a minute later it locks by itself, a notification says five right clicks unlock it, and the popup shows "Locked: computer idle"](docs/demo/idle.gif)

**Set the rules behind your password.** The gear opens a small window that asks for your system
password first, then grows to show every rule of that device: Default, No or Yes for each one,
minutes with − and +, apps picked from the windows you have open, and the days of a time window.

![The gear opens a small password window; after the password it grows to every rule of the device: the idle rule set to Yes with its minutes, and a time window on weekdays](docs/demo/rules.gif)

**Unlock with a key combination.** Instead of clicks, a device can unlock when you hold a few keys
for some seconds. Press **Record** and the combination you press is saved; nothing you type is
ever logged.

![The hold rule set to Yes, Record pressed and Ctrl+Alt saved; with the keyboard locked, holding Ctrl+Alt for 5 seconds unlocks it and typing arrives again](docs/demo/hold.gif)

## What it does

<p align="center"><img src="docs/screenshots/popup.png" alt="The bar popup: every keyboard and mouse with a badge saying what it is, a switch to arm it, its rules and its lock; one keyboard says Locked by hand" width="540"></p>


- **One device at a time.** Each keyboard and each mouse has its own row in the bar popup, with a
  switch (armed or not), a lock button and its rules. A new device always starts unarmed, and only
  armed devices are ever locked.
- **Shows what each device is.** Every row carries a small badge (keyboard, mouse, touch). Many
  wireless kits use one receiver named after the mouse ("2.4G Mouse"); the plugin reads what the
  device really is from the system, never from its name, so the kit's keyboard shows as a keyboard
  and its mouse as a mouse.
- **Locks by hand.** The lock button in the popup locks an armed device right away; the same button
  unlocks it.
- **Locks by rule.** Per device, all off by default:
  - **when the computer is idle** for a while (keyboard and mouse untouched; 1 min to 2 h). A video
    or anything else that keeps the screen awake also keeps this rule from firing. It works even
    with Omarchy's own idle lock turned off;
  - **while another keyboard is connected**, for example to silence a laptop's keyboard while an
    external one is plugged in;
  - **while one of these apps is in front**, up to 10 apps picked from the windows you have open;
  - **during a time window**, in 15-minute steps and on the days you choose. A window that crosses
    midnight belongs to the day it starts on.
- **Unlocks your way.** Five right clicks within three seconds by default (3 to 10 clicks, 1 to 10
  seconds, right or middle button), or holding a key combination for a few seconds (Ctrl+A for
  5 seconds unless you record another one). The popup always unlocks too.
- **An optional maximum.** "Unlock by itself after" (30 minutes by default, 5 minutes to 24 hours,
  or off) releases any lock, including one made by hand.
- **Rules that do not fight you.** If you unlock a device while its rule still holds (still idle,
  still inside the time window), that rule waits until it stops holding before it locks again.
  Rules for "another keyboard", "app" and "time window" also release the device by themselves when
  they stop holding.
- **Never leaves you without a keyboard.**
  - Locking the screen turns every device back on, so you can always type your password; when you
    come back, the rules that still hold apply again.
  - A device is never locked if it is the last way left to unlock the others.
  - When the shell starts, everything is turned on. If the shell stops or crashes, a small watchdog
    turns on everything that was locked.
  - A Hyprland config reload puts back the locks that were in place.
- **A notification** when a device locks by itself, saying how to unlock it (both can be turned
  off).
- **Rules behind your system password.** The rules window asks for it first (the same check as
  Omarchy's lock screen) and closes the gate again after 2 minutes without use. The popup, locking
  by hand and unlocking never ask for it.
- English and Spanish, following Omarchy's language.

## What it touches

- **Hyprland:** turns a device off and on with `hl.device({ name, enabled })` through
  `hyprctl eval`, after waiting until no key is held down. It adds a window rule for its own
  window, and, only while something is locked and no mouse can be read directly, a mouse-button
  bind that does not take the click away from the app under the pointer. That bind is removed
  right after.
- **`/dev/input` (read only):** if your user can read it (the `input` group), a small reader counts
  mouse clicks and watches for your held key combination. It never grabs a device and never prints,
  stores or logs a key; it only runs while something is locked or while you record a combination.
  Without that access, mouse clicks still unlock (through the Hyprland bind) but a held combination
  cannot.
- **System:** reads `hyprctl devices` and `udevadm` to list devices and watches `udevadm monitor`
  for plug and unplug. Checks your password through PAM with Omarchy's `omarchy-lock-password`
  rule; it never touches `/etc/pam.d` and never stores the password.
- **No root, no network.** Files it writes are listed under [Data](#data).

## Install

```bash
omarchy plugin add https://github.com/LeninZapata/omarchy-super-keyboard-lock.git --enable
omarchy bar move leninzapata.super-keyboard-lock --section tray
```

The second line puts the keyboard icon in the tray drawer (any other bar section works too). Then
open the popup, turn on the switch of the keyboard you want to lock and press its lock.

### Uninstall

Unlock everything first (the **Unlock everything** button in the popup), then:

```bash
omarchy plugin remove leninzapata.super-keyboard-lock
```

Your settings are kept, so a reinstall picks them up. To erase them:

```bash
rm -rf ~/.config/omarchy/super-keyboard-lock
```

### Requirements

Omarchy 4.5 or newer with Hyprland 0.56 (Lua config), and `python3` (standard library only) for
the helpers in `bin/`. Reading `/dev/input` (the `input` group) is optional; see
[What it touches](#what-it-touches).

## Settings

Everything is set in the rules window (gear in the popup). Each device row can say **Default** (use
the value from the *Settings* tab), **No** or **Yes**:

| Rule | Default | |
|---|---|---|
| When the computer is idle | Off | after 10 min (1 min – 2 h) |
| While another keyboard is connected | Off | |
| While one of these apps is in front | Off | up to 10 apps |
| During a time window | Off | 22:00 → 07:00, every day (per device: which days) |
| Unlock by itself after | On | 30 min (5 min – 24 h) |
| Mouse clicks | On | 5 right clicks within 3 s (3–10 clicks, 1–10 s, right or middle) |
| Hold a key combination | Off | Ctrl+A for 5 s (2–15 s, record any 1 to 3 keys) |

General settings (in the *Settings* tab):

| Setting | Default |
|---|---|
| Icon in the bar | On |
| Notify when a device locks by itself | On |
| Say how to unlock in the notification | On |
| Close the password gate after | 2 min (1 min – 60 min) |

## Data

| Path | What |
|---|---|
| `~/.config/omarchy/super-keyboard-lock/settings.json` | armed devices, their rules and the defaults |
| `$XDG_RUNTIME_DIR/super-keyboard-lock/state.json` | what is locked right now (cleared at every shell start and on reboot) |

The folders are owner-only (`700`, files `600`), enforced at every shell start. Nothing you type is
ever saved.

## Known limits

- **Not a security lock**: the popup and the mouse clicks unlock without a password.
- It locks a device at the compositor: Hyprland stops receiving it. Programs that read
  `/dev/input` directly still see its events.
- A receiver is one device to Hyprland: the keyboard part and the mouse part of a kit are locked
  separately, but two keyboards paired to the same receiver are one row.
- The idle rule measures the whole computer, not one device.
- Locks are lifted while the screen is locked and come back only through the rules (a lock made by
  hand, or by the idle rule, does not come back by itself).

## Scripting

```bash
omarchy-shell leninzapata.super-keyboard-lock status                 # JSON: rows, locked, idle, …
omarchy-shell leninzapata.super-keyboard-lock list                   # device keys and their state
omarchy-shell leninzapata.super-keyboard-lock lock <key>             # lock a device now
omarchy-shell leninzapata.super-keyboard-lock unlock <key>
omarchy-shell leninzapata.super-keyboard-lock unlockAll
omarchy-shell leninzapata.super-keyboard-lock arm <key> true         # arm or disarm
omarchy-shell leninzapata.super-keyboard-lock setRule <key> idleLock '"on"'
omarchy-shell leninzapata.super-keyboard-lock openSettings
```

A device key looks like `vid:pid:name` (`25a7:fa61:compx-2.4g-receiver`); `list` prints them.

## Changelog

What changed in each version is in [changelog.md](changelog.md).

## Development

```
├── manifest.json        # plugin manifest: a service and a bar widget
├── Service.qml          # devices, locks, rules, idle monitors, screen lock, watchdog, IPC
├── Settings.js          # defaults, validation and the effective rule of a device
├── Triggers.js          # pure: what to lock and unlock now, from the rules
├── Lock.js              # pure: never lock the last way to unlock
├── Unlock.js            # pure: clicks and held combinations
├── Binds.js             # the click bind used without /dev/input access
├── Devices.js           # merges detected devices with their settings
├── Watchdog.js          # the watchdog that turns everything on if the shell stops
├── BarWidget.qml        # the bar icon and its popup
├── DeviceRow.qml        # one device in the popup
├── DeviceWindow.qml     # the rules window, behind the password gate
├── Auth.qml             # PAM and faillock
├── PasswordField.qml    # the plugin's own password field (no native Qt input)
├── bin/
│   ├── skl-devices      # lists devices from hyprctl and udev, grouped by udev interface
│   ├── skl-lock         # turns devices off and on, keeps state.json
│   └── skl-reader       # reads clicks and held keys from /dev/input, never prints a key
├── i18n/                # en.json, es.json
├── docs/                # the images of this README
├── preview.png          # the marketplace card
└── tests/               # QML syntax, node and python tests
```

- Run the tests: `tests/run.sh`
- Validate the manifest: `omarchy plugin validate .`
- After editing, reload the shell: `omarchy restart shell`

## License

[MIT](LICENSE). Device detection with udev, waiting for released keys before turning a device off,
and the popup layout are adapted from [Keyboard Cleaner](https://github.com/roymelgarv/omarchy-keyboard-cleaner)
by Roy Melgar (MIT); see [LICENSE](LICENSE).
