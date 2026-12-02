.pragma library
// Disparadores (ESQUEMA M4): qué bloquear y qué soltar AHORA. Puro: decide() no hace nada,
// devuelve la lista; Service.qml la ejecuta. Se prueba con node (tests/test-triggers.mjs).
//
// ctx = { now (ms), minute (minuto del día 0…1439), weekday (0 = lunes … 6 = domingo), rows, locks, rulesFor(key),
//         idleFor(seconds) → bool, activeClass, screenLocked, suppressed {key: [reason…]},
//         pending {key: true} (órdenes en vuelo: no se repiten) }
//
// - Pantalla bloqueada: soltar TODO y no bloquear nada (M4.T2.S1).
// - Al volver (H2): los motivos que siguen ciertos se re-evalúan solos; manual e idle no vuelven
//   porque ya se soltaron y nadie los repite (idle exige volver a estar inactivo).
// - app / plug / schedule se sueltan solos al dejar de cumplirse; manual e idle, solo con salida.
// - Una salida o el tiempo máximo POSPONEN el motivo (H1) hasta que deje de cumplirse.

var CONDITIONAL = ["plug", "app", "schedule"]
var ORDER = ["plug", "app", "schedule", "idle"]

function inWindow(minute, from, to) {
  if (from === to) return false
  return from < to ? (minute >= from && minute < to) : (minute >= from || minute < to)
}

// Con días (B2): una franja que cruza la medianoche cuenta para el día en que EMPIEZA
// («viernes 22:00→07:00» incluye la madrugada del sábado). mask: lunes = bit 0 … domingo = bit 6.
function inSchedule(weekday, minute, from, to, mask) {
  if (!inWindow(minute, from, to)) return false
  var m = typeof mask === "number" ? mask : 127
  var day = from > to && minute < to ? (weekday + 6) % 7 : weekday
  return (m & (1 << day)) !== 0
}

function otherKeyboard(rows, key) {
  for (var i = 0; i < rows.length; i++)
    if (rows[i].kind === "keyboard" && rows[i].key !== key && rows[i].lockable) return true
  return false
}

function conditions(ctx, row) {
  var r = ctx.rulesFor(row.key)
  var cls = String(ctx.activeClass || "")
  return {
    plug: r.plugLock && otherKeyboard(ctx.rows, row.key),
    app: r.appLock && cls !== "" && r.appClasses.indexOf(cls) !== -1,
    schedule: r.scheduleLock && inSchedule(ctx.weekday === undefined ? 0 : ctx.weekday, ctx.minute, r.scheduleFrom, r.scheduleTo, r.scheduleDays),
    idle: r.idleLock && !!ctx.idleFor(r.idleSeconds)
  }
}

function has(list, x) { return !!list && list.indexOf(x) !== -1 }

// → { lock: [{key, reason, until}], unlock: [{key, suppress: reason|""}], suppressed }
function decide(ctx) {
  var out = { lock: [], unlock: [], suppressed: {} }
  var locks = ctx.locks || {}
  var pending = ctx.pending || {}
  var sup = ctx.suppressed || {}
  if (ctx.screenLocked) {
    for (var lk in locks) if (!pending[lk]) out.unlock.push({ key: lk, suppress: "" })
    out.suppressed = sup
    return out
  }
  for (var i = 0; i < ctx.rows.length; i++) {
    var row = ctx.rows[i]
    var key = row.key
    var c = conditions(ctx, row)
    // Un motivo pospuesto se olvida cuando deja de cumplirse.
    var keep = []
    var s = sup[key] || []
    for (var j = 0; j < s.length; j++) if (c[s[j]]) keep.push(s[j])
    if (keep.length) out.suppressed[key] = keep
    if (pending[key]) continue
    var r = ctx.rulesFor(key)
    var lock = locks[key]
    if (lock) {
      // Tiempo máximo: se suelta y su motivo queda pospuesto.
      if (lock.until && Date.parse(lock.until) <= ctx.now) {
        out.unlock.push({ key: key, suppress: lock.reason === "manual" ? "" : lock.reason })
        continue
      }
      if (has(CONDITIONAL, lock.reason) && !c[lock.reason]) {
        var other = false
        for (var o = 0; o < CONDITIONAL.length; o++)
          if (CONDITIONAL[o] !== lock.reason && c[CONDITIONAL[o]] && !has(keep, CONDITIONAL[o])) other = true
        if (!other) out.unlock.push({ key: key, suppress: "" })
      }
      continue
    }
    if (!r.armed || !row.lockable) continue
    for (var k = 0; k < ORDER.length; k++) {
      var reason = ORDER[k]
      if (c[reason] && !has(keep, reason)) {
        out.lock.push({ key: key, reason: reason, until: r.maxLock ? new Date(ctx.now + r.maxLockSeconds * 1000).toISOString() : "-" })
        break
      }
    }
  }
  return out
}

// Umbrales distintos de inactividad que hay que vigilar (uno por IdleMonitor).
function idleThresholds(rows, rulesFor) {
  var seen = {}, out = []
  for (var i = 0; i < rows.length; i++) {
    var r = rulesFor(rows[i].key)
    if (r.armed && r.idleLock && !seen[r.idleSeconds]) { seen[r.idleSeconds] = true; out.push(r.idleSeconds) }
  }
  return out.sort(function(a, b) { return a - b })
}
