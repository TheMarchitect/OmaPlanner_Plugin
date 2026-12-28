import QtQuick
import qs.Commons as Commons
import qs.Ui
import "lib"

// The bar icon. One click drops the planner down, a second puts it away.
BarWidget {
  id: root
  moduleName: "io.github.themarchitect.omaplanner"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool popupOpen: false
  readonly property bool opened: popupOpen
  function open() { popupOpen = true }
  function close() { popupOpen = false }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰨝"
    tooltipText: strings.t("tooltip")
    onPressed: function(mouseButton) { root.popupOpen = !root.popupOpen }
  }

  DropPanel {
    id: panel
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    // The two numbers that size it: share of the screen's height, and how
    // many times wider than tall. Super + ` uses the same ones.
    heightShare: Number(root.setting("height", 0.5)) || 0.5
    aspect: Number(root.setting("aspect", 2)) || 2
    content: Planner {
      shown: root.popupOpen
      onCloseRequested: root.close()
    }
  }
}
