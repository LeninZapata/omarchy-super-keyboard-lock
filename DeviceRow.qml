import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Ui

// Una fila del popup (ESQUEMA M6.T2.S2): icono, nombre, estado (motivo del bloqueo, armado,
// desconectado), botón «bloquear ahora / soltar», ⚙ (reglas, tras la puerta PAM — A9) y el
// interruptor `armed`. Diseño tomado de la DeviceRow de Keyboard Cleaner (REF-1, MIT).
CursorSurface {
  id: row

  property var device: null           // un elemento de service.deviceList
  property var strings: null
  property color dim: Qt.darker(foreground, 1.55)
  property color urgent: Color.urgent
  property string fontFamily: Style.font.family

  signal armToggled(bool on)
  signal lockClicked()
  signal unlockClicked()
  signal rulesClicked()

  function t(k) { return strings ? strings.t(k) : k }

  readonly property bool locked: !!device && device.locked
  readonly property bool connected: !!device && device.connected

  implicitHeight: content.implicitHeight + Style.spacing.rowPaddingX
  opacity: connected ? 1 : 0.5

  RowLayout {
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    anchors.leftMargin: Style.space(10)
    anchors.rightMargin: Style.space(6)
    spacing: Style.space(8)

    Text {
      text: row.locked ? "󰌾" : (row.device && row.device.kind !== "keyboard" ? "󰍽" : "󰌌")
      color: row.locked ? row.urgent : (row.device && row.device.armed ? row.foreground : row.dim)
      font.family: row.fontFamily
      font.pixelSize: Style.font.icon
      Layout.alignment: Qt.AlignVCenter
    }

    ColumnLayout {
      id: content
      Layout.fillWidth: true
      spacing: Style.space(1)

      // Nombre del receptor y, al lado, qué es (insignia apagada): un kit teclado + ratón se
      // presenta como «2.4G Mouse» y sin la insignia su teclado parece un ratón.
      // Item y anclas, no RowLayout: un ancho que depende del padre dentro de un layout lo
      // reordena en bucle («recursive rearrange»).
      Item {
        Layout.fillWidth: true
        implicitHeight: Math.max(nameText.implicitHeight, kindBadge.implicitHeight)

        Text {
          id: nameText
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          // Cabe entero si puede; si no, se recorta y la insignia sigue a la vista.
          width: Math.min(implicitWidth, Math.max(0, parent.width - kindBadge.implicitWidth - Style.space(6)))
          text: !row.device ? "" : (row.device.pairName || row.device.name)
          color: row.foreground
          font.family: row.fontFamily
          font.pixelSize: Style.font.body
          elide: Text.ElideRight
        }

        Rectangle {
          id: kindBadge
          visible: !!row.device
          anchors.left: nameText.right
          anchors.leftMargin: Style.space(6)
          anchors.verticalCenter: parent.verticalCenter
          radius: Style.space(4)
          color: Qt.rgba(row.foreground.r, row.foreground.g, row.foreground.b, 0.08)
          implicitWidth: kindText.implicitWidth + Style.space(10)
          implicitHeight: kindText.implicitHeight + Style.space(2)
          width: implicitWidth
          height: implicitHeight

          Text {
            id: kindText
            anchors.centerIn: parent
            text: row.device ? row.t("kind." + row.device.kind) : ""
            color: row.dim
            font.family: row.fontFamily
            font.pixelSize: Style.font.caption
          }
        }
      }

      Text {
        Layout.fillWidth: true
        text: !row.device ? ""
          : !row.connected ? row.t("row.disconnected")
          : row.locked ? row.t("row.locked." + (row.device.reason || "manual"))
          : row.device.armed ? row.t("row.armed") : row.t("row.notArmed")
        color: row.locked ? row.urgent : row.dim
        font.family: row.fontFamily
        font.pixelSize: Style.font.caption
        elide: Text.ElideRight
      }
    }

    PanelActionButton {
      visible: row.connected && (row.locked || row.device.armed)
      iconText: row.locked ? "󰌿" : "󰌾"
      tooltipText: row.locked ? row.t("row.unlockNow") : row.t("row.lockNow")
      foreground: row.locked ? row.urgent : row.foreground
      fontFamily: row.fontFamily
      Layout.alignment: Qt.AlignVCenter
      onClicked: row.locked ? row.unlockClicked() : row.lockClicked()
    }

    PanelActionButton {
      iconText: "󰒓"
      tooltipText: row.t("row.rules")
      foreground: row.foreground
      fontFamily: row.fontFamily
      Layout.alignment: Qt.AlignVCenter
      onClicked: row.rulesClicked()
    }

    ToggleSwitch {
      checked: !!row.device && row.device.armed
      foreground: row.foreground
      trackHeight: Style.space(18)
      Layout.alignment: Qt.AlignVCenter
      onToggled: row.armToggled(!(row.device && row.device.armed))
    }
  }
}
