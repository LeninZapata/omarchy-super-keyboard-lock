// Devices.js (puro): unión de filas detectadas con las guardadas.
import assert from 'node:assert/strict';
import { load, plain } from './load.mjs';
const D = load('Devices.js');
const rows = [{ key: "kb", name: "Compx", kind: "keyboard", readable: true }, { key: "ms", name: "Mouse", kind: "mouse", readable: true }];
const settings = { devices: { kb: { armed: true }, old: { armed: true, name: "Keychron K2", kind: "keyboard" } } };
const m = D.merge(rows, settings, { kb: { reason: "idle" } }, { ms: true });
assert.equal(m.length, 3);
assert.deepEqual(plain(m[0]), { key: "kb", name: "Compx", pairName: "", kind: "keyboard", connected: true, readable: true, armed: true, locked: true, reason: "idle", unlockCapable: false });
assert.equal(m[1].armed, false);
assert.equal(m[1].unlockCapable, true);
assert.equal(m[2].connected, false);
assert.equal(m[2].name, "Keychron K2");
assert.equal(D.otherKeyboard(rows, "kb"), false);
assert.equal(D.otherKeyboard(rows.concat([{ key: "k2", kind: "keyboard" }]), "kb"), true);
console.log('devices ok');
