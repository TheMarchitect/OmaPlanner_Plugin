import QtQuick
import qs.Commons
import qs.Commons as Commons

// "Oma [boxes in boxes] Planner" under an arched caption. The little graphic
// dives through its own boxes when the planner opens, the way the map does.
Column {
  id: hero

  property string caption: ""
  property string firstWord: ""
  property string lastWord: ""
  property color foreground: Commons.Color.popups.text
  property color captionColor: foreground
  property color accent: Commons.Color.accent
  signal clicked()

  function dive() { diving.restart() }

  spacing: Style.space(2)

  ArcText {
    anchors.horizontalCenter: parent.horizontalCenter
    text: hero.caption
    rise: Style.space(6)
    color: hero.captionColor
    pixelSize: Style.font.caption
  }

  Row {
    anchors.horizontalCenter: parent.horizontalCenter
    spacing: Style.space(9)

    TitleWord { text: hero.firstWord }

    Item {
      id: art
      width: Math.round(Style.font.display * 1.3)
      height: width
      clip: true
      property real depth: 0
      scale: artMouse.pressed ? 0.95 : 1

      NumberAnimation {
        id: diving
        target: art; property: "depth"; from: 0; to: 3
        duration: Style.duration(1250)
        easing.type: Easing.OutQuart
      }

      // Every box is half the one around it, all sharing one vanishing point,
      // so any whole number of levels looks the same and the dive is seamless.
      Repeater {
        model: 7
        Item {
          id: level
          required property int index
          readonly property real k: Math.pow(0.5, index - art.depth)
          readonly property real size: art.width * k
          visible: k < 5 && k > 0.12
          x: art.width * 0.72 * (1 - k)
          y: art.width * 0.72 * (1 - k)
          width: size; height: size

          Rectangle {
            anchors.fill: parent
            radius: Math.min(3, level.size * 0.12)
            color: Util.alpha(hero.accent, Util.clamp((0.36 - level.k) / 0.2, 0, 1))
            border.width: 1.5
            border.color: artMouse.containsMouse ? hero.accent : hero.foreground
            antialiasing: true
          }
          Rectangle {
            visible: level.k > 0.3
            x: level.size * 0.17; y: level.size * 0.2
            width: level.size * 0.5; height: Math.max(1.5, level.size * 0.07)
            color: hero.foreground
          }
        }
      }

      MouseArea {
        id: artMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: { hero.dive(); hero.clicked() }
      }
    }

    TitleWord { text: hero.lastWord }
  }

  component TitleWord: Text {
    anchors.verticalCenter: parent.verticalCenter
    textFormat: Text.PlainText
    color: hero.foreground
    font.family: Style.font.family
    font.pixelSize: Style.font.title
    font.weight: Font.DemiBold
  }
}
