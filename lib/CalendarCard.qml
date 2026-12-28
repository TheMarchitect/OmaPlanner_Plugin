import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Engine.js" as Engine

// Small calendar for a due date: scroll or use the arrows to change month.
Rectangle {
  id: cal

  required property var strings
  property var node: null
  property int year: 2026
  property int month: 0
  property color ink: Commons.Color.popups.text
  readonly property var locale: Qt.locale(Commons.I18n.formatLocale)
  readonly property int cell: Style.space(28)
  readonly property int firstDay: locale.firstDayOfWeek % 7
  readonly property int lead: (new Date(year, month, 1).getDay() - firstDay + 7) % 7
  readonly property int days: new Date(year, month + 1, 0).getDate()
  signal picked(var node, string value)

  function openFor(n) {
    var d = n.due ? Engine.fromIso(n.due) : new Date()
    year = d.getFullYear(); month = d.getMonth(); node = n
  }
  function shift(k) { var d = new Date(year, month + k, 1); year = d.getFullYear(); month = d.getMonth() }

  visible: node !== null
  width: cell * 7 + Style.space(20)
  height: body.implicitHeight + Style.space(20)
  color: Commons.Color.popups.background
  border.width: Math.max(1, Style.space(2))
  border.color: Commons.Color.popups.border
  radius: Style.cornerRadius

  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.AllButtons
    property int turned: 0
    onWheel: function(wheel) {
      turned += wheel.angleDelta.y
      if (Math.abs(turned) >= 120) { cal.shift(turned > 0 ? -1 : 1); turned = 0 }
    }
  }

  Column {
    id: body
    x: Style.space(10); y: Style.space(10)
    width: cal.cell * 7
    spacing: Style.space(6)

    Item {
      width: parent.width; height: prev.implicitHeight
      Button { id: prev; text: "\u2039"; bordered: true; onClicked: cal.shift(-1) }
      Text {
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: new Date(cal.year, cal.month, 1).toLocaleDateString(cal.locale, "MMMM yyyy")
        color: cal.ink
        font.family: Style.font.family; font.pixelSize: Style.font.body; font.bold: true
      }
      Button { anchors.right: parent.right; text: "\u203A"; bordered: true; onClicked: cal.shift(1) }
    }

    Grid {
      columns: 7
      Repeater {
        model: 7
        Text {
          required property int index
          width: cal.cell; height: Style.space(20)
          textFormat: Text.PlainText
          text: cal.locale.dayName((cal.firstDay + index) % 7, Locale.NarrowFormat)
          color: Util.mix(Commons.Color.popups.background, cal.ink, 0.55)
          font.family: Style.font.family; font.pixelSize: Style.font.caption
          horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
        }
      }
      Repeater {
        model: 42
        Rectangle {
          id: dayCell
          required property int index
          readonly property int day: index - cal.lead + 1
          readonly property bool real: day >= 1 && day <= cal.days
          readonly property string value: real ? Engine.iso(new Date(cal.year, cal.month, day)) : ""
          readonly property bool chosen: real && !!cal.node && cal.node.due === value
          width: cal.cell; height: cal.cell
          radius: Style.cornerRadius
          color: chosen ? Commons.Color.accent : real && dayMouse.containsMouse ? Style.hoverFill : "transparent"
          border.width: real && !chosen && value === Engine.iso(new Date()) ? 1 : 0
          border.color: Commons.Color.accent
          Text {
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: dayCell.real ? Commons.I18n.formatNumber(dayCell.day) : ""
            color: dayCell.chosen ? Commons.Color.popups.background : cal.ink
            font.family: Style.font.family; font.pixelSize: Style.font.body
          }
          MouseArea {
            id: dayMouse
            anchors.fill: parent
            enabled: dayCell.real
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: { cal.picked(cal.node, dayCell.value); cal.node = null }
          }
        }
      }
    }

    Button {
      width: parent.width
      text: cal.strings.t("calendar.clear")
      bordered: true
      onClicked: { cal.picked(cal.node, ""); cal.node = null }
    }
  }
}
