.pragma library
// Lista para el popup (ESQUEMA M1.T2): las filas detectadas (bin/skl-devices) unidas con las
// guardadas en settings.devices. Un dispositivo con reglas que hoy no está conectado sale
// igual, marcado `connected: false` (atenuado), para no perder sus reglas. Puro (test-devices.mjs).

function merge(rows, settings, locks, capable) {
  var out = []
  var seen = {}
  var devs = settings && settings.devices ? settings.devices : {}
  for (var i = 0; i < rows.length; i++) {
    var r = rows[i]
    seen[r.key] = true
    var d = devs[r.key] || {}
    out.push({ key: r.key, name: r.name, pairName: r.pairName || "", kind: r.kind, connected: true, readable: !!r.readable,
               armed: d.armed === true, locked: !!(locks && locks[r.key]),
               reason: locks && locks[r.key] ? locks[r.key].reason : "",
               unlockCapable: !!(capable && capable[r.key]) })
  }
  for (var key in devs) {
    if (seen[key]) continue
    var x = devs[key]
    out.push({ key: key, name: x.name || key, pairName: "", kind: x.kind || "keyboard", connected: false, readable: false,
               armed: x.armed === true, locked: false, reason: "", unlockCapable: false })
  }
  return out
}

// ¿Hay otro teclado real conectado además de `key`? (disparador «otro teclado», M4.T1.S2)
function otherKeyboard(rows, key) {
  for (var i = 0; i < rows.length; i++)
    if (rows[i].kind === "keyboard" && rows[i].key !== key) return true
  return false
}
