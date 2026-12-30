import QtQuick
import qs.Commons
import qs.Commons as Commons
import "Engine.js" as Engine

// The top tasks laid against the clock, one card each like the world clock's rows.
SideSheet {
  id: sheet

  property var plan: ({ items: [], left: 0, overdue: 0, due: 0 })
  title: strings.t("today.title")
  subtitle: new Date().toLocaleDateString(locale, "dddd, MMMM d")

  Repeater {
    model: sheet.plan.items
    SideSheet.Card {
      id: item
      required property var modelData
      readonly property bool late: !!node.due && Engine.dayDiff(node.due, new Date()) < 0
      host: sheet
      node: modelData.node
      over: sheet.strings.t("today.span")
        .arg(modelData.start.toLocaleTimeString(sheet.locale, Locale.ShortFormat))
        .arg(modelData.end.toLocaleTimeString(sheet.locale, Locale.ShortFormat))
      button: sheet.strings.t("today.done")
      onUsed: sheet.map.markDone(node)
      SideSheet.Words { visible: text !== ""; width: parent.width; text: item.node.due ? sheet.map.dueWords(item.node.due, false) : ""; color: item.late ? Commons.Color.urgent : sheet.dim }
      SideSheet.Words { visible: item.node.priority === "high"; width: parent.width; text: sheet.strings.t("today.high"); color: sheet.ink }
    }
  }

  SideSheet.Words { width: parent.width; visible: !sheet.plan.items.length; text: sheet.strings.t("today.none"); font.pixelSize: Style.font.body }
  SideSheet.Words { width: parent.width; visible: sheet.plan.left > 0; text: sheet.strings.tn("today.left", sheet.plan.left).arg(Commons.I18n.formatNumber(sheet.plan.left)) }
  SideSheet.Words { width: parent.width; visible: sheet.plan.items.length > 0; text: sheet.strings.t("today.rule") }
}
