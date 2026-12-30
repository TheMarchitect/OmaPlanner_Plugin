import QtQuick
import qs.Commons
import qs.Ui

// Finds containers by name or note. Click one to go there.
SideSheet {
  id: sheet

  readonly property int most: 50
  readonly property var found: visible && map.revision >= 0 && map.engine && map.engine.root ? map.engine.search(field.text, most) : []
  title: strings.t("search.title")
  onVisibleChanged: if (visible) { field.text = ""; field.forceActiveFocus() }

  pinned: TextField {
    id: field
    width: parent.width
    placeholderText: sheet.strings.t("search.placeholder")
    onAccepted: if (sheet.found.length) { var n = sheet.found[0]; sheet.closeRequested(); sheet.map.flyTo(n) }
  }

  Repeater {
    model: sheet.found
    SideSheet.Card {
      required property var modelData
      host: sheet
      node: modelData
    }
  }
  SideSheet.Words { width: parent.width; visible: field.text.trim() !== "" && !sheet.found.length; text: sheet.strings.t("search.none"); font.pixelSize: Style.font.body }
}
