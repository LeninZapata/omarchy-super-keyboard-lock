import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons as Commons
import "Settings.js" as Settings
import "Unlock.js" as Unlock
import "Lock.js" as Lock
import "Watchdog.js" as Watchdog
import "Devices.js" as Devices
import "Triggers.js" as Triggers
import "Binds.js" as Binds

// Servicio del plugin: vive mientras el shell corre (keepLoaded). Lleva la lista de
// dispositivos, lo bloqueado y las reglas, habla con los auxiliares bin/skl-* y expone
// el IPC (PLAN.md §1 Accesos). Invariante: nunca un teclado muerto (CLAUDE.md).
Item {
  id: root

  // Los inyecta el shell si existen.
  property var shell: null
  property var manifest: null

  readonly property string pluginId: "leninzapata.super-keyboard-lock"
  readonly property string binDir: String(Qt.resolvedUrl("bin")).replace(/^file:\/\//, "")

  // ---------------------------------------------------------------- estado (DATOS.md)
  // Filas de bin/skl-devices: [{key, name, kind, lockable, readable, hyprNames, eventPaths}].
  property var rows: []
  property var others: []
  property var relays: []                  // virtuales que repiten un ratón tomado (skl-devices)
  // {key: {hyprNames, reason, lockedAt, until}} — copia en memoria de state.json.
  property var locks: ({})
  readonly property int lockedCount: Object.keys(locks).length
  property string lastError: ""
  // Ajustes y reglas (Settings.js) ← settings.json (DATOS.md). Escribe solo saveSettings.
  property var settings: Settings.defaults()
  readonly property string configDir: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/omarchy/super-keyboard-lock"
  property bool storageReady: false

  function rulesFor(key) { return Settings.effective(settings, key) }

  // Lo que pinta el popup: filas + guardados desconectados, con armado, bloqueo y candado.
  readonly property var deviceList: Devices.merge(rows, settings, locks, Lock.unlockCapable(rows, locks, rulesFor))

  function applySettingsText(raw) {
    var parsed = null
    try { parsed = JSON.parse(raw && raw.trim().length > 0 ? raw : "{}") } catch (e) { parsed = null }
    // Archivo roto: valores por defecto y el archivo NO se pisa hasta el próximo cambio.
    settings = Settings.normalize(parsed)
  }

  function saveSettings(next) {
    settings = Settings.normalize(next)
    settingsFile.setText(JSON.stringify(settings, null, 2) + "\n")
    // La escritura atómica crea un archivo nuevo con la máscara por defecto: 600 otra vez.
    chmodTimer.restart()
  }

  function setDeviceRule(key, field, value) {
    var r = row(key)
    var saved = settings.devices && settings.devices[key]
    var meta = r ? { name: r.name, kind: r.kind } : (saved ? { name: saved.name, kind: saved.kind } : null)
    saveSettings(Settings.withDevice(settings, key, field, value, meta))
  }
  function setDefaultRule(field, value) { saveSettings(Settings.withDefault(settings, field, value)) }
  // El interruptor del popup (sin puerta). Desarmar no suelta lo ya bloqueado.
  function setArmed(key, on) { setDeviceRule(key, "armed", !!on) }

  Timer {
    id: chmodTimer
    interval: 400
    onTriggered: Quickshell.execDetached(["chmod", "600", root.configDir + "/settings.json"])
  }

  Process {
    id: initProc
    command: ["sh", "-c", 'mkdir -p "$1" && chmod 700 "$1" && { [ ! -e "$1/settings.json" ] || chmod 600 "$1/settings.json"; }', "skl-init", root.configDir]
    onExited: root.storageReady = true
  }

  FileView {
    id: settingsFile
    path: root.storageReady ? root.configDir + "/settings.json" : ""
    watchChanges: true
    atomicWrites: true
    printErrors: false
    onLoaded: root.applySettingsText(text())
    onLoadFailed: if (root.storageReady) root.applySettingsText("{}")
    onFileChanged: reload()
  }

  function row(key) {
    for (var i = 0; i < rows.length; i++) if (rows[i].key === key) return rows[i]
    return null
  }

  function isLocked(key) { return locks[key] !== undefined }

  // ---------------------------------------------------------------- dispositivos (M1)
  function refresh() {
    if (devicesProc.running) { refreshAgain = true; return }
    devicesProc.running = true
  }
  property bool refreshAgain: false

  // Conectar / desconectar (M1.T2.S1): udev avisa; se espera a que se calme y se relee la lista.
  Process {
    id: udevMon
    command: ["udevadm", "monitor", "--udev", "--subsystem-match=input"]
    running: true
    stdout: SplitParser {
      onRead: function(line) { if (/\b(add|remove)\b/.test(line)) hotplugTimer.restart() }
    }
    onExited: udevRestart.restart()
  }
  Timer { id: udevRestart; interval: 5000; onTriggered: udevMon.running = true }
  Timer { id: hotplugTimer; interval: 800; onTriggered: root.refresh() }

  Process {
    id: devicesProc
    command: ["python3", "-I", root.binDir + "/skl-devices"]
    stdout: StdioCollector {
      onStreamFinished: {
        var r = null
        try { r = JSON.parse(text.trim().split("\n").pop()) } catch (e) { r = null }
        if (r && r.ok && r.data) {
          root.relays = r.data.relays || []   // antes que rows: onRowsChanged ya lanza el lector con ellos
          root.rows = r.data.rows || []
          root.others = r.data.others || []
        }
        if (root.refreshAgain) { root.refreshAgain = false; Qt.callLater(root.refresh) }
      }
    }
  }

  // ---------------------------------------------------------------- bloqueo (M2)
  // reason: manual | idle | plug | app | schedule. until: ISO o "-".
  // Devuelve "" si se pidió, o el motivo del candado (Lock.canLock). Los disparadores
  // automáticos exigen que el dispositivo esté armado; el bloqueo a mano del popup también (A6).
  function lock(key, reason, until, requireArmed) {
    var c = Lock.canLock(rows, locks, rulesFor, key, !!requireArmed)
    if (!c.ok) return c.why
    var r = row(key)
    // El tiempo máximo vale para TODOS los motivos, también el bloqueo a mano.
    if (!until || until === "-") {
      var e = rulesFor(key)
      until = e.maxLock ? new Date(Date.now() + e.maxLockSeconds * 1000).toISOString() : "-"
    }
    pending = withKey(pending, key, true)
    helper(["off", key, reason || "manual", until].concat(r.hyprNames), function(res) {
      root.pending = withKey(root.pending, key, false)
      // Un bloqueo fallido puede dejar algo apagado en el estado: el vigía también arranca entonces.
      if (res.ok || root.lockedCount > 0) root.startWatchdog()
      if (res.ok && reason && reason !== "manual") root.notifyLocked(key, reason)
      root.evaluateSoon()
    })
    return ""
  }

  // Soltar con una SALIDA (clics, combinación, popup): su motivo queda pospuesto hasta que deje
  // de cumplirse (H1), para que el disparador no lo vuelva a bloquear al instante.
  function unlock(key) {
    var l = locks[key]
    if (l && l.reason && l.reason !== "manual") suppress(key, l.reason)
    release(key)
  }
  function unlockAll() {
    for (var k in locks) if (locks[k].reason && locks[k].reason !== "manual") suppress(k, locks[k].reason)
    helper(["on-all"], null)
  }
  function release(key) {
    pending = withKey(pending, key, true)
    helper(["on", key], function() { root.pending = withKey(root.pending, key, false); root.evaluateSoon() })
  }

  // Cola de llamadas a bin/skl-lock: una a la vez, cada una devuelve el estado entero.
  property var queue: []
  property var currentCall: null
  property bool callExited: false
  property bool callRead: false

  function helper(args, cb) {
    queue = queue.concat([{ args: args, cb: cb }])
    pump()
  }

  function pump() {
    if (currentCall !== null || hungKilled || queue.length === 0) return
    currentCall = queue[0]
    queue = queue.slice(1)
    callExited = false
    callRead = false
    lockProc.exec(["python3", "-I", binDir + "/skl-lock"].concat(currentCall.args))
    hungTimer.restart()
  }

  function finishCall(text) {
    hungTimer.stop()
    var call = currentCall
    var r = null
    try { r = JSON.parse(String(text).trim().split("\n").pop()) } catch (e) { r = null }
    if (!r || typeof r.ok !== "boolean") r = { ok: false, error: "internal", data: null }
    if (r.data && r.data.state && r.data.state.locks) locks = r.data.state.locks
    lastError = r.ok ? "" : String(r.error || "internal")
    currentCall = null
    if (call && call.cb) call.cb(r)
    pump()
  }

  Process {
    id: lockProc
    stdout: StdioCollector {
      id: lockOut
      onStreamFinished: {
        if (root.hungKilled) return
        root.callRead = true
        if (root.callExited) root.finishCall(text)
      }
    }
    onExited: {
      if (root.hungKilled) { root.hungKilled = false; hungRetry.restart(); return }
      root.callExited = true
      if (root.callRead) root.finishCall(lockOut.text)
    }
  }

  // Orden colgada (M2.T1.S3): skl-lock ya mata cada hyprctl a los 3 s, así que pasar de 20 s
  // es que algo se trabó. Se termina y se enciende lo de esa llamada: ante la duda, teclado vivo.
  Timer {
    id: hungTimer
    interval: 20000
    onTriggered: {
      if (root.currentCall === null) return
      var args = root.currentCall.args
      // Las señales del proceso muerto llegan después: se ignoran, y el encendido sale tras su
      // onExited (si no, la orden nueva se daría por terminada con la salida vacía de la vieja).
      root.hungKilled = true
      root.hungRetryArgs = args[0] === "off" ? ["on", args[1]] : ["on-all"]
      root.currentCall = null
      root.lastError = "hung"
      lockProc.running = false
    }
  }
  property bool hungKilled: false
  property var hungRetryArgs: null
  Timer {
    id: hungRetry
    interval: 200
    onTriggered: { var a = root.hungRetryArgs; root.hungRetryArgs = null; if (a) root.helper(a, null); else root.pump() }
  }

  // ---------------------------------------------------------------- popup (M6)
  // Motivo del último bloqueo negado (Lock.canLock); se borra solo a los 6 s.
  property string refusal: ""
  Timer { id: refusalTimer; interval: 6000; onTriggered: root.refusal = "" }

  // El bloqueo a mano del popup exige que el dispositivo esté armado.
  function lockFromPopup(key) {
    var why = lock(key, "manual", "-", true)
    refusal = why
    if (why !== "") refusalTimer.restart()
  }

  // ---------------------------------------------------------------- ventana de reglas (M7)
  // Tras la puerta PAM. rulesKey "" = pestaña Ajustes. La puerta se cierra sola a
  // gateTimeoutSeconds sin tocar nada, al cerrar la ventana y al bloquearse la pantalla.
  property bool windowOpen: false
  property bool gateOpen: false
  property string rulesKey: ""
  property string lastRulesKey: ""
  property double lastActivity: 0
  property var clientClasses: []

  function openRules(key) { rulesKey = key; lastRulesKey = key; openWindow() }
  function openSettings() { rulesKey = ""; openWindow() }
  function showRules(key) { rulesKey = key; touch() }
  function touch() { lastActivity = Date.now() }

  // Se abre siempre en la puerta, que es pequeña: el tamaño va en la regla para que nazca así y
  // no se vea grande un instante. Tras la puerta crece al contenido (fitWindow).
  readonly property string windowRuleLua: 'local m = { title = "^Super Keyboard Lock$" } '
    + 'local r = { name = "super-keyboard-lock-window", float = true, center = true, size = { 460, 360 }, ["hyprbars:no_bar"] = true } '
    + 'if o and o.window then o.window(m, r) else r.match = m hl.window_rule(r) end'

  // Hyprland no atiende el cambio de tamaño que pide la app en una flotante ya abierta: se lo
  // pide el servicio (resize exacto) y luego la centra. Modelo: Super Folder Lock.
  function fitWindow(w, h) {
    var sel = 'window = "title:^Super Keyboard Lock$"'
    Quickshell.execDetached(["sh", "-c", 'hyprctl dispatch "$1" >/dev/null; hyprctl dispatch "$2" >/dev/null', "skl-fit",
      'hl.dsp.window.resize({ x = ' + Math.round(w) + ', y = ' + Math.round(h) + ', ' + sel + ' })',
      'hl.dsp.window.center({ ' + sel + ' })'])
  }

  function openWindow() {
    if (windowOpen) {
      Quickshell.execDetached(["hyprctl", "dispatch", 'hl.dsp.focus({ window = "title:^Super Keyboard Lock$" })'])
      return
    }
    ruleProc.exec(["hyprctl", "eval", windowRuleLua])
  }
  Process {
    id: ruleProc
    onExited: { root.gateOpen = false; root.windowOpen = true }
  }
  function closeWindow() {
    stopRecord()
    windowOpen = false
    gateOpen = false
  }
  function openGate() {
    gateOpen = true
    touch()
    clientsProc.running = true
  }
  Timer {
    interval: 5000
    repeat: true
    running: root.windowOpen && root.gateOpen
    onTriggered: if (Date.now() - root.lastActivity > root.settings.gateTimeoutSeconds * 1000) { root.stopRecord(); root.gateOpen = false }
  }

  // Apps para la regla «app delante»: las ventanas abiertas ahora + las ya elegidas.
  Process {
    id: clientsProc
    command: ["hyprctl", "clients", "-j"]
    stdout: StdioCollector {
      onStreamFinished: {
        var out = []
        try {
          var l = JSON.parse(text)
          for (var i = 0; i < l.length; i++) {
            var c = String(l[i].class || "")
            if (c !== "" && c !== "org.quickshell" && out.indexOf(c) === -1) out.push(c)
          }
        } catch (e) {}
        root.clientClasses = out.sort()
      }
    }
  }
  function appChoices(selected) {
    var out = clientClasses.slice()
    for (var i = 0; i < selected.length; i++) if (out.indexOf(selected[i]) === -1) out.push(selected[i])
    return out.sort()
  }

  // Grabar la combinación (M3.T3.S2, H3): el lector corre en modo grabar con los teclados legibles.
  property string recordingKey: ""        // "*" = valores por defecto
  readonly property bool canRecord: rows.some(function(r) { return r.kind === "keyboard" && r.readable })
  function startRecord(key) {
    var paths = []
    for (var i = 0; i < rows.length; i++) if (rows[i].kind === "keyboard" && rows[i].readable) paths = paths.concat(rows[i].eventPaths)
    if (!paths.length) return
    recordingKey = key === "" ? "*" : key
    recordPaths = paths
    touch()
  }
  function stopRecord() { recordingKey = ""; recordPaths = [] }

  DeviceWindow {
    service: root
    strings: strings
    visible: root.windowOpen
    onVisibleChanged: if (!visible && root.windowOpen) root.closeWindow()
  }

  property var panels: []
  function registerPanel(p) { if (panels.indexOf(p) === -1) panels = panels.concat([p]) }
  function unregisterPanel(p) { panels = panels.filter(function(x) { return x !== p }) }

  // ---------------------------------------------------------------- salidas (M3)
  // El lector evdev solo corre con algo bloqueado o mientras la ventana ⚙ graba (H3).
  // Se reinicia cuando cambian sus argumentos (filas, locks, reglas).
  property var recordPaths: []
  property var clickTimes: ({})
  property string readerKey: ""
  property int lastUnlockAt: 0

  onLocksChanged: updateReader()

  // Super Mouse Gestures (0.1.3): con algo bloqueado, un gesto podría mandar atajos de teclado, así que
  // se le pide una PAUSA por su IPC (no se apaga: su ajuste no cambia y al soltarlo todo vuelve solo).
  // Al pausar suelta el ratón y su virtual desaparece: los clics de desbloqueo vuelven a leerse del
  // ratón real (relays se refresca por udev). Sin ese plugin instalado la orden no hace nada.
  readonly property bool gesturesPaused: lockedCount > 0
  onGesturesPausedChanged: syncGestures()
  function syncGestures() {
    Quickshell.execDetached(["omarchy-shell", "leninzapata.super-mouse-gestures",
                             gesturesPaused ? "pause" : "resume", "keyboard-lock"])
  }
  onRowsChanged: { updateReader(); evaluateSoon() }
  onSettingsChanged: { updateReader(); evaluateSoon() }
  onRecordPathsChanged: updateReader()
  onRelaysChanged: updateReader()

  function updateReader() {
    var args = Unlock.readerArgs(rows, locks, rulesFor, recordPaths, relays)
    var key = args ? JSON.stringify(args) : ""
    if (key === readerKey && (readerProc.running || key === "")) return
    // Nunca parar y relanzar en el mismo tick: Quickshell entra en un bucle de salidas (miles por
    // segundo, el lector nunca vivo y el shell a media CPU). Se para, onExited espera y relanza.
    if (readerProc.running) { readerKey = ""; readerProc.running = false; return }
    readerKey = key
    if (!args) return
    readerProc.command = ["python3", "-I", binDir + "/skl-reader"].concat(args)
    readerProc.running = true
  }

  // Un evento del lector. Nunca trae una tecla: solo click / hold / record (ver bin/skl-reader).
  function onReaderEvent(e) {
    if (e.event === "click") {
      var r = Unlock.onClick(clickTimes, e.button, Date.now(), locks, rulesFor)
      clickTimes = r.clickTimes
      for (var i = 0; i < r.unlock.length; i++) unlock(r.unlock[i])
      if (r.unlock.length) lastUnlockAt = Date.now()
    } else if (e.event === "record" && recordingKey !== "" && gateOpen) {
      if (recordingKey === "*") setDefaultRule("holdKeys", e.codes)
      else setDeviceRule(recordingKey, "holdKeys", e.codes)
      stopRecord()
      touch()
    } else if (e.event === "hold") {
      var keys = Unlock.onHold(e.combo, locks, rulesFor)
      for (var j = 0; j < keys.length; j++) unlock(keys[j])
      if (keys.length) lastUnlockAt = Date.now()
    }
  }

  Process {
    id: readerProc
    stdout: SplitParser {
      onRead: function(line) {
        var e = null
        try { e = JSON.parse(line) } catch (err) { e = null }
        if (e && e.event) root.onReaderEvent(e)
      }
    }
    // Parado por updateReader o muerto solo (un dispositivo desconectado): se relanza con lo
    // vigente tras una pausa, que además acota el ritmo si muriera nada más arrancar.
    onExited: readerRestart.restart()
  }
  Timer { id: readerRestart; interval: 500; onTriggered: root.updateReader() }

  // ---------------------------------------------------------------- clics sin evdev (M3.T2.S2)
  readonly property var bindWant: Binds.needed(rows, locks, rulesFor)
  property var bindApplied: []
  onBindWantChanged: applyBinds()
  function applyBinds() {
    var cmds = Binds.diff(bindApplied, bindWant)
    for (var i = 0; i < cmds.length; i++) Quickshell.execDetached(["hyprctl", "eval", cmds[i]])
    bindApplied = bindWant.slice()
  }

  // ---------------------------------------------------------------- disparadores (M4)
  property var pending: ({})          // {key: true} con una orden en vuelo
  property var suppressed: ({})       // {key: [reason…]} pospuestos por una salida (H1)
  property var idleState: ({})        // {segundos: isIdle}
  property string activeClass: ""
  property bool screenLocked: false
  property bool screenPolled: false
  property string lastTrigger: ""

  function withKey(obj, key, on) {
    var n = {}
    for (var k in obj) if (k !== key) n[k] = obj[k]
    if (on) n[key] = true
    return n
  }
  function suppress(key, reason) {
    var n = {}
    for (var k in suppressed) n[k] = suppressed[k]
    var l = (n[key] || []).filter(function(x) { return x !== reason })
    n[key] = l.concat([reason])
    suppressed = n
  }

  readonly property var idleThresholds: Triggers.idleThresholds(rows, rulesFor)
  readonly property bool anyArmed: deviceList.some(function(d) { return d.armed && d.connected })

  property bool evalQueued: false
  function evaluateSoon() {
    if (evalQueued) return
    evalQueued = true
    Qt.callLater(evaluate)
  }
  function evaluate() {
    evalQueued = false
    var now = new Date()
    var d = Triggers.decide({
      now: now.getTime(), minute: now.getHours() * 60 + now.getMinutes(), weekday: (now.getDay() + 6) % 7,
      rows: rows, locks: locks, rulesFor: rulesFor,
      idleFor: function(sec) { return root.idleState[sec] === true },
      activeClass: activeClass, screenLocked: screenLocked, suppressed: suppressed, pending: pending
    })
    if (JSON.stringify(d.suppressed) !== JSON.stringify(suppressed)) suppressed = d.suppressed
    for (var i = 0; i < d.unlock.length; i++) {
      if (d.unlock[i].suppress) suppress(d.unlock[i].key, d.unlock[i].suppress)
      release(d.unlock[i].key)
    }
    for (var j = 0; j < d.lock.length; j++) {
      var why = lock(d.lock[j].key, d.lock[j].reason, d.lock[j].until, true)
      if (why === "") lastTrigger = d.lock[j].reason
    }
  }

  onActiveClassChanged: evaluateSoon()
  onScreenLockedChanged: { if (screenLocked && windowOpen) closeWindow(); evaluateSoon() }

  // Inactividad del equipo: un IdleMonitor por umbral distinto. Respeta inhibidores (un vídeo
  // que impide el reposo tampoco cuenta como «me fui»).
  Instantiator {
    model: root.idleThresholds
    delegate: IdleMonitor {
      required property var modelData
      timeout: modelData
      respectInhibitors: true
      onIsIdleChanged: {
        var n = {}
        for (var k in root.idleState) n[k] = root.idleState[k]
        n[modelData] = isIdle
        root.idleState = n
        root.evaluateSoon()
      }
    }
  }

  // Franja horaria y tiempo máximo: se revisan cada 15 s mientras haya algo armado o bloqueado.
  Timer {
    interval: 15000
    repeat: true
    running: root.anyArmed || root.lockedCount > 0
    onTriggered: root.evaluate()
  }

  // Pantalla bloqueada (M4.T2): el servicio omarchy.lock, si el shell lo expone (cambia en el acto,
  // ya al PEDIR el bloqueo); si no, `omarchy-shell lock isLocked` cada segundo mientras haga falta.
  readonly property var lockService: shell && typeof shell.firstPartyServiceFor === "function" ? shell.firstPartyServiceFor("omarchy.lock") : null
  readonly property bool lockServiceOk: !!lockService && lockService.locked !== undefined
  Binding {
    target: root
    property: "screenLocked"
    value: root.lockServiceOk ? !!root.lockService.locked : root.screenPolled
  }
  Timer {
    interval: 1000
    repeat: true
    running: !root.lockServiceOk && (root.anyArmed || root.lockedCount > 0 || root.screenLocked)
    onTriggered: if (!screenProc.running) screenProc.exec(["omarchy-shell", "lock", "isLocked"])
  }
  Process {
    id: screenProc
    stdout: StdioCollector { onStreamFinished: root.screenPolled = text.trim() === "true" }
  }

  // Aviso al bloquearse solo (M4.T3.S1), con la salida si showUnlockHint.
  function notifyLocked(key, reason) {
    if (!settings.notifyOnLock) return
    var r = row(key)
    var e = rulesFor(key)
    var body = strings.t("row.locked." + reason)
    if (settings.showUnlockHint) {
      var hints = []
      if (e.clickUnlock) hints.push(strings.t("hint.clicks").replace("%1", e.clickCount).replace("%2", strings.t("button." + e.clickButton)))
      if (e.holdUnlock) hints.push(strings.t("hint.hold").replace("%1", e.holdSeconds))
      if (hints.length) body += " · " + hints.join(" · ")
    }
    // Nombre del receptor + qué es: «2.4G Mouse · teclado» (un kit se llama «Mouse» y es un teclado).
    var title = !r ? key : (r.pairName || r.name) + " · " + strings.t("kind." + r.kind)
    Quickshell.execDetached(["notify-send", "-a", "Super Keyboard Lock", "-i", "input-keyboard", title, body])
  }

  // ---------------------------------------------------------------- seguridad (M5, M2.T2.S2)
  readonly property string runDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/run/user/1000") + "/super-keyboard-lock"
  property int shellPid: 0

  function startWatchdog() {
    var cmd = Watchdog.command(shellPid, binDir + "/skl-lock", runDir)
    if (cmd) Quickshell.execDetached(cmd)
  }

  Process {
    id: pidProc
    command: ["sh", "-c", "echo $PPID"]
    stdout: StdioCollector {
      onStreamFinished: root.shellPid = parseInt(text.trim(), 10) || 0
    }
  }

  // Mientras haya algo bloqueado, el vigía se relanza si murió (flock: uno solo).
  Timer {
    interval: 30000
    repeat: true
    running: root.lockedCount > 0
    onTriggered: root.startWatchdog()
  }

  // Una recarga de Hyprland enciende todo: se vuelve a apagar lo vigente y se relee la lista.
  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (!event) return
      if (event.name === "activewindow") {
        root.activeClass = String(event.data || "").split(",")[0]
        return
      }
      if (event.name === "configreloaded") {
        // La recarga borra nuestros atajos de clic: se vuelven a poner.
        root.bindApplied = []
        root.applyBinds()
        if (root.lockedCount > 0) root.helper(["reapply"], null)
        root.refresh()
      }
    }
  }

  // ---------------------------------------------------------------- arranque
  // Todo empieza desbloqueado: se enciende lo que haya dejado un shell anterior y se borra el estado.
  Process {
    id: activeProc
    command: ["hyprctl", "activewindow", "-j"]
    stdout: StdioCollector {
      onStreamFinished: { try { root.activeClass = String(JSON.parse(text).class || "") } catch (e) {} }
    }
  }

  Component.onCompleted: {
    activeProc.running = true
    initProc.running = true
    pidProc.running = true
    refresh()
    helper(["on-all"], null)
  }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }
  readonly property var translations: strings

  // IPC: omarchy-shell leninzapata.super-keyboard-lock <fn>
  // Para scripts y SSH. `status` solo devuelve números y banderas, nunca nombres.
  Commons.ShellIpc {
    target: root.pluginId

    function status(): string {
      return JSON.stringify({
        version: root.manifest && root.manifest.version ? root.manifest.version : "",
        rows: root.rows.length,
        locked: root.lockedCount,
        busy: root.currentCall !== null,
        lastError: root.lastError,
        screenLocked: root.screenLocked,
        lockSource: root.lockServiceOk ? "service" : "poll",
        idle: root.idleThresholds,
        lastTrigger: root.lastTrigger,
        windowOpen: root.windowOpen,
        gateOpen: root.gateOpen,
        recording: root.recordingKey !== "",
        clickBinds: root.bindApplied,
        suppressed: Object.keys(root.suppressed).length,
        shellPid: root.shellPid
      })
    }
    function refresh(): string { root.refresh(); return "ok" }
    function lock(key: string): string { var w = root.lock(key, "manual", "-", false); return w === "" ? "ok" : w }
    function unlock(key: string): string { root.unlock(key); return "ok" }
    function unlockAll(): string { root.unlockAll(); return "ok" }
    function locked(key: string): string { return root.isLocked(key) ? "yes" : "no" }
    // Cambia una regla de un dispositivo (value en JSON); Settings.js la valida. Va a settings.json.
    function setRule(key: string, field: string, value: string): string {
      var v = null
      try { v = JSON.parse(value) } catch (e) { return "bad-json" }
      root.setDeviceRule(key, field, v)
      return "ok"
    }
    // Lo llama el atajo de Hyprland de los clics sin evdev (Binds.js). Solo "right" o "middle".
    function click(button: string): string {
      if (button !== "right" && button !== "middle") return "bad"
      root.onReaderEvent({ event: "click", button: button })
      return "ok"
    }
    function openRules(key: string): string { root.openRules(key); return "ok" }
    function openSettings(): string { root.openSettings(); return "ok" }
    function closeWindow(): string { root.closeWindow(); return "ok" }
    function openPopup(): string { if (root.panels.length === 0) return "no-panel"; root.panels[0].open(); return "ok" }
    function closePopup(): string { for (var i = 0; i < root.panels.length; i++) root.panels[i].close(); return "ok" }
    function arm(key: string, on: string): string { root.setArmed(key, on === "true" || on === "1"); return "ok" }
    function list(): string {
      // Las keys de los dispositivos y su estado, nunca teclas ni reglas.
      return JSON.stringify(root.deviceList.map(function(d) { return { key: d.key, armed: d.armed, locked: d.locked, connected: d.connected, capable: d.unlockCapable } }))
    }
  }
}
