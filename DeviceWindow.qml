import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Ventana flotante de reglas (ESQUEMA M7.T2-T3): primero la puerta PAM; después las reglas de un
// dispositivo (Por defecto / No / Sí y −/+) o la pestaña Ajustes (valores por defecto y generales).
// Ningún TextInput: números con −/+, apps elegidas de las ventanas abiertas, combinación grabada.
// No guarda nada: cada cambio va al servicio (Settings.js valida).
FloatingWindow {
  id: win

  property var service: null
  property var strings: null

  // ------------------------------------------------------------------ tema (piel de Super Folder Lock)
  readonly property color bg: Color.menu.background
  readonly property color fg: Color.menu.text
  readonly property color accent: Color.accent
  readonly property color mutedFg: Util.alpha(fg, 0.55)
  readonly property color lineColor: Util.alpha(fg, 0.14)
  readonly property color chipBg: Util.alpha(fg, 0.07)
  readonly property color errorColor: "#e06c75"
  readonly property string fontFamily: Style.font.menuFamily

  title: "Super Keyboard Lock"
  color: bg
  // Puerta pequeña; tras ella, alta según lo que haya que enseñar (tope: la pantalla).
  readonly property int gateWidth: 460
  readonly property int gateHeight: 360
  readonly property int rulesWidth: 600
  readonly property int maxHeight: Math.min(880, screen ? screen.height - 80 : 880)
  readonly property int rulesHeight: Math.max(gateHeight, Math.min(maxHeight, Math.ceil(col.implicitHeight + 2 * Style.spacing.panelPadding)))
  implicitWidth: gated ? gateWidth : rulesWidth
  implicitHeight: gated ? gateHeight : rulesHeight

  function t(k) { return strings ? strings.t(k) : k }
  function dismiss() { if (service) service.closeWindow() }

  readonly property bool gated: !service || !service.gateOpen
  // "" = pestaña Ajustes; si no, el dispositivo.
  readonly property string key: service ? service.rulesKey : ""
  readonly property var settings: service ? service.settings : null
  readonly property var dev: {
    if (!service || key === "") return null
    var l = service.deviceList
    for (var i = 0; i < l.length; i++) if (l[i].key === key) return l[i]
    return null
  }
  readonly property var raw: !settings ? ({}) : key === "" ? settings.defaults : (settings.devices[key] || {})
  readonly property bool isDevice: key !== ""

  function ruleValue(f) { var v = raw[f]; return isDevice ? (v === "on" || v === "off" ? v : "inherit") : (v || "off") }
  function numValue(f) {
    var v = raw[f]
    return (v === null || v === undefined) && settings ? settings.defaults[f] : v
  }
  function setRule(f, v) {
    if (!service) return
    service.touch()
    if (isDevice) service.setDeviceRule(key, f, v)
    else service.setDefaultRule(f, v)
  }
  function step(f, delta, min, max) { setRule(f, Math.max(min, Math.min(max, numValue(f) + delta))) }

  function minutes(sec) { return Math.round(sec / 60) + " min" }
  function clock(m) { var h = Math.floor(m / 60), mm = m % 60; return (h < 10 ? "0" : "") + h + ":" + (mm < 10 ? "0" : "") + mm }
  // Nombres de teclas evdev comunes (para enseñar la combinación grabada).
  readonly property var keyNames: ({ 1: "Esc", 14: "⌫", 15: "Tab", 28: "Enter", 29: "Ctrl", 42: "Shift", 54: "Shift R",
    56: "Alt", 57: "Space", 97: "Ctrl R", 100: "AltGr", 125: "Super", 126: "Super R", 16: "Q", 17: "W", 18: "E", 19: "R",
    20: "T", 21: "Y", 22: "U", 23: "I", 24: "O", 25: "P", 30: "A", 31: "S", 32: "D", 33: "F", 34: "G", 35: "H", 36: "J",
    37: "K", 38: "L", 44: "Z", 45: "X", 46: "C", 47: "V", 48: "B", 49: "N", 50: "M", 2: "1", 3: "2", 4: "3", 5: "4",
    6: "5", 7: "6", 8: "7", 9: "8", 10: "9", 11: "0", 59: "F1", 60: "F2", 61: "F3", 62: "F4", 63: "F5", 64: "F6",
    65: "F7", 66: "F8", 67: "F9", 68: "F10", 87: "F11", 88: "F12" })
  function combo(codes) {
    if (!codes || !codes.length) return "—"
    return codes.map(function(c) { return keyNames[c] || ("#" + c) }).join(" + ")
  }

  readonly property var triOptions: [{ value: "inherit", label: t("opt.default") }, { value: "off", label: t("opt.no") }, { value: "on", label: t("opt.yes") }]
  readonly property var biOptions: [{ value: "off", label: t("opt.no") }, { value: "on", label: t("opt.yes") }]

  // ------------------------------------------------------------------ puerta
  FocusScope {
    id: gate
    anchors.fill: parent
    visible: win.gated
    focus: win.gated
    property string errorKey: ""
    property int triesLeft: 0
    property int waitSeconds: 0

    Auth {
      id: auth
      onSucceeded: { gate.errorKey = ""; if (win.service) win.service.openGate() }
      onFailed: function(left, wait) {
        gate.triesLeft = left
        gate.waitSeconds = wait
        gate.errorKey = wait > 0 ? "gate.locked" : "gate.wrong"
        if (wait > 0) waitTimer.restart()
        field.clear()
        field.forceActiveFocus()
      }
    }
    Timer {
      id: waitTimer
      interval: 1000
      repeat: true
      onTriggered: { gate.waitSeconds = Math.max(0, gate.waitSeconds - 1); if (gate.waitSeconds === 0) { stop(); gate.errorKey = "" } }
    }

    Column {
      anchors.centerIn: parent
      width: Math.min(parent.width - Style.space(40), Style.space(420))
      spacing: Style.space(12)
      Text { anchors.horizontalCenter: parent.horizontalCenter; text: "󰌾"; color: win.accent; font.family: win.fontFamily; font.pixelSize: Style.font.title * 3 }
      Text { anchors.horizontalCenter: parent.horizontalCenter; text: win.t("plugin.name"); color: win.fg; font.family: win.fontFamily; font.pixelSize: Style.font.title; font.weight: Font.DemiBold }
      Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: win.t("gate.hint"); color: win.mutedFg; font.family: win.fontFamily; font.pixelSize: Style.font.body }
      PasswordField {
        id: field
        width: parent.width
        focus: true
        placeholder: auth.busy ? win.t("gate.busy") : win.t("gate.placeholder")
        busy: auth.busy || gate.waitSeconds > 0
        onSubmitted: function(password) { auth.submit(password) }
        onEscaped: win.dismiss()
      }
      Text {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        visible: gate.errorKey !== ""
        text: gate.errorKey === "gate.locked" ? win.t("gate.locked").replace("%1", gate.waitSeconds)
          : gate.errorKey === "gate.wrong" ? win.t("gate.wrong").replace("%1", gate.triesLeft) : ""
        color: win.errorColor
        font.family: win.fontFamily
        font.pixelSize: Style.font.caption
      }
    }
  }
  onGatedChanged: {
    if (visible) fitTimer.restart()
    if (gated) Qt.callLater(function() { field.forceActiveFocus() }); else Qt.callLater(function() { body.forceActiveFocus() })
  }
  // Cambiar de pestaña o encender una regla (sale su −/+) cambia el alto: se ajusta con pausa
  // para no pedir un resize por cada línea que se recoloca.
  onRulesHeightChanged: if (visible && !gated) fitTimer.restart()
  Timer { id: fitTimer; interval: 120; onTriggered: if (win.service) win.service.fitWindow(win.implicitWidth, win.implicitHeight) }

  // ------------------------------------------------------------------ reglas
  FocusScope {
    id: body
    anchors.fill: parent
    visible: !win.gated
    Keys.onEscapePressed: win.dismiss()

    Flickable {
      id: flick
      anchors.fill: parent
      anchors.margins: Style.spacing.panelPadding
      contentWidth: width
      contentHeight: col.implicitHeight
      clip: true
      boundsBehavior: Flickable.StopAtBounds
      ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
      MouseArea { anchors.fill: parent; acceptedButtons: Qt.NoButton; onWheel: function(w) { if (win.service) win.service.touch(); w.accepted = false } }

      Column {
        id: col
        width: flick.width
        spacing: Style.space(10)

        // Pestañas: el dispositivo (si se abrió desde su ⚙) y Ajustes.
        Row {
          spacing: Style.space(8)
          Repeater {
            model: (win.service && win.service.lastRulesKey !== "" ? [win.service.lastRulesKey] : []).concat([""])
            Rectangle {
              required property var modelData
              readonly property bool active: win.key === modelData
              radius: Style.cornerRadius
              color: active ? Util.alpha(win.accent, 0.22) : win.chipBg
              implicitWidth: tabText.implicitWidth + Style.space(20)
              implicitHeight: tabText.implicitHeight + Style.space(10)
              Text {
                id: tabText
                anchors.centerIn: parent
                text: modelData === "" ? win.t("tab.settings") : (win.dev && win.key === modelData ? (win.dev.pairName || win.dev.name) + " · " + win.t("kind." + win.dev.kind) : win.t("tab.device"))
                color: active ? win.fg : win.mutedFg
                font.family: win.fontFamily
                font.pixelSize: Style.font.body
              }
              MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (win.service) win.service.showRules(modelData) }
            }
          }
        }

        Text {
          width: parent.width
          wrapMode: Text.Wrap
          text: win.isDevice ? win.t("rules.deviceHint") : win.t("rules.defaultsHint")
          color: win.mutedFg
          font.family: win.fontFamily
          font.pixelSize: Style.font.caption
        }

        // ---------------------------------------------------- bloqueo automático
        Section { text: win.t("rules.lockHeader") }

        RuleRow {
          field: "idleLock"; title: win.t("rule.idle")
          Stepper { visible: win.ruleValue("idleLock") !== "off"; text: win.minutes(win.numValue("idleSeconds")); onMinus: win.step("idleSeconds", -60, 60, 7200); onPlus: win.step("idleSeconds", 60, 60, 7200) }
        }
        RuleRow { field: "plugLock"; title: win.t("rule.plug") }
        RuleRow {
          field: "appLock"; title: win.t("rule.app")
          visible: win.isDevice
          Flow {
            width: parent.width
            spacing: Style.space(6)
            visible: win.ruleValue("appLock") === "on" || (win.raw.appClasses || []).length > 0
            Repeater {
              model: win.service ? win.service.appChoices(win.raw.appClasses || []) : []
              Rectangle {
                required property var modelData
                readonly property bool picked: (win.raw.appClasses || []).indexOf(modelData) !== -1
                radius: Style.cornerRadius
                color: picked ? Util.alpha(win.accent, 0.25) : win.chipBg
                implicitWidth: chip.implicitWidth + Style.space(16)
                implicitHeight: chip.implicitHeight + Style.space(8)
                Text { id: chip; anchors.centerIn: parent; text: (parent.picked ? "✓ " : "") + modelData; color: win.fg; font.family: win.fontFamily; font.pixelSize: Style.font.caption }
                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    var cur = (win.raw.appClasses || []).slice()
                    var i = cur.indexOf(modelData)
                    if (i === -1) cur.push(modelData); else cur.splice(i, 1)
                    win.setRule("appClasses", cur)
                  }
                }
              }
            }
            Text { text: win.t("rule.appHint"); color: win.mutedFg; font.family: win.fontFamily; font.pixelSize: Style.font.caption; width: parent.width; wrapMode: Text.Wrap }
          }
        }
        RuleRow {
          field: "scheduleLock"; title: win.t("rule.schedule")
          Row {
            visible: win.ruleValue("scheduleLock") !== "off"
            spacing: Style.space(10)
            Stepper { text: win.t("rule.from") + " " + win.clock(win.numValue("scheduleFrom")); onMinus: win.setRule("scheduleFrom", (win.numValue("scheduleFrom") + 1440 - 15) % 1440); onPlus: win.setRule("scheduleFrom", (win.numValue("scheduleFrom") + 15) % 1440) }
            Stepper { text: win.t("rule.to") + " " + win.clock(win.numValue("scheduleTo")); onMinus: win.setRule("scheduleTo", (win.numValue("scheduleTo") + 1440 - 15) % 1440); onPlus: win.setRule("scheduleTo", (win.numValue("scheduleTo") + 15) % 1440) }
          }
          // Días (B2): lunes = bit 0 … domingo = bit 6. Sin máscara = todos. No se puede quedar en 0.
          Row {
            visible: win.isDevice && win.ruleValue("scheduleLock") !== "off"
            spacing: Style.space(4)
            Repeater {
              model: 7
              Rectangle {
                required property int index
                readonly property int mask: typeof win.raw.scheduleDays === "number" ? win.raw.scheduleDays : 127
                readonly property bool on: (mask & (1 << index)) !== 0
                radius: Style.cornerRadius
                color: on ? Util.alpha(win.accent, 0.25) : win.chipBg
                implicitWidth: Style.space(34)
                implicitHeight: dayText.implicitHeight + Style.space(8)
                Text { id: dayText; anchors.centerIn: parent; text: win.t("day." + index); color: parent.on ? win.fg : win.mutedFg; font.family: win.fontFamily; font.pixelSize: Style.font.caption }
                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    var next = parent.mask ^ (1 << index)
                    if (next === 0) return
                    win.setRule("scheduleDays", next === 127 ? null : next)
                  }
                }
              }
            }
          }
        }
        RuleRow {
          field: "maxLock"; title: win.t("rule.max")
          Stepper { visible: win.ruleValue("maxLock") !== "off"; text: win.minutes(win.numValue("maxLockSeconds")); onMinus: win.step("maxLockSeconds", -300, 300, 86400); onPlus: win.step("maxLockSeconds", 300, 300, 86400) }
        }

        // ---------------------------------------------------- salidas
        Section { text: win.t("rules.exitHeader") }

        RuleRow {
          field: "clickUnlock"; title: win.t("rule.clicks")
          Row {
            visible: win.ruleValue("clickUnlock") !== "off"
            spacing: Style.space(10)
            ButtonGroup {
              options: [{ value: "right", label: win.t("button.right") }, { value: "middle", label: win.t("button.middle") }]
              value: win.numValue("clickButton") || "right"
              foreground: win.fg
              fontFamily: win.fontFamily
              focusable: false
              onChanged: function(v) { win.setRule("clickButton", v) }
            }
            Stepper { text: win.numValue("clickCount") + "×"; onMinus: win.step("clickCount", -1, 3, 10); onPlus: win.step("clickCount", 1, 3, 10) }
            Stepper { text: (win.numValue("clickWindowMs") / 1000) + " s"; onMinus: win.step("clickWindowMs", -1000, 1000, 10000); onPlus: win.step("clickWindowMs", 1000, 1000, 10000) }
          }
        }
        RuleRow {
          field: "holdUnlock"; title: win.t("rule.hold")
          Column {
            width: parent.width
            spacing: Style.space(6)
            visible: win.ruleValue("holdUnlock") !== "off"
            Row {
              spacing: Style.space(10)
              Rectangle {
                radius: Style.cornerRadius
                color: win.chipBg
                implicitWidth: comboText.implicitWidth + Style.space(20)
                implicitHeight: comboText.implicitHeight + Style.space(10)
                Text {
                  id: comboText
                  anchors.centerIn: parent
                  text: win.service && win.service.recordingKey !== "" ? win.t("rule.recording") : win.combo(win.numValue("holdKeys"))
                  color: win.service && win.service.recordingKey !== "" ? win.accent : win.fg
                  font.family: win.fontFamily
                  font.pixelSize: Style.font.body
                }
              }
              Rectangle {
                visible: win.service && win.service.canRecord
                radius: Style.cornerRadius
                color: Util.alpha(win.accent, 0.18)
                implicitWidth: recText.implicitWidth + Style.space(20)
                implicitHeight: recText.implicitHeight + Style.space(10)
                Text { id: recText; anchors.centerIn: parent; text: win.service && win.service.recordingKey !== "" ? win.t("rule.recordCancel") : win.t("rule.record"); color: win.fg; font.family: win.fontFamily; font.pixelSize: Style.font.body }
                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: if (win.service) { if (win.service.recordingKey !== "") win.service.stopRecord(); else win.service.startRecord(win.key) }
                }
              }
              Stepper { text: win.numValue("holdSeconds") + " s"; onMinus: win.step("holdSeconds", -1, 2, 15); onPlus: win.step("holdSeconds", 1, 2, 15) }
            }
            Text {
              visible: win.service && !win.service.canRecord
              width: parent.width
              wrapMode: Text.Wrap
              text: win.t("popup.noEvdev")
              color: win.mutedFg
              font.family: win.fontFamily
              font.pixelSize: Style.font.caption
            }
          }
        }

        // ---------------------------------------------------- generales (solo Ajustes)
        Section { text: win.t("rules.generalHeader"); visible: !win.isDevice }
        Repeater {
          model: win.isDevice ? [] : ["showBarIcon", "notifyOnLock", "showUnlockHint"]
          RowLayout {
            required property var modelData
            width: col.width
            Text { Layout.fillWidth: true; text: win.t("general." + modelData); color: win.fg; font.family: win.fontFamily; font.pixelSize: Style.font.body; wrapMode: Text.Wrap }
            ButtonGroup {
              options: win.biOptions
              value: win.settings && win.settings[modelData] ? "on" : "off"
              foreground: win.fg
              fontFamily: win.fontFamily
              focusable: false
              onChanged: function(v) { win.setRule(modelData, v === "on") }
            }
          }
        }
        RowLayout {
          visible: !win.isDevice
          width: col.width
          Text { Layout.fillWidth: true; text: win.t("general.gateTimeout"); color: win.fg; font.family: win.fontFamily; font.pixelSize: Style.font.body }
          Stepper {
            text: win.settings ? win.minutes(win.settings.gateTimeoutSeconds) : ""
            onMinus: win.setRule("gateTimeoutSeconds", Math.max(60, win.settings.gateTimeoutSeconds - 60))
            onPlus: win.setRule("gateTimeoutSeconds", Math.min(3600, win.settings.gateTimeoutSeconds + 60))
          }
        }
      }
    }
  }

  // ------------------------------------------------------------------ piezas
  component Section: Text {
    width: col.width
    topPadding: Style.space(8)
    color: win.mutedFg
    font.family: win.fontFamily
    font.pixelSize: Style.font.caption
    font.weight: Font.DemiBold
    font.letterSpacing: 1
  }

  // Una regla: título + selector (Por defecto/No/Sí en un dispositivo; No/Sí en Ajustes) y, debajo,
  // sus valores (los hijos).
  component RuleRow: Column {
    id: rr
    property string field: ""
    property string title: ""
    default property alias extra: extraBox.data
    width: col.width
    spacing: Style.space(6)
    // En un dispositivo, «Default» no dice qué vale: se escribe debajo, atenuado, y los valores de
    // una regla apagada de verdad se ven apagados (Lenin: «uno no sabe cuál es, se pierde»).
    readonly property bool inherits: win.isDevice && win.ruleValue(rr.field) === "inherit"
    readonly property bool defaultOn: !!win.settings && win.settings.defaults[rr.field] === "on"
    readonly property bool effectiveOn: inherits ? defaultOn : win.ruleValue(rr.field) === "on"
    RowLayout {
      width: parent.width
      Column {
        Layout.fillWidth: true
        spacing: Style.space(2)
        Text { width: parent.width; text: rr.title; color: win.fg; font.family: win.fontFamily; font.pixelSize: Style.font.body; wrapMode: Text.Wrap }
        Text {
          visible: rr.inherits
          width: parent.width
          text: win.t("rule.defaultIs").replace("%1", rr.defaultOn ? win.t("opt.yes") : win.t("opt.no"))
          color: win.mutedFg
          font.family: win.fontFamily
          font.pixelSize: Style.font.caption
        }
      }
      ButtonGroup {
        options: win.isDevice ? win.triOptions : win.biOptions
        value: win.ruleValue(rr.field)
        foreground: win.fg
        fontFamily: win.fontFamily
        focusable: false
        onChanged: function(v) { win.setRule(rr.field, v) }
      }
    }
    Column { id: extraBox; width: parent.width; spacing: Style.space(6); leftPadding: Style.space(12); opacity: rr.effectiveOn ? 1 : 0.45 }
    Rectangle { width: parent.width; height: 1; color: win.lineColor }
  }

  // Número con −/+ (ningún campo editable).
  component Stepper: Row {
    id: st
    property string text: ""
    signal minus()
    signal plus()
    spacing: Style.space(4)
    PanelActionButton { iconText: "−"; foreground: win.fg; fontFamily: win.fontFamily; onClicked: st.minus() }
    Text { anchors.verticalCenter: parent.verticalCenter; text: st.text; color: win.fg; font.family: win.fontFamily; font.pixelSize: Style.font.body; horizontalAlignment: Text.AlignHCenter; width: Math.max(implicitWidth, Style.space(64)) }
    PanelActionButton { iconText: "+"; foreground: win.fg; fontFamily: win.fontFamily; onClicked: st.plus() }
  }
}
