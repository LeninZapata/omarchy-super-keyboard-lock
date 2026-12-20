// Unlock.js (puro): argumentos del lector, N clics, combinación.
import assert from 'node:assert/strict';
import { load, plain } from './load.mjs';
const S = load('Settings.js');
const U = load('Unlock.js');

const rows = [
  { key: "kb", kind: "keyboard", readable: true, eventPaths: ["/dev/input/event3", "/dev/input/event6"] },
  { key: "ms", kind: "mouse", readable: true, eventPaths: ["/dev/input/event4", "/dev/input/event6"] },
  { key: "ms2", kind: "mouse", readable: false, eventPaths: ["/dev/input/event17"] },
];
let settings = S.withDevice(S.defaults(), "kb", "holdUnlock", "on");
const rulesFor = (k) => S.effective(settings, k);

// nada bloqueado y sin grabar → el lector no corre
assert.equal(U.readerArgs(rows, {}, rulesFor, []), null);
// kb bloqueado: clics del ratón legible y no bloqueado; combinación en los teclados
let a = U.readerArgs(rows, { kb: {} }, rulesFor, []);
assert.deepEqual(plain(a), ["--click", "/dev/input/event4", "/dev/input/event6", "--combo", "29+30:5000", "--hold", "/dev/input/event3", "/dev/input/event6"]);
// el ratón bloqueado no cuenta clics
a = U.readerArgs(rows, { kb: {}, ms: {} }, rulesFor, []);
assert.equal(a.indexOf("--click"), -1);
// relay (virtual de Super Mouse Gestures): cuenta clics si es legible; no hace correr el lector solo
const relays = [{ name: "Super Mouse Gestures virtual mouse", readable: true, eventPaths: ["/dev/input/event30"] },
                { name: "x", readable: false, eventPaths: ["/dev/input/event31"] }];
a = U.readerArgs(rows, { kb: {}, ms: {} }, rulesFor, [], relays);
assert.deepEqual(plain(a.slice(0, 2)), ["--click", "/dev/input/event30"]);
assert.equal(U.readerArgs(rows, {}, rulesFor, [], relays), null);
// grabar sin nada bloqueado (H3)
assert.deepEqual(plain(U.readerArgs(rows, {}, rulesFor, ["/dev/input/event3"])), ["--record", "/dev/input/event3"]);

// 5 clics derechos en 3 s sueltan; 4 no; fuera de ventana no cuentan
let ct = {}, r;
for (let i = 0; i < 4; i++) { r = U.onClick(ct, "right", 1000 + i * 500, { kb: {} }, rulesFor); ct = r.clickTimes; assert.equal(r.unlock.length, 0); }
r = U.onClick(ct, "right", 3200, { kb: {} }, rulesFor);
assert.deepEqual(plain(r.unlock), ["kb"]);
assert.equal(r.clickTimes.right.length, 0);         // se empieza de cero
ct = {};
for (let i = 0; i < 5; i++) { r = U.onClick(ct, "right", i * 900, { kb: {} }, rulesFor); ct = r.clickTimes; }
assert.equal(r.unlock.length, 0);                   // 5 clics en 3,6 s: no
r = U.onClick({}, "middle", 0, { kb: {} }, rulesFor);
assert.equal(r.unlock.length, 0);                   // otro botón

// combinación
assert.deepEqual(plain(U.onHold("29+30:5000", { kb: {}, ms: {} }, rulesFor)), ["kb"]);
assert.deepEqual(plain(U.onHold("29+31:5000", { kb: {} }, rulesFor)), []);
console.log('unlock ok');
