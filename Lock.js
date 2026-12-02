.pragma library
// Candado (ESQUEMA M2.T3): ¿se puede bloquear este dispositivo sin dejar a Lenin sin salida?
// Puro; se prueba con node (tests/test-lock.mjs).
//
// Regla: tras bloquear, cada dispositivo bloqueado debe tener una salida viva:
//  - un ratón/táctil SIN bloquear (sirve para el popup y, si es legible, para los N clics), o
//  - su combinación (holdUnlock) y algún teclado legible (aunque esté bloqueado: evdev lo lee).
// Nunca se bloquea lo que no está armado ni lo no bloqueable (virtuales, botones…).

function unlockCapable(rows, locks, rulesFor) {
  var out = {}
  var lockedKeys = Object.keys(locks || {})
  var anyHold = false
  for (var i = 0; i < lockedKeys.length; i++) if (rulesFor(lockedKeys[i]).holdUnlock) anyHold = true
  for (var j = 0; j < rows.length; j++) {
    var r = rows[j]
    var pointer = (r.kind === "mouse" || r.kind === "touch") && !locks[r.key]
    var holder = r.kind === "keyboard" && r.readable && anyHold
    out[r.key] = pointer || holder
  }
  return out
}

// {ok: bool, why: "" | "unknown" | "not-armed" | "not-lockable" | "last-exit"}
function canLock(rows, locks, rulesFor, key, requireArmed) {
  var row = null
  for (var i = 0; i < rows.length; i++) if (rows[i].key === key) row = rows[i]
  if (!row) return { ok: false, why: "unknown" }
  if (!row.lockable) return { ok: false, why: "not-lockable" }
  if (requireArmed && !rulesFor(key).armed) return { ok: false, why: "not-armed" }
  var next = {}
  for (var k in locks) next[k] = locks[k]
  next[key] = { hyprNames: row.hyprNames }
  var freePointer = false, readableKb = false
  for (var j = 0; j < rows.length; j++) {
    var r = rows[j]
    if ((r.kind === "mouse" || r.kind === "touch") && !next[r.key]) freePointer = true
    if (r.kind === "keyboard" && r.readable) readableKb = true
  }
  if (freePointer) return { ok: true, why: "" }
  for (var lk in next) {
    if (!(rulesFor(lk).holdUnlock && readableKb)) return { ok: false, why: "last-exit" }
  }
  return { ok: true, why: "" }
}
