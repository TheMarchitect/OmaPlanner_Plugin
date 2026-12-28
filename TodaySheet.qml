import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Engine.js" as Engine

// The top tasks laid against the clock, one card each like the world clock's rows.
Rectangle {
  id: sheet

  required property var strings
  required property var map
  property color ink: Commons.Color.popups.text
  readonly property color dim: Util.mix(Commons.Color.popups.background, ink, 0.55)
  readonly property var locale: Qt.locale(Commons.I18n.formatLocale)
  property var plan: ({ items: [], left: 0, overdue: 0, due: 0 })
  signal closeRequested()

  color: Commons.Color.popups.background
  border.width: Math.max(1, Style.space(2))
  border.color: Commons.Color.popups.border
  radius: Style.cornerRadius

  MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: function(wheel) { wheel.accepted = true } }

  component Words: Text {
    textFormat: Text.PlainText
    color: sheet.dim
    font.family: Style.font.family
    font.pixelSize: Style.font.caption
    wrapMode: Text.Wrap
  }

  Item {
    id: head
    x: Style.space(14); y: Style.space(12)
    width: parent.width - Style.space(28)
    height: titles.implicitHeight
    Column {
      id: titles
      Words { text: sheet.strings.t("today.title"); color: sheet.ink; font.pixelSize: Style.font.title; font.bold: true }
      Words { text: new Date().toLocaleDateString(sheet.locale, "dddd, MMMM d") }
    }
    Button { anchors.right: parent.right; text: sheet.strings.t("today.close"); bordered: true; onClicked: sheet.closeRequested() }
  }

  Flickable {
    id: flick
    anchors { left: parent.left; right: parent.right; top: head.bottom; bottom: parent.bottom; margins: Style.space(14); topMargin: Style.space(10) }
    contentHeight: list.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    WheelScroll { flickable: flick }

    Column {
      id: list
      width: flick.width
      spacing: Style.space(8)

      Repeater {
        model: sheet.plan.items
        Rectangle {
          id: item
          required property var modelData
          readonly property var node: modelData.node
          readonly property bool late: !!node.due && Engine.dayDiff(node.due, new Date()) < 0
          width: list.width
          height: words.implicitHeight + Style.space(18)
          radius: Style.cornerRadius
          color: Util.mix(Commons.Color.popups.background, sheet.ink, itemMouse.containsMouse ? 0.15 : 0.09)
          MouseArea {
            id: itemMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: { sheet.closeRequested(); sheet.map.flyTo(item.node) }
          }
          Rectangle { width: Style.space(3); height: parent.height; color: sheet.map.colorOf(item.node) }
          Column {
            id: words
            x: Style.space(14); y: Style.space(9)
            width: parent.width - doneButton.width - Style.space(34)
            spacing: Style.space(2)
            Words {
              width: parent.width
              text: sheet.strings.t("today.span")
                .arg(item.modelData.start.toLocaleTimeString(sheet.locale, Locale.ShortFormat))
                .arg(item.modelData.end.toLocaleTimeString(sheet.locale, Locale.ShortFormat))
            }
            Words { width: parent.width; text: sheet.map.label(item.node); color: sheet.ink; font.pixelSize: Style.font.subtitle; font.bold: true; maximumLineCount: 2; elide: Text.ElideRight }
            Words { width: parent.width; visible: text !== ""; text: sheet.map.engine.pathOf(item.node); maximumLineCount: 1; elide: Text.ElideRight }
            Words { visible: text !== ""; width: parent.width; text: item.node.due ? sheet.map.dueWords(item.node.due, false) : ""; color: item.late ? Commons.Color.urgent : sheet.dim }
            Words { visible: item.node.priority === "high"; width: parent.width; text: sheet.strings.t("today.high"); color: sheet.ink }
          }
          Button {
            id: doneButton
            anchors.right: parent.right; anchors.rightMargin: Style.space(10)
            anchors.verticalCenter: parent.verticalCenter
            text: sheet.strings.t("today.done")
            bordered: true
            onClicked: sheet.map.markDone(item.node)
          }
        }
      }

      Words { width: parent.width; visible: !sheet.plan.items.length; text: sheet.strings.t("today.none"); font.pixelSize: Style.font.body }
      Words { width: parent.width; visible: sheet.plan.left > 0; text: sheet.strings.tn("today.left", sheet.plan.left).arg(Commons.I18n.formatNumber(sheet.plan.left)) }
      Words { width: parent.width; visible: sheet.plan.items.length > 0; text: sheet.strings.t("today.rule") }
    }
  }
}
