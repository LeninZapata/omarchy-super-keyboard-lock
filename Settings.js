.pragma library
// Ajustes (~/.config/omarchy/super-keyboard-lock/settings.json, DATOS.md) y la regla EFECTIVA de
// un dispositivo: sus reglas crudas ("inherit" | "off" | "on", número o null) resueltas contra
// los valores por defecto. Puro (modelo: Settings.js de Super Folder Lock); se prueba con node
// (tests/test-settings.mjs). Leer y escribir el archivo es cosa de Service.qml (A5).

var RULES = ["idleLock", "plugLock", "appLock", "scheduleLock", "maxLock", "clickUnlock", "holdUnlock"]
// [mín, máx] de cada número; fuera de rango cae a su defecto.
var RANGES = {
  idleSeconds: [60, 7200],
  scheduleFrom: [0, 1439],
  scheduleTo: [0, 1439],
  maxLockSeconds: [300, 86400],
  clickCount: [3, 10],
  clickWindowMs: [1000, 10000],
  holdSeconds: [2, 15],
  gateTimeoutSeconds: [30, 3600]
}
var BUTTONS = ["right", "middle"]
var TOP_BOOLS = ["showBarIcon", "notifyOnLock", "showUnlockHint"]
var MAX_APPS = 10

function ruleDefaults() {
  return {
    idleLock: "off", idleSeconds: 600,
    plugLock: "off",
    appLock: "off",
    scheduleLock: "off", scheduleFrom: 1320, scheduleTo: 420,
    maxLock: "on", maxLockSeconds: 1800,
    clickUnlock: "on", clickButton: "right", clickCount: 5, clickWindowMs: 3000,
    holdUnlock: "off", holdKeys: [29, 30], holdSeconds: 5
  }
}

function defaults() {
  return { schemaVersion: 1, showBarIcon: true, gateTimeoutSeconds: 120, notifyOnLock: true,
           showUnlockHint: true, defaults: ruleDefaults(), devices: {} }
}

function inRange(name, v) {
  var r = RANGES[name]
  return typeof v === "number" && Math.floor(v) === v && v >= r[0] && v <= r[1]
}

function validKeys(v) {
  if (!Array.isArray(v) || v.length < 1 || v.length > 3) return false
  for (var i = 0; i < v.length; i++)
    if (typeof v[i] !== "number" || Math.floor(v[i]) !== v[i] || v[i] < 1 || v[i] > 767) return false
  return true
}

// Normaliza el bloque de reglas: en `defaults` solo on/off; en un dispositivo, también inherit/null.
function normRules(raw, isDevice) {
  var src = raw && typeof raw === "object" ? raw : {}
  var base = ruleDefaults()
  var out = {}
  for (var i = 0; i < RULES.length; i++) {
    var k = RULES[i]
    var v = src[k]
    if (v === "on" || v === "off") out[k] = v
    else out[k] = isDevice ? "inherit" : base[k]
  }
  for (var n in RANGES) {
    if (n === "gateTimeoutSeconds") continue
    if (inRange(n, src[n])) out[n] = src[n]
    else out[n] = isDevice ? null : base[n]
  }
  out.clickButton = BUTTONS.indexOf(src.clickButton) !== -1 ? src.clickButton : (isDevice ? null : base.clickButton)
  out.holdKeys = validKeys(src.holdKeys) ? src.holdKeys.slice().sort(function(a, b) { return a - b }) : (isDevice ? null : base.holdKeys)
  return out
}

function normalize(raw) {
  var d = defaults()
  if (!raw || typeof raw !== "object") return d
  for (var b = 0; b < TOP_BOOLS.length; b++)
    if (typeof raw[TOP_BOOLS[b]] === "boolean") d[TOP_BOOLS[b]] = raw[TOP_BOOLS[b]]
  if (inRange("gateTimeoutSeconds", raw.gateTimeoutSeconds)) d.gateTimeoutSeconds = raw.gateTimeoutSeconds
  d.defaults = normRules(raw.defaults, false)
  var devs = raw.devices && typeof raw.devices === "object" ? raw.devices : {}
  for (var key in devs) {
    var x = devs[key]
    if (!x || typeof x !== "object" || typeof key !== "string" || key.length > 200) continue
    var dev = normRules(x, true)
    dev.armed = x.armed === true
    dev.name = typeof x.name === "string" ? x.name.slice(0, 120) : ""
    dev.kind = ["keyboard", "mouse", "touch"].indexOf(x.kind) !== -1 ? x.kind : "keyboard"
    // Días de la franja (B2): máscara de 7 bits, lunes = bit 0 … domingo = bit 6; null = todos.
    dev.scheduleDays = typeof x.scheduleDays === "number" && Math.floor(x.scheduleDays) === x.scheduleDays
      && x.scheduleDays >= 1 && x.scheduleDays <= 127 ? x.scheduleDays : null
    dev.appClasses = Array.isArray(x.appClasses)
      ? x.appClasses.filter(function(c) { return typeof c === "string" && c.length > 0 && c.length <= 200 }).slice(0, MAX_APPS)
      : []
    d.devices[key] = dev
  }
  return d
}

// Regla efectiva de un dispositivo: booleanos + números ya resueltos.
function effective(settings, key) {
  var s = settings && settings.defaults ? settings : defaults()
  var r = (s.devices && s.devices[key]) || {}
  var out = { armed: r.armed === true, appClasses: Array.isArray(r.appClasses) ? r.appClasses : [],
              scheduleDays: typeof r.scheduleDays === "number" && r.scheduleDays >= 1 && r.scheduleDays <= 127 ? r.scheduleDays : 127 }
  for (var i = 0; i < RULES.length; i++) {
    var k = RULES[i]
    var v = r[k] === "on" || r[k] === "off" ? r[k] : s.defaults[k]
    out[k] = v === "on"
  }
  for (var n in RANGES) {
    if (n === "gateTimeoutSeconds") continue
    out[n] = inRange(n, r[n]) ? r[n] : s.defaults[n]
  }
  out.clickButton = BUTTONS.indexOf(r.clickButton) !== -1 ? r.clickButton : s.defaults.clickButton
  out.holdKeys = validKeys(r.holdKeys) ? r.holdKeys : s.defaults.holdKeys
  return out
}

// Copia con un cambio en un dispositivo (crea su entrada si no existe), ya normalizada.
function withDevice(settings, key, field, value, meta) {
  var next = JSON.parse(JSON.stringify(settings || defaults()))
  if (!next.devices) next.devices = {}
  if (!next.devices[key]) next.devices[key] = { armed: false, name: meta && meta.name || "", kind: meta && meta.kind || "keyboard" }
  next.devices[key][field] = value
  return normalize(next)
}

function withDefault(settings, field, value) {
  var next = JSON.parse(JSON.stringify(settings || defaults()))
  if (TOP_BOOLS.indexOf(field) !== -1 || field === "gateTimeoutSeconds") next[field] = value
  else next.defaults[field] = value
  return normalize(next)
}
