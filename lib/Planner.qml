import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Everything inside the drop-down: header, map, buttons, and the saving.
Item {
  id: root

  property bool shown: false
  property bool dirty: false
  property bool resetArmed: false
  property string side: ""          // the list that is open: "today", "finished", "search"
  property var plan: ({ items: [], left: 0, overdue: 0, due: 0 })
  readonly property color ink: Commons.Color.popups.text
  readonly property color dim: Util.mix(Commons.Color.popups.background, ink, 0.55)
  signal closeRequested()

  function takeFocus() { if (!map.editing) map.forceActiveFocus() }

  function start() {
    store.recovered = false
    store.load(function(text) { map.load(text) }, function() { map.fresh() })
    hero.dive()
  }
  function finish() {
    calendar.node = null; side = ""; resetArmed = false
    map.stopEdit(); map.cancelCarry()
    flush()
  }
  function flush() {
    saveTimer.stop()
    if (store.loading) return   // what is in memory may be older than the file
    if (map.engine && map.engine.root) { var text = map.engine.serialize(); store.save(text, map.engine.fits(text)) }
    dirty = false
  }
  function refreshPlan() { if (map.engine && map.engine.root) plan = map.engine.today(new Date()) }
  function showSide(name) {
    calendar.node = null; map.stopEdit(); map.cancelCarry(); refreshPlan()
    side = side === name ? "" : name
    if (!side) map.forceActiveFocus()
  }
  function whole() { calendar.node = null; map.wholeMap() }

  onShownChanged: shown ? start() : finish()
  Component.onCompleted: if (shown) start()
  Component.onDestruction: if (dirty) flush()

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("../i18n") }
  Store { id: store; onLoaded: root.refreshPlan() }
  Timer { id: saveTimer; interval: 300; onTriggered: root.flush() }
  Timer { id: resetTimer; interval: 4000; onTriggered: root.resetArmed = false }
  Timer { interval: 60000; repeat: true; running: root.shown; onTriggered: { root.refreshPlan(); map.repaint() } }

  // The theme's own yellow, orange and magenta, so containers match everything else.
  WatchedFile { id: themeFile; path: Commons.Color.currentThemePath + "/colors.toml" }
  readonly property var containerColors: {
    var text = themeFile.text
    function named(name, fallback) {
      var m = new RegExp("^\\s*" + name + "\\s*=\\s*\"(#[0-9a-fA-F]{6})\"", "m").exec(text)
      return m ? m[1] : fallback
    }
    return { "--c1": Commons.Color.accent, "--c2": named("yellow", Commons.Color.warning), "--c3": named("orange", named("red", Commons.Color.urgent)), "--c4": named("magenta", ink) }
  }

  Keys.onPressed: function(event) {
    if (store.loading && event.key !== Qt.Key_Escape) { event.accepted = true; return }
    if (event.key === Qt.Key_Escape) {
      if (map.carry) map.cancelCarry()
      else if (calendar.node || root.side) { calendar.node = null; root.side = ""; map.forceActiveFocus() }
      else root.closeRequested()
      event.accepted = true
      return
    }
    if (event.key === Qt.Key_F && event.modifiers === Qt.ControlModifier) { if (root.side !== "search") root.showSide("search"); event.accepted = true; return }
    if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier) || map.editing) return
    var k = event.key, e = map.engine
    if (k === Qt.Key_Plus || k === Qt.Key_Equal) map.nudge(1)
    else if (k === Qt.Key_Minus || k === Qt.Key_Underscore) map.nudge(-1)
    else if (k === Qt.Key_0 || k === Qt.Key_Home) root.whole()
    else if (k === Qt.Key_Left || k === Qt.Key_Right || k === Qt.Key_Up || k === Qt.Key_Down) {
      e.fly = null
      e.tx += k === Qt.Key_Left ? 80 : k === Qt.Key_Right ? -80 : 0
      e.ty += k === Qt.Key_Up ? 80 : k === Qt.Key_Down ? -80 : 0
      map.repaint()
    } else return
    event.accepted = true
  }

  // ---- header ----
  Row {
    id: crumbs
    anchors.left: parent.left
    anchors.verticalCenter: hero.verticalCenter
    spacing: Style.space(6)
    // Deep in the map only the last few steps fit beside the title.
    readonly property var steps: map.crumbs.slice(-3)
    Repeater {
      model: crumbs.steps
      Row {
        id: step
        required property var modelData
        required property int index
        spacing: Style.space(6)
        readonly property bool last: index === crumbs.steps.length - 1
        Text { visible: step.index > 0 || map.crumbs.length > 3; textFormat: Text.PlainText; text: step.index > 0 ? "\u203A" : "\u2026"; color: root.dim; font.family: Style.font.family; font.pixelSize: Style.font.subtitle }
        Text {
          textFormat: Text.PlainText
          text: map.revision >= 0 ? map.label(step.modelData) : ""
          width: Math.min(implicitWidth, Style.space(130))
          elide: Text.ElideRight
          color: step.last || stepMouse.containsMouse ? root.ink : root.dim
          font.family: Style.font.family; font.pixelSize: Style.font.subtitle; font.bold: step.last
          MouseArea { id: stepMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { calendar.node = null; map.stopEdit(); map.flyTo(step.modelData) } }
        }
      }
    }
  }

  HeroTitle {
    id: hero
    anchors.horizontalCenter: parent.horizontalCenter
    firstWord: strings.t("hero.left")
    lastWord: strings.t("hero.right")
    captionColor: root.plan.overdue ? Commons.Color.urgent : root.dim
    caption: root.plan.overdue ? strings.tn("hero.overdue", root.plan.overdue).arg(Commons.I18n.formatNumber(root.plan.overdue))
      : root.plan.due ? strings.tn("hero.due", root.plan.due).arg(Commons.I18n.formatNumber(root.plan.due)) : strings.t("hero.clear")
    onClicked: root.whole()
  }

  Row {
    anchors.right: parent.right
    anchors.verticalCenter: hero.verticalCenter
    spacing: Style.space(7)
    readonly property bool bad: store.problem !== "" || store.recovered
    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Style.space(6); height: width; radius: width / 2; color: parent.bad ? Commons.Color.urgent : Commons.Color.accent }
    Text {
      textFormat: Text.PlainText
      color: parent.bad ? Commons.Color.urgent : Commons.Color.accent
      font.family: Style.font.family; font.pixelSize: Style.font.body
      text: store.problem === "failed" ? strings.t("status.failed").arg("map.json")
        : store.problem === "unreadable" ? strings.t("status.unreadable").arg("map.json")
        : store.problem === "toobig" ? strings.t("status.toobig").arg("map.json")
        : store.problem === "full" ? strings.t("status.full")
        : store.recovered ? strings.t("status.recovered").arg("map.damaged.json")
        : strings.t(root.dirty ? "status.saving" : "status.saved")
    }
  }

  // ---- map ----
  Rectangle {
    id: frame
    anchors { left: parent.left; right: parent.right; top: hero.bottom; bottom: tools.top; topMargin: Style.space(12); bottomMargin: Style.space(12) }
    color: "transparent"
    border.width: 1
    border.color: map.faint

    PlannerMap {
      id: map
      anchors.fill: parent
      anchors.margins: 1
      strings: strings
      containerColors: root.containerColors
      focus: true
      onChanged: { root.dirty = true; saveTimer.restart(); root.refreshPlan() }
      onPressed: calendar.node = null
      onDateRequested: function(node, x, y) {
        calendar.openFor(node)
        calendar.x = Util.clamp(x - calendar.width / 2, 6, Math.max(6, map.width - calendar.width - 6))
        calendar.y = Util.clamp(y - calendar.height - 18, 6, Math.max(6, map.height - calendar.height - 6))
      }
    }

    Item {
      id: sides
      anchors { right: parent.right; top: parent.top; bottom: parent.bottom; margins: Style.space(8) }
      width: Math.min(Style.space(350), parent.width - Style.space(16))
      visible: root.side !== ""
      TodaySheet { anchors.fill: parent; visible: root.side === "today"; strings: strings; map: map; plan: root.plan; onCloseRequested: root.showSide("") }
      FinishedSheet { anchors.fill: parent; visible: root.side === "finished"; strings: strings; map: map; onCloseRequested: root.showSide("") }
      SearchSheet { anchors.fill: parent; visible: root.side === "search"; strings: strings; map: map; onCloseRequested: root.showSide("") }
    }

    CalendarCard {
      id: calendar
      strings: strings
      onPicked: function(node, value) { map.setDue(node, value) }
    }
  }

  // ---- buttons ----
  Item {
    id: tools
    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
    height: whole.implicitHeight

    Row {
      spacing: Style.space(8)
      Button { text: "\u2212"; bordered: true; onClicked: map.nudge(-1) }
      Button { text: "+"; bordered: true; onClicked: map.nudge(1) }
      Button { id: whole; text: strings.t("button.whole"); bordered: true; onClicked: root.whole() }
      Button {
        text: strings.t(map.mode === "tree" ? "button.nested" : "button.branch")
        bordered: true
        onClicked: { calendar.node = null; map.toggleMode() }
      }
    }
    Text {
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: strings.t("hint")
      color: root.dim
      font.family: Style.font.family; font.pixelSize: Style.font.caption
    }
    Row {
      anchors.right: parent.right
      spacing: Style.space(8)
      Button {
        text: strings.t(root.resetArmed ? "button.resetArmed" : "button.reset")
        foreground: root.resetArmed ? Commons.Color.urgent : root.dim
        onClicked: {
          if (!root.resetArmed) { root.resetArmed = true; resetTimer.restart(); return }
          root.resetArmed = false; calendar.node = null; root.side = ""
          store.keepCopyBeforeReset(map.engine.serialize())
          map.fresh(); root.flush(); root.refreshPlan()
        }
      }
      Button { text: strings.t("button.search"); bordered: true; selected: root.side === "search"; onClicked: root.showSide("search") }
      Button { text: strings.t("button.finished"); bordered: true; selected: root.side === "finished"; onClicked: root.showSide("finished") }
      Button { text: strings.t("button.today"); bordered: true; selected: root.side === "today"; onClicked: root.showSide("today") }
    }
  }

  // Nothing can be changed in the moment before the file has been read.
  MouseArea { anchors.fill: parent; visible: store.loading; hoverEnabled: true; acceptedButtons: Qt.AllButtons; onWheel: function(wheel) { wheel.accepted = true } }
}
