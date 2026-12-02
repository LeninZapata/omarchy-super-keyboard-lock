// Settings.js (puro): defectos, rangos, inherit y regla efectiva.
import assert from 'node:assert/strict';
import { load, plain } from './load.mjs';
const S = load('Settings.js');

assert.deepEqual(plain(S.normalize(null)), plain(S.defaults()));
let s = S.normalize({ showUnlockHint: false, defaults: { idleLock: "on", idleSeconds: 30, clickCount: 7, clickButton: "left", holdKeys: [1, 2, 3, 4] }, junk: 1 });
assert.equal(s.showUnlockHint, false);
assert.equal(s.defaults.idleLock, "on");
assert.equal(s.defaults.idleSeconds, 600);          // 30 fuera de rango
assert.equal(s.defaults.clickCount, 7);
assert.equal(s.defaults.clickButton, "right");      // left no vale: el izquierdo se usa sin querer
assert.deepEqual(plain(s.defaults.holdKeys), [29, 30]); // 4 teclas: demasiadas
assert.equal(s.junk, undefined);

// dispositivo: inherit/null heredan; armed solo si es true
s = S.normalize({ devices: { "a:b:kb": { armed: true, idleLock: "on", idleSeconds: 120, holdKeys: [30, 29], appClasses: ["firefox", 3, ""] }, "x": { armed: "yes" } } });
const d = s.devices["a:b:kb"];
assert.equal(d.armed, true);
assert.equal(d.plugLock, "inherit");
assert.equal(d.clickCount, null);
assert.deepEqual(plain(d.holdKeys), [29, 30]);      // ordenadas
assert.deepEqual(plain(d.appClasses), ["firefox"]);
assert.equal(s.devices.x.armed, false);

const e = S.effective(s, "a:b:kb");
assert.equal(e.idleLock, true);
assert.equal(e.idleSeconds, 120);
assert.equal(e.clickUnlock, true);                  // defecto on
assert.equal(e.clickCount, 5);
assert.equal(e.maxLock, true);
assert.equal(e.maxLockSeconds, 1800);
assert.equal(e.holdUnlock, false);
const none = S.effective(s, "no-existe");
assert.equal(none.armed, false);
assert.equal(none.idleLock, false);

// withDevice crea la entrada y normaliza
let w = S.withDevice(S.defaults(), "k", "holdUnlock", "on", { name: "KB", kind: "keyboard" });
assert.equal(w.devices.k.holdUnlock, "on");
assert.equal(w.devices.k.name, "KB");
w = S.withDevice(w, "k", "idleSeconds", 5);         // fuera de rango → null (hereda)
assert.equal(w.devices.k.idleSeconds, null);
w = S.withDefault(w, "maxLockSeconds", 600);
assert.equal(w.defaults.maxLockSeconds, 600);
w = S.withDefault(w, "showBarIcon", false);
assert.equal(w.showBarIcon, false);
console.log('settings ok');
