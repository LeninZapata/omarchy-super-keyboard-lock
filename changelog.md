# Changelog — Super Keyboard Lock

> What changed, by version (newest first; the last 10 are kept).

## 0.1.3 - 2026-12-20 23:48
---
- [new] While anything is locked, Super Mouse Gestures (if installed) is paused, so a gesture cannot send keyboard shortcuts or move the pointer of a locked mouse. Its own on/off setting is not changed, and the gestures come back by themselves when everything is unlocked

## 0.1.2 - 2026-12-20 15:05
---
- [fix] The right-click unlock now works while Super Mouse Gestures is on. That plugin takes the mouse exclusively and passes its clicks on through its own virtual mouse, so the clicks never reached the unlock reader. They are now counted from that virtual mouse, which is still never listed as a lockable device
- [fix] The Super Mouse Gestures virtual mouse is listed under «Others» as virtual instead of as a system button

## 0.1.1 - 2026-12-07 18:19
---
- [fix] If a lock fails and a device cannot be turned back on, it stays in the lock record, so the watchdog and «unlock all» keep turning it on (before, the record was dropped)
- [fix] A failed re-lock of an already locked device keeps its previous lock instead of forgetting it
- [fix] The watchdog also starts after a failed lock that left something off

## 0.1.0 - 2026-11-30 14:40
---
- [feature] Lock a specific keyboard or mouse from the bar popup; each device is armed one by one and new devices start unarmed
- [feature] Automatic locks per device: when the computer is idle, while another keyboard is connected, while chosen apps are in front, during a time window on chosen days
- [feature] Unlock with N right or middle clicks (works without /dev/input access) or by holding a recorded key combination
- [feature] Optional max lock time; a released automatic lock waits until its condition ends
- [feature] Rules window behind the system password: Default / No / Yes per device and a Settings tab with the defaults
- [feature] Never stuck: locking the screen, a shell restart or crash (watchdog) turns everything back on; the last device that can unlock is never locked
- [feature] Notification when a device locks by itself, with how to unlock it
- [feature] English and Spanish interface
- [update] Devices are grouped by their udev interface, never by name: a keyboard kit whose receiver is called «Mouse» shows as a keyboard plus its mouse
- [update] Each device shows a muted badge with its kind (keyboard, mouse, touch)
- [update] The rules window opens small on the password and grows to its content
- [update] A rule left on «Default» says what the default is, and the details of a rule that is off look dimmed
- [fix] The notice without /dev/input access no longer says mouse clicks cannot unlock (they can)
- [fix] Mouse clicks and held keys stopped unlocking once a second device locked or a rule changed while locked: the reader got stuck restarting in a loop and the shell used half a CPU
- [fix] A hung lock call is replaced only after the old one has really ended
