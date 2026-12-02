// Lock.js (puro): el candado del último dispositivo que sirve para desbloquear.
import assert from 'node:assert/strict';
import { load, plain } from './load.mjs';
const S = load('Settings.js');
const L = load('Lock.js');

const rows = [
  { key: "kb", kind: "keyboard", lockable: true, readable: true, hyprNames: ["kb"] },
  { key: "ms", kind: "mouse", lockable: true, readable: true, hyprNames: ["ms"] },
  { key: "ms2", kind: "mouse", lockable: true, readable: false, hyprNames: ["ms2"] },
];
let st = S.defaults();
const rf = (k) => S.effective(st, k);

assert.equal(L.canLock(rows, {}, rf, "kb", false).ok, true);
assert.equal(L.canLock(rows, {}, rf, "nope", false).why, "unknown");
assert.equal(L.canLock(rows, {}, rf, "kb", true).why, "not-armed");          // disparadores exigen armed
assert.equal(L.canLock([{ ...rows[0], lockable: false }], {}, rf, "kb", false).why, "not-lockable");
// dos ratones: se puede bloquear uno; el último no, si el teclado bloqueado no tiene combinación
assert.equal(L.canLock(rows, { kb: {} }, rf, "ms", false).ok, true);
assert.equal(L.canLock(rows, { kb: {}, ms: {} }, rf, "ms2", false).why, "last-exit");
// con combinación en todo lo bloqueado y un teclado legible, sí
st = S.withDevice(st, "kb", "holdUnlock", "on");
st = S.withDevice(st, "ms", "holdUnlock", "on");
st = S.withDevice(st, "ms2", "holdUnlock", "on");
assert.equal(L.canLock(rows, { kb: {}, ms: {} }, rf, "ms2", false).ok, true);
// si un bloqueado NO tiene combinación, no
st = S.withDevice(st, "ms", "holdUnlock", "off");
assert.equal(L.canLock(rows, { kb: {}, ms: {} }, rf, "ms2", false).why, "last-exit");

// ms bloqueado sin combinación: el teclado no lo puede soltar; el otro ratón sí (popup)
assert.deepEqual(plain(L.unlockCapable(rows, { ms: {} }, rf)), { kb: false, ms: false, ms2: true });
st = S.withDevice(st, "ms", "holdUnlock", "on");
assert.deepEqual(plain(L.unlockCapable(rows, { ms: {} }, rf)), { kb: true, ms: false, ms2: true });
console.log('lock ok');
