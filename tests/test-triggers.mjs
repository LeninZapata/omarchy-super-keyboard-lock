// Triggers.js (puro): inactividad, otro teclado, app, franja, pantalla, máximo y H1/H2.
import assert from 'node:assert/strict';
import { load, plain } from './load.mjs';
const S = load('Settings.js');
const T = load('Triggers.js');

const rows = [
  { key: "kb", kind: "keyboard", lockable: true },
  { key: "ms", kind: "mouse", lockable: true },
];
let st = S.defaults();
const set = (f, v) => { st = S.withDevice(st, "kb", f, v); };
const ctx = (over) => Object.assign({ now: Date.parse("2026-11-28T12:00:00Z"), minute: 720, rows, locks: {},
  rulesFor: (k) => S.effective(st, k), idleFor: () => false, activeClass: "", screenLocked: false, suppressed: {}, pending: {} }, over);

// nada armado → nada
set("idleLock", "on");
assert.equal(T.decide(ctx({ idleFor: () => true })).lock.length, 0);
set("armed", true);
// inactividad
let d = T.decide(ctx({ idleFor: (s) => s === 600 }));
assert.equal(d.lock[0].reason, "idle");
assert.equal(d.lock[0].until, "2026-11-28T12:30:00.000Z");     // máximo 30 min por defecto
assert.deepEqual(plain(T.idleThresholds(rows, (k) => S.effective(st, k))), [600]);
// idle no se suelta solo al volver la actividad
d = T.decide(ctx({ locks: { kb: { reason: "idle", until: null } } }));
assert.equal(d.unlock.length, 0);
set("idleLock", "off");

// otro teclado
set("plugLock", "on");
assert.equal(T.decide(ctx()).lock.length, 0);
const two = rows.concat([{ key: "kb2", kind: "keyboard", lockable: true }]);
assert.equal(T.decide(ctx({ rows: two })).lock[0].reason, "plug");
// se suelta al desconectar
assert.deepEqual(plain(T.decide(ctx({ locks: { kb: { reason: "plug" } } })).unlock), [{ key: "kb", suppress: "" }]);
set("plugLock", "off");

// app
set("appLock", "on"); set("appClasses", ["mpv"]);
assert.equal(T.decide(ctx({ activeClass: "mpv" })).lock[0].reason, "app");
assert.equal(T.decide(ctx({ activeClass: "firefox" })).lock.length, 0);
assert.equal(T.decide(ctx({ activeClass: "firefox", locks: { kb: { reason: "app" } } })).unlock.length, 1);
// H1: pospuesto mientras siga delante; se olvida al cambiar de app
d = T.decide(ctx({ activeClass: "mpv", suppressed: { kb: ["app"] } }));
assert.equal(d.lock.length, 0);
assert.deepEqual(plain(d.suppressed), { kb: ["app"] });
d = T.decide(ctx({ activeClass: "firefox", suppressed: { kb: ["app"] } }));
assert.deepEqual(plain(d.suppressed), {});
set("appLock", "off");

// franja 22:00 → 07:00 cruza la medianoche
set("scheduleLock", "on");
assert.equal(T.inWindow(23 * 60, 1320, 420), true);
assert.equal(T.inWindow(3 * 60, 1320, 420), true);
assert.equal(T.inWindow(12 * 60, 1320, 420), false);
assert.equal(T.inWindow(600, 540, 1020), true);
assert.equal(T.decide(ctx({ minute: 23 * 60 })).lock[0].reason, "schedule");
assert.equal(T.decide(ctx({ minute: 8 * 60, locks: { kb: { reason: "schedule" } } })).unlock.length, 1);

// máximo: suelta y pospone el motivo
d = T.decide(ctx({ minute: 23 * 60, locks: { kb: { reason: "schedule", until: "2026-11-28T11:59:00Z" } } }));
assert.deepEqual(plain(d.unlock), [{ key: "kb", suppress: "schedule" }]);

// pantalla bloqueada: todo suelto, nada nuevo (M4.T2.S1)
d = T.decide(ctx({ minute: 23 * 60, screenLocked: true, locks: { kb: { reason: "manual" }, ms: { reason: "idle" } } }));
assert.equal(d.unlock.length, 2);
assert.equal(d.lock.length, 0);
// H2: al volver, la franja sigue cierta → vuelve a bloquear; manual no (nadie lo repite)
assert.equal(T.decide(ctx({ minute: 23 * 60 })).lock[0].reason, "schedule");

// órdenes en vuelo no se repiten
assert.equal(T.decide(ctx({ minute: 23 * 60, pending: { kb: true } })).lock.length, 0);
// B2: días. lunes = bit 0 … domingo = bit 6
assert.equal(T.inSchedule(4, 23 * 60, 1320, 420, 1 << 4), true);      // viernes 23:00, franja del viernes
assert.equal(T.inSchedule(5, 3 * 60, 1320, 420, 1 << 4), true);       // sábado 03:00: sigue la del viernes
assert.equal(T.inSchedule(5, 23 * 60, 1320, 420, 1 << 4), false);     // sábado 23:00: no
assert.equal(T.inSchedule(0, 3 * 60, 1320, 420, 1 << 4), false);      // lunes 03:00 (viene del domingo): no
assert.equal(T.inSchedule(2, 600, 540, 1020, 31), true);              // miércoles 10:00, lun-vie
assert.equal(T.inSchedule(6, 600, 540, 1020, 31), false);             // domingo
assert.equal(T.inSchedule(6, 600, 540, 1020, undefined), true);       // sin máscara: todos
st = S.withDevice(st, "kb", "scheduleDays", 31);
assert.equal(S.normalize(st).devices.kb.scheduleDays, 31);
assert.equal(S.normalize({ devices: { kb: { scheduleDays: 200 } } }).devices.kb.scheduleDays, null);
assert.equal(T.decide(ctx({ minute: 23 * 60, weekday: 6 })).lock.length, 0);   // domingo fuera
assert.equal(T.decide(ctx({ minute: 23 * 60, weekday: 2 })).lock[0].reason, "schedule");
console.log('triggers ok');
