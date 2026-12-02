.pragma library
// Clics sin evdev (ESQUEMA M3.T2.S2): si no hay ningún ratón legible por /dev/input, los N clics se
// cuentan con un atajo de Hyprland en el botón, SIN consumirlo (la app sigue recibiendo el clic).
// Solo existe mientras haya algo bloqueado que se suelte con clics. Se guarda en _G y se quita con
// :remove(): nunca hl.unbind, que borraría también lo que otros (Omarchy: clic central) atan ahí.
// Puro; se prueba con node (tests/test-binds.mjs).

var CODES = { right: "mouse:273", middle: "mouse:274" }
var DESC = "Super Keyboard Lock"
var IPC = "omarchy-shell leninzapata.super-keyboard-lock click "

// Botones que hacen falta ahora: los de los bloqueados con clickUnlock, solo si ningún ratón
// SIN bloquear se puede leer por evdev (si se puede, cuenta el lector y no se duplica).
function needed(rows, locks, rulesFor) {
  var keys = Object.keys(locks || {})
  if (!keys.length) return []
  for (var i = 0; i < rows.length; i++) {
    var r = rows[i]
    if ((r.kind === "mouse" || r.kind === "touch") && r.readable && !locks[r.key]) return []
  }
  var out = []
  for (var j = 0; j < keys.length; j++) {
    var e = rulesFor(keys[j])
    if (e.clickUnlock && out.indexOf(e.clickButton) === -1) out.push(e.clickButton)
  }
  return out.sort()
}

function globalName(button) { return "skl_click_" + button }

function luaAdd(button) {
  var g = "_G." + globalName(button)
  return "if " + g + " then pcall(function() " + g + ":remove() end) end "
    + g + " = hl.bind(\"" + CODES[button] + "\", hl.dsp.exec_cmd(\"" + IPC + button + "\"), "
    + "{ non_consuming = true, description = \"" + DESC + "\" })"
}

function luaRemove(button) {
  var g = "_G." + globalName(button)
  return "if " + g + " then pcall(function() " + g + ":remove() end) " + g + " = nil end"
}

// Qué órdenes Lua mandar para pasar de `applied` a `want` (listas de botones).
function diff(applied, want) {
  var out = []
  for (var i = 0; i < want.length; i++) if (applied.indexOf(want[i]) === -1) out.push(luaAdd(want[i]))
  for (var j = 0; j < applied.length; j++) if (want.indexOf(applied[j]) === -1) out.push(luaRemove(applied[j]))
  return out
}
