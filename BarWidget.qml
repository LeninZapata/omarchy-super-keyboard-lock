import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Icono de la barra + popup (ESQUEMA M6). Vocabulario de paneles de Omarchy (PanelHero,
// PanelSectionHeader, filas), como Keyboard Cleaner (REF-1, MIT). El popup lista los
// dispositivos con su interruptor `armed`; bloquear a mano exige que esté armado.
Panel {
  id: root
  moduleName: "leninzapata.super-keyboard-lock"
  manageIpc: false

  readonly property string pluginId: "leninzapata.super-keyboard-lock"
  readonly property var service: bar && bar.shell ? bar.shell.firstPartyServiceFor(pluginId) : null
  readonly property bool shown: !service || !service.settings || service.settings.showBarIcon !== false
  readonly property int locked: service ? service.lockedCount : 0
  readonly property var list: service ? service.deviceList : []
  readonly property int armedCount: list.filter(function(d) { return d.armed && d.connected }).length
  readonly property bool anyUnreadable: list.some(function(d) { return d.connected && !d.readable })

  readonly property color foreground: bar ? bar.foreground : Color.foreground
  readonly property color urgent: bar ? bar.urgent : Color.urgent
  readonly property color dim: Qt.darker(foreground, 1.55)
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }
  // Las filas reciben esto, nunca `strings` a secas: dentro del delegado, `strings: strings`
  // se apuntaría a la propia propiedad de DeviceRow (trampa de sombreado de QML).
  readonly property var tr: strings
  function t(k) { return strings.t(k) }
  function fmt(k, a, b) { return t(k).replace("%1", a).replace("%2", b === undefined ? "" : b) }

  // El IPC del servicio (openPopup) abre el panel de un monitor: cada instancia se registra.
  onServiceChanged: if (service) service.registerPanel(root)
  Component.onDestruction: if (service) service.unregisterPanel(root)
  onOpenedChanged: if (opened && service) { service.refresh(); Qt.callLater(function() { keyCatcher.forceActiveFocus() }) }

  visible: shown
  implicitWidth: shown ? button.implicitWidth : 0
  implicitHeight: shown ? button.implicitHeight : 0

  BarIconButton {
    id: button
    anchors.fill: parent
    visible: root.shown
    bar: root.bar
    iconComponent: Component {
      Item {
        Text {
          anchors.centerIn: parent
          text: root.locked > 0 ? "󰌾" : "󰌌"
          color: root.locked > 0 ? root.urgent : root.barForeground
          font.family: root.fontFamily
          font.pixelSize: Style.font.icon
        }
      }
    }
    tooltipText: root.locked > 0 ? root.fmt("bar.tooltip.locked", root.locked) : root.t("bar.tooltip.idle")
    onPressed: function(buttonCode) { root.toggle() }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(420))
    contentHeight: panel.fittedContentHeight(column.implicitHeight, Style.space(620))

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }

      Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: column.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        Column {
          id: column
          width: flick.width
          spacing: Style.space(12)

          PanelHero {
            id: hero
            width: parent.width
            title: root.t("plugin.name")
            meta: root.fmt("popup.summary", root.armedCount, root.locked)
            foreground: root.foreground
            fontFamily: root.fontFamily
            iconComponent: Component {
              Text {
                text: root.locked > 0 ? "󰌾" : "󰌌"
                color: root.locked > 0 ? root.urgent : root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.display
              }
            }
            trailingControl: Component {
              Row {
                spacing: Style.space(4)
                PanelActionButton {
                  visible: root.locked > 0
                  iconText: "󰌿"
                  tooltipText: root.t("popup.unlockAll")
                  foreground: root.urgent
                  fontFamily: root.fontFamily
                  onClicked: if (root.service) root.service.unlockAll()
                }
                PanelActionButton {
                  iconText: "󰒓"
                  tooltipText: root.t("tab.settings")
                  foreground: root.foreground
                  fontFamily: root.fontFamily
                  onClicked: if (root.service) { root.close(); root.service.openSettings() }
                }
              }
            }
          }

          // Un aviso a la vez: el candado que se negó, o la falta de acceso a /dev/input.
          Text {
            readonly property string why: root.service ? root.service.refusal : ""
            visible: text !== ""
            width: parent.width
            text: why !== "" ? root.t("refusal." + why) : (root.anyUnreadable ? root.t("popup.noEvdev") : "")
            color: why !== "" ? root.urgent : root.dim
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
            wrapMode: Text.WordWrap
          }

          PanelSeparator { foreground: root.foreground }

          Column {
            width: parent.width
            spacing: Style.space(6)

            PanelSectionHeader {
              text: root.t("popup.devices")
              foreground: root.foreground
              fontFamily: root.fontFamily
            }

            Text {
              visible: root.list.length === 0
              width: parent.width
              text: root.t("popup.none")
              color: root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
              horizontalAlignment: Text.AlignHCenter
            }

            Repeater {
              model: root.list
              DeviceRow {
                required property var modelData
                width: parent.width
                device: modelData
                strings: root.tr
                foreground: root.foreground
                urgent: root.urgent
                fontFamily: root.fontFamily
                onArmToggled: function(on) { if (root.service) root.service.setArmed(modelData.key, on) }
                onLockClicked: if (root.service) root.service.lockFromPopup(modelData.key)
                onUnlockClicked: if (root.service) root.service.unlock(modelData.key)
                onRulesClicked: if (root.service) { root.close(); root.service.openRules(modelData.key) }
              }
            }
          }

          PanelSeparator { foreground: root.foreground }

          // Lo que Hyprland llama teclado pero no se bloquea nunca (virtuales, botones…). Plegado.
          Column {
            width: parent.width
            spacing: Style.space(6)
            property bool expanded: false

            Item {
              width: parent.width
              implicitHeight: Math.max(othersHeader.implicitHeight, othersToggle.implicitHeight)
              PanelSectionHeader {
                id: othersHeader
                text: root.fmt("popup.others", root.service ? root.service.others.length : 0)
                foreground: root.foreground
                fontFamily: root.fontFamily
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
              }
              PanelActionButton {
                id: othersToggle
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                iconText: parent.parent.expanded ? "󰅃" : "󰅀"
                tooltipText: parent.parent.expanded ? root.t("popup.hide") : root.t("popup.show")
                foreground: root.foreground
                fontFamily: root.fontFamily
                onClicked: parent.parent.expanded = !parent.parent.expanded
              }
            }

            Repeater {
              model: parent.expanded && root.service ? root.service.others : []
              Text {
                required property var modelData
                width: parent.width
                text: modelData.name + " · " + root.t("why." + modelData.why)
                color: root.dim
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
                elide: Text.ElideRight
                leftPadding: Style.space(10)
              }
            }
          }
        }
      }
    }
  }
}
