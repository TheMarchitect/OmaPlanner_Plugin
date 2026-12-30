import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// A list down the right side of the map: Today, Finished and Search are all one of these.
Rectangle {
  id: sheet

  required property var strings
  required property var map
  property string title: ""
  property string subtitle: ""
  property color ink: Commons.Color.popups.text
  readonly property color dim: Util.mix(Commons.Color.popups.background, ink, 0.55)
  readonly property var locale: Qt.locale(Commons.I18n.formatLocale)
  property alias pinned: above.data      // stays put above the list
  default property alias rows: list.data
  signal closeRequested()

  color: Commons.Color.popups.background
  border.width: Math.max(1, Style.space(2))
  border.color: Commons.Color.popups.border
  radius: Style.cornerRadius

  MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: function(wheel) { wheel.accepted = true } }

  component Words: Text {
    textFormat: Text.PlainText
    color: Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.55)
    font.family: Style.font.family
    font.pixelSize: Style.font.caption
    wrapMode: Text.Wrap
  }

  // One container: click it to go there, or use the button beside it.
  component Card: Rectangle {
    id: card
    required property var host
    required property var node
    property string over: ""
    property string button: ""
    property bool goes: true
    default property alias extra: words.data
    signal used()
    width: parent ? parent.width : 0
    height: words.implicitHeight + Style.space(18)
    radius: Style.cornerRadius
    color: Util.mix(Commons.Color.popups.background, host.ink, goes && cardMouse.containsMouse ? 0.15 : 0.09)
    MouseArea {
      id: cardMouse
      anchors.fill: parent
      enabled: card.goes
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: { var s = card.host, n = card.node; s.closeRequested(); s.map.flyTo(n) }
    }
    Rectangle { width: Style.space(3); height: parent.height; color: card.host.map.colorOf(card.node) }
    Column {
      id: words
      x: Style.space(14); y: Style.space(9)
      width: parent.width - (use.visible ? use.width + Style.space(34) : Style.space(24))
      spacing: Style.space(2)
      Words { width: parent.width; visible: text !== ""; text: card.over }
      Words { width: parent.width; text: card.host.map.label(card.node); color: card.host.ink; font.pixelSize: Style.font.subtitle; font.bold: true; maximumLineCount: 2; elide: Text.ElideRight }
      Words { width: parent.width; visible: text !== ""; text: card.host.map.engine.pathOf(card.node); maximumLineCount: 1; elide: Text.ElideRight }
    }
    Button {
      id: use
      visible: card.button !== ""
      anchors.right: parent.right; anchors.rightMargin: Style.space(10)
      anchors.verticalCenter: parent.verticalCenter
      text: card.button
      bordered: true
      onClicked: card.used()
    }
  }

  Item {
    id: head
    x: Style.space(14); y: Style.space(12)
    width: parent.width - Style.space(28)
    height: Math.max(titles.implicitHeight, shut.implicitHeight)
    Column {
      id: titles
      Words { text: sheet.title; color: sheet.ink; font.pixelSize: Style.font.title; font.bold: true }
      Words { visible: text !== ""; text: sheet.subtitle }
    }
    Button { id: shut; anchors.right: parent.right; text: sheet.strings.t("sheet.close"); bordered: true; onClicked: sheet.closeRequested() }
  }
  Column {
    id: above
    anchors { left: parent.left; right: parent.right; top: head.bottom; margins: Style.space(14); topMargin: Style.space(10) }
  }

  Flickable {
    id: flick
    anchors { left: parent.left; right: parent.right; top: above.bottom; bottom: parent.bottom; margins: Style.space(14); topMargin: above.height > 0 ? Style.space(10) : 0 }
    contentHeight: list.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    WheelScroll { flickable: flick }
    Column { id: list; width: flick.width; spacing: Style.space(8) }
  }
}
