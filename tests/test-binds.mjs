// Binds.js (puro): cuándo hace falta el atajo de clics y qué Lua se manda.
import assert from 'node:assert/strict';
import { load, plain } from './load.mjs';
const S = load('Settings.js');
const B = load('Binds.js');
let st = S.defaults();
const rf = (k) => S.effective(st, k);
const rows = [
  { key: "kb", kind: "keyboard", readable: false },
  { key: "ms", kind: "mouse", readable: false },
];
assert.deepEqual(plain(B.needed(rows, {}, rf)), []);                          // nada bloqueado
assert.deepEqual(plain(B.needed(rows, { kb: {} }, rf)), ["right"]);           // sin evdev → bind
assert.deepEqual(plain(B.needed([rows[0], { ...rows[1], readable: true }], { kb: {} }, rf)), []); // lo cuenta el lector
st = S.withDevice(st, "kb", "clickButton", "middle");
assert.deepEqual(plain(B.needed(rows, { kb: {} }, rf)), ["middle"]);
st = S.withDevice(st, "kb", "clickUnlock", "off");
assert.deepEqual(plain(B.needed(rows, { kb: {} }, rf)), []);
const add = B.luaAdd("right");
assert.match(add, /hl\.bind\("mouse:273"/);
assert.match(add, /non_consuming = true/);
assert.match(add, /click right/);
assert.doesNotMatch(add + B.luaRemove("right"), /hl\.unbind/);              // nunca unbind
assert.match(B.luaRemove("middle"), /_G\.skl_click_middle:remove\(\)/);
assert.equal(B.diff([], ["right"]).length, 1);
assert.equal(B.diff(["right"], ["right"]).length, 0);
assert.match(B.diff(["right"], [])[0], /:remove\(\)/);
console.log('binds ok');
