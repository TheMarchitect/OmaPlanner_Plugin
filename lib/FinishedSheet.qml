import QtQuick
import qs.Commons
import qs.Commons as Commons

// What is finished, newest first, and what was deleted. Either can go back where it was.
SideSheet {
  id: sheet

  readonly property int most: 200
  readonly property var filed: visible && map.revision >= 0 && map.engine && map.engine.root ? map.engine.filed() : ({ done: [], deleted: [] })
  title: strings.t("finished.title")
  subtitle: filed.done.length ? strings.tn("finished.count", filed.done.length).arg(Commons.I18n.formatNumber(filed.done.length)) : ""

  function day(stamp) { return stamp ? new Date(stamp).toLocaleDateString(locale, "MMMM d") : "" }

  Repeater {
    model: sheet.filed.done.slice(0, sheet.most)
    SideSheet.Card {
      required property var modelData
      host: sheet
      node: modelData
      goes: false
      over: sheet.day(node.doneAt)
      button: sheet.strings.t("finished.undone")
      onUsed: sheet.map.putBack(node)
    }
  }
  SideSheet.Words { width: parent.width; visible: !sheet.filed.done.length; text: sheet.strings.t("finished.none"); font.pixelSize: Style.font.body }

  SideSheet.Words { width: parent.width; topPadding: Style.space(12); visible: sheet.filed.deleted.length > 0; text: sheet.strings.t("deleted.title"); color: sheet.ink; font.pixelSize: Style.font.subtitle; font.bold: true }
  Repeater {
    model: sheet.filed.deleted.slice(0, sheet.most)
    SideSheet.Card {
      required property var modelData
      host: sheet
      node: modelData
      goes: false
      over: sheet.day(node.deletedAt)
      button: sheet.strings.t("deleted.back")
      onUsed: sheet.map.putBack(node)
    }
  }
}
