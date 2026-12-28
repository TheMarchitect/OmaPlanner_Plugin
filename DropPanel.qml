import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// Drops down from the top of the screen the way the Super + ` console does:
// centered, flush with the bar, everything behind it dimmed. The window stops
// at the bar, so bar icons stay clickable and the card slides out from under it.
PanelWindow {
  id: root

  required property Item anchorItem
  property var bar: null
  property var owner: null
  property bool open: false
  property real heightShare: 0.5
  property real aspect: 2
  // Built on first open, then kept, so opening again is instant.
  property Component content: null
  property bool wanted: false
  property bool focusPrimed: false

  readonly property var anchorWindow: anchorItem ? anchorItem.QsWindow.window : null

  function dismiss() {
    if (owner && typeof owner.close === "function") owner.close()
    else open = false
  }

  screen: anchorWindow ? anchorWindow.screen : null
  visible: open || card.shown > 0
  color: "transparent"
  // Takes no room itself but keeps clear of the bar's, wherever the bar is.
  exclusionMode: ExclusionMode.Normal
  exclusiveZone: 0
  WlrLayershell.namespace: "omarchy-keyboard-panel"
  WlrLayershell.layer: WlrLayer.Overlay
  // Exclusive for a moment to take the keyboard, then OnDemand so other
  // monitors keep their pointer; the shell's own KeyboardPanel does the same.
  WlrLayershell.keyboardFocus: !open ? WlrKeyboardFocus.None
    : focusPrimed ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive

  anchors { top: true; bottom: true; left: true; right: true }

  function prime() { if (open && backingWindowVisible) primeTimer.restart() }
  function takeFocus() { if (open && loader.item) loader.item.takeFocus() }
  onBackingWindowVisibleChanged: prime()
  onOpenChanged: {
    focusPrimed = false
    if (open) {
      wanted = true
      prime()
      Qt.callLater(takeFocus)
      if (bar && bar.requestPopout) bar.requestPopout(owner || root)
    } else {
      primeTimer.stop()
      if (bar && bar.activePopout === (owner || root)) bar.releasePopout(owner || root)
    }
  }

  Timer {
    id: primeTimer
    interval: 75
    onTriggered: { root.focusPrimed = root.open; root.takeFocus() }
  }

  Rectangle {
    anchors.fill: parent
    color: "black"
    opacity: 0.6 * card.shown
  }

  MouseArea {
    anchors.fill: parent
    enabled: root.open
    acceptedButtons: Qt.AllButtons
    onPressed: root.dismiss()
    onWheel: function(wheel) { wheel.accepted = true }
  }

  Rectangle {
    id: card
    property real shown: root.open ? 1 : 0
    Behavior on shown {
      id: sliding
      NumberAnimation {
        duration: Style.duration(sliding.targetValue > 0 ? 260 : 160)
        easing.type: Easing.Bezier
        easing.bezierCurve: Style.easeOut
      }
    }
    height: Math.round(Math.min(root.height, Math.max(Style.space(320), root.height * root.heightShare)))
    width: Math.round(Math.min(root.width, height * root.aspect))
    x: Math.round((root.width - width) / 2)
    y: -height * (1 - shown)
    color: Commons.Color.popups.background

    // Clicks on the card stay on the card.
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

    Loader {
      id: loader
      anchors.fill: parent
      anchors.margins: Style.spacing.panelPadding
      active: root.wanted
      sourceComponent: root.content
      focus: true
    }
  }

  // Clicks on the other monitors close it too.
  Variants {
    model: root.open ? Quickshell.screens : []
    delegate: Component {
      PanelWindow {
        required property var modelData
        screen: modelData
        visible: root.open && !!root.screen && modelData.name !== root.screen.name
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "omarchy-keyboard-panel-dismiss"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        anchors { top: true; bottom: true; left: true; right: true }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: root.dismiss() }
      }
    }
  }
}
