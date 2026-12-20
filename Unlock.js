.pragma library
// Salidas (ESQUEMA M3): qué debe vigilar bin/skl-reader y qué soltar con cada evento.
// Puro: recibe filas (skl-devices), locks (state.json) y una función rulesFor(key) → regla
// efectiva (Settings.effective). Se prueba con node (tests/test-unlock.mjs).

function comboId(rule) {
  return rule.holdKeys.slice().sort(function(a, b) { return a - b }).join("+") + ":" + (rule.holdSeconds * 1000)
}

// Argumentos del lector, o null si no hace falta que corra (nada bloqueado y no se graba).
// Clics: solo ratones NO bloqueados y legibles, más los «relays» legibles (skl-devices: el virtual
// de Super Mouse Gestures, que repite un ratón tomado en exclusiva y por el que llegan sus clics).
// Combinación: cualquier teclado legible, incluido el bloqueado (Hyprland lo apaga, el kernel sigue
// entregando sus eventos).
function readerArgs(rows, locks, rulesFor, recordPaths, relays) {
  var lockedKeys = Object.keys(locks || {})
  var recording = recordPaths && recordPaths.length > 0
  if (lockedKeys.length === 0 && !recording) return null
  var wantClick = false
  var combos = {}
  for (var i = 0; i < lockedKeys.length; i++) {
    var r = rulesFor(lockedKeys[i])
    if (r.clickUnlock) wantClick = true
    if (r.holdUnlock) combos[comboId(r)] = true
  }
  var click = [], hold = []
  for (var j = 0; j < rows.length; j++) {
    var row = rows[j]
    if (!row.readable) continue
    if (wantClick && (row.kind === "mouse" || row.kind === "touch") && !locks[row.key])
      click = click.concat(row.eventPaths)
    if (row.kind === "keyboard") hold = hold.concat(row.eventPaths)
  }
  for (var k = 0; wantClick && relays && k < relays.length; k++)
    if (relays[k].readable) click = click.concat(relays[k].eventPaths)
  var comboList = Object.keys(combos).sort()
  var args = []
  if (click.length) args = args.concat(["--click"], uniq(click))
  if (comboList.length && hold.length) args = args.concat(["--combo"], comboList, ["--hold"], uniq(hold))
  if (recording) args = args.concat(["--record"], uniq(recordPaths))
  return args.length ? args : null
}

function uniq(a) {
  var seen = {}, out = []
  for (var i = 0; i < a.length; i++) if (!seen[a[i]]) { seen[a[i]] = true; out.push(a[i]) }
  return out.sort()
}

// Un clic: devuelve las marcas que quedan y qué keys se sueltan. clickTimes = {button: [ms…]}.
function onClick(clickTimes, button, now, locks, rulesFor) {
  var times = (clickTimes[button] || []).concat([now])
  var unlock = []
  var maxWindow = 0
  var keys = Object.keys(locks || {})
  for (var i = 0; i < keys.length; i++) {
    var r = rulesFor(keys[i])
    if (!r.clickUnlock || r.clickButton !== button) continue
    if (r.clickWindowMs > maxWindow) maxWindow = r.clickWindowMs
    var n = 0
    for (var t = 0; t < times.length; t++) if (now - times[t] <= r.clickWindowMs) n++
    if (n >= r.clickCount) unlock.push(keys[i])
  }
  var next = {}
  for (var b in clickTimes) next[b] = clickTimes[b]
  // Tras soltar algo se empieza de cero: el clic siguiente no debe contar los de antes.
  next[button] = unlock.length ? [] : times.filter(function(x) { return now - x <= Math.max(maxWindow, 10000) })
  return { clickTimes: next, unlock: unlock }
}

// Una combinación cumplida: los bloqueados cuya regla es esa combinación.
function onHold(combo, locks, rulesFor) {
  var out = []
  var keys = Object.keys(locks || {})
  for (var i = 0; i < keys.length; i++) {
    var r = rulesFor(keys[i])
    if (r.holdUnlock && comboId(r) === combo) out.push(keys[i])
  }
  return out
}
