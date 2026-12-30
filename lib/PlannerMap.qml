import QtQuick
import qs.Commons
import qs.Commons as Commons
import "Engine.js" as Engine

// The zoomable sheet: draws the map, and turns clicks, drags, scrolling and
// typing into changes on it. Behavior follows docs/web-version/index.html.
Item {
  id: map

  required property var strings
  property color paper: Commons.Color.popups.background
  property color ink: Commons.Color.popups.text
  property color accent: Commons.Color.accent
  property var containerColors: ({})
  readonly property color dim: Util.mix(paper, ink, 0.55)
  readonly property color faint: Util.mix(paper, ink, 0.28)
  readonly property bool animate: Style.duration(100) > 0

  property var engine: null
  property var crumbs: []
  property string mode: "nested"
  property int revision: 0          // goes up on every change to the map
  property var editing: null        // { n, kind: "name" | "note" }
  property bool animating: false
  property var hot: []
  property var hover: null
  property int delArm: 0
  property var carry: null          // { n, held }: being moved; held while the button is down
  property var sliding: null        // the progress bar being dragged
  property string crumbKey: ""

  signal changed()
  signal dateRequested(var node, real x, real y)
  signal pressed()

  clip: true

  onInkChanged: repaint()
  onPaperChanged: repaint()
  onContainerColorsChanged: repaint()
  onWidthChanged: fit()
  onHeightChanged: fit()

  FontMetrics { id: plainMetrics; font.family: Style.font.family; font.pixelSize: 100 }
  FontMetrics { id: boldMetrics; font.family: Style.font.family; font.pixelSize: 100; font.bold: true }
  readonly property string fontKey: Style.font.family
  onFontKeyChanged: Qt.callLater(function() { if (map.engine && map.engine.root) { map.engine.measureAll(); map.repaint() } })

  function textWidth(text, px, bold) { return (bold ? boldMetrics : plainMetrics).advanceWidth(text) * px / 100 }
  function label(n) { return n.title || strings.t("untitled") }

  function setup() {
    if (!engine) engine = Engine.create(function(title) { return map.textWidth(title || map.strings.t("untitled"), 1, true) })
  }
  function load(text) { setup(); stopEdit(); engine.restore(text); loaded() }
  function fresh() {
    setup(); stopEdit()
    engine.reset(strings.t("seed.title"), strings.t("seed.note"), strings.t("root"))
    loaded()
  }
  function loaded() {
    mode = engine.mode; crumbKey = ""; delArm = 0; carry = null; sliding = null
    if (engine.vw > 0) { engine.setLimits(); engine.applyCamera() }
    revision++; fit(); repaint()
  }
  function fit() { if (engine && engine.root) { engine.resize(width, height); repaint() } }
  function repaint() { canvas.requestPaint() }
  function kick() { animating = true }

  function touched(structural) {
    if (structural) crumbKey = ""
    engine.stats(); revision++; repaint(); changed()
  }
  // The lists hand back copies of containers, so find the real one before using it.
  function live(n) { return engine.byId(n.id) || engine.root }
  function flyTo(n) { n = live(n); engine.flyTo(engine.fitOf(n), Date.now(), animate); kick(); repaint() }
  function wholeMap() { stopEdit(); flyTo(engine.root) }
  function nudge(dir) { engine.wheel(width / 2, height / 2, dir * 0.7); kick() }
  function toggleMode() {
    stopEdit()
    engine.setMode(engine.mode === "tree" ? "nested" : "tree")
    mode = engine.mode; touched(true)
  }
  function setDue(n, value) { if (value) n.due = value; else delete n.due; touched(false) }
  // After something leaves or comes back the rest is laid out again, so frame what you were in.
  function settle(near) {
    var a = engine.active
    for (var p = a; p; p = p.parent) if (Engine.filed(p)) a = null
    flyTo(near || a || engine.root)
  }
  function markDone(n) {
    n = live(n)
    if (!n.parent) return
    stopEdit(); carry = null
    var a = engine.active, inside = false
    for (var p = a; p; p = p.parent) if (p === n) inside = true
    engine.finish(n); touched(true); settle(inside ? n.parent : null)
  }
  function putBack(n) { n = live(n); if (!n.parent) return; stopEdit(); carry = null; engine.putBack(n); touched(true); flyTo(n) }

  // ---- moving a container into another ----
  // Where it would land from here, or null when it cannot go there.
  function dropAt(x, y) {
    var to = engine.nodeAt(x, y) || engine.root
    return engine.canMove(carry.n, to) ? to : null
  }
  function drop(x, y) {
    var n = carry.n, to = dropAt(x, y)
    carry = null
    if (to && engine.move(n, to)) { touched(true); flyTo(to) } else repaint()
  }
  function cancelCarry() { carry = null; repaint() }
  function slideTo(x) {
    var b = sliding
    if (engine.setProgress(b.n, (x - b.x0) / (b.x1 - b.x0) * 100)) touched(false)
  }

  // ---- typing ----
  function startEdit(n, kind) {
    stopEdit()
    var field = kind === "name" ? nameField : noteField
    field.text = (kind === "name" ? n.title : n.note) || ""
    editing = { n: n, kind: kind }
    field.cursorPosition = field.text.length
    field.forceActiveFocus()
    repaint()
  }
  function stopEdit() {
    if (!editing) return
    editing = null
    nameField.placed = false; noteField.placed = false
    map.forceActiveFocus()
    repaint()
  }

  function act(h, x, y) {
    var n = h.n
    if (h.kind !== "del") delArm = 0
    if (h.kind === "add") { var c = engine.addInside(n); touched(true); flyTo(n); startEdit(c, "name") }
    else if (h.kind === "insert") { var m = engine.insertBefore(n); touched(true); flyTo(m); startEdit(m, "name") }
    else if (h.kind === "title") startEdit(n, "name")
    else if (h.kind === "note") startEdit(n, "note")
    else if (h.kind === "date") dateRequested(n, x, y)
    else if (h.kind === "pri") { n.priority = { normal: "high", high: "low", low: "normal" }[n.priority || "normal"]; touched(false) }
    else if (h.kind === "est") { var m = n.est || 30; n.est = m >= 240 ? 15 : [30, 45, 60, 120, 180, 240].filter(function(v) { return v > m })[0]; touched(false) }
    else if (h.kind === "move") { carry = { n: n, held: false }; hover = { x: x, y: y }; repaint() }
    else if (h.kind === "done") markDone(n)
    else if (h.kind === "del") {
      if (delArm === n.id) { delArm = 0; var p = engine.remove(n); touched(true); flyTo(p) }
      else { delArm = n.id; disarm.restart(); repaint() }
    }
  }
  Timer { id: disarm; interval: 3500; onTriggered: { map.delArm = 0; map.repaint() } }

  // ---- words ----
  function dueWords(due, brief) {
    var diff = Engine.dayDiff(due, new Date())
    var day = Engine.fromIso(due).toLocaleDateString(Qt.locale(Commons.I18n.formatLocale), "MMM d")
    if (diff < 0) return strings.t("due.overdue").arg(day)
    if (diff === 0) return strings.t(brief ? "due.short.today" : "due.today")
    if (diff === 1) return strings.t(brief ? "due.short.tomorrow" : "due.tomorrow")
    return brief ? day : strings.t("due.on").arg(day)
  }
  function meta(n) { return n.due ? dueWords(n.due, false) : "" }
  function estWords(n) {
    var m = n.est || 30
    return m >= 60 && m % 60 === 0 ? strings.t("est.hours").arg(Commons.I18n.formatNumber(m / 60)) : strings.t("est.minutes").arg(Commons.I18n.formatNumber(m))
  }

  // ---- drawing ----
  FrameAnimation {
    running: map.animating && map.visible
    onTriggered: {
      map.engine.step(Date.now(), frameTime * 1000, map.animate)
      map.animating = map.engine.moving()
      canvas.requestPaint()
    }
  }

  Canvas {
    id: canvas
    anchors.fill: parent
    onAvailableChanged: requestPaint()
    onPaint: { if (map.engine && map.engine.root && map.engine.vw > 0) map.draw(getContext("2d")) }
  }

  function colorOf(n) { return containerColors[n.color] || accent }

  // Text is set once at 40px and scaled, so it grows smoothly instead of
  // stepping through whole pixel sizes while zooming. Returns its width.
  function put(ctx, text, x, y, px, bold, align, color, alpha) {
    var w = textWidth(text, px, bold)
    if (alpha <= 0.01) return w
    ctx.save()
    ctx.globalAlpha = alpha
    ctx.fillStyle = color
    ctx.translate(align === "center" ? x - w / 2 : align === "right" ? x - w : x, y)
    ctx.scale(px / 40, px / 40)
    ctx.font = (bold ? "bold " : "") + "40px \"" + Style.font.family + "\""
    ctx.textAlign = "left"; ctx.textBaseline = "middle"
    ctx.fillText(text, 0, 0)
    ctx.restore()
    return w
  }
  function box(ctx, x, y, w, h, r) {
    ctx.beginPath()
    if (r > 0.5) ctx.roundedRect(x, y, w, h, r, r); else ctx.rect(x, y, w, h)
  }
  function line(ctx, x0, y0, x1, y1) { ctx.beginPath(); ctx.moveTo(x0, y0); ctx.lineTo(x1, y1); ctx.stroke() }
  function under(x0, y0, x1, y1) { return !!hover && hover.x >= x0 && hover.x <= x1 && hover.y >= y0 && hover.y <= y1 }

  function draw(ctx) {
    var e = engine
    ctx.reset()
    drawDots(ctx)
    hot = []
    if (e.mode === "tree") e.computeOpen(e.root)
    var kids = e.root.children
    for (var i = 0; i < kids.length; i++) drawNode(ctx, kids[i], 1)
    if (e.mode === "tree") {
      var last = kids.length ? kids[kids.length - 1].rect : { x: 0, y: -60, w: 300, h: 0 }
      linePlus(ctx, (last.x + last.w / 2) * e.s + e.tx, (last.y + last.h + 60) * e.s + e.ty, "add", e.root, dim, 1)
    }
    if (!kids.length) put(ctx, strings.t("empty"), e.vw / 2, e.vh / 2, Style.font.heading, false, "center", dim, 1)
    drawControls(ctx)
    drawCarry(ctx)
    placeEditor()
  }

  function drawDots(ctx) {
    var e = engine, sp = 40 * e.s
    while (sp < 22) sp *= 2
    while (sp >= 44) sp /= 2
    var frac = (sp - 22) / 22, layers = [[sp, frac * 0.9], [sp * 2, 0.9]]
    ctx.fillStyle = faint
    for (var i = 0; i < 2; i++) {
      var step = layers[i][0]
      if (layers[i][1] < 0.03) continue
      ctx.globalAlpha = layers[i][1] * 0.7
      var x0 = ((e.tx % step) + step) % step, y0 = ((e.ty % step) + step) % step
      for (var x = x0; x < e.vw; x += step) for (var y = y0; y < e.vh; y += step) ctx.fillRect(x - 0.7, y - 0.7, 1.4, 1.4)
    }
    ctx.globalAlpha = 1
  }

  function drawNode(ctx, n, alpha) {
    var e = engine, tree = e.mode === "tree", r = n.rect
    var sx = r.x * e.s + e.tx, sy = r.y * e.s + e.ty, sw = r.w * e.s, sh = r.h * e.s, c = colorOf(n)
    n.g = null
    if (sw < 2 || sx > e.vw || sy > e.vh || sx + sw < 0 || sy + sh < 0) {
      if (tree && sw >= 2 && n.children && n.ko > 0.01) branches(ctx, n, alpha, c, sx, sy, sw, sh, alpha)
      return
    }
    if (carry && carry.n === n) alpha *= 0.4
    var t = tree && n.children ? 0 : e.openness(sw, sh), rad = Math.min(Style.cornerRadius, Math.min(sw, sh) * 0.07)

    box(ctx, sx, sy, sw, sh, rad)
    if (tree) { ctx.globalAlpha = alpha; ctx.fillStyle = paper; ctx.fill() }
    // The same lift the world clock gives its rows. It fades once a container is
    // far bigger than the window, or deep inside the map they would add up.
    var lift = Util.clamp((12 - e.ratio(sw, sh)) / 9, 0, 1)
    if (lift > 0) { ctx.globalAlpha = alpha * lift * (n.children ? 0.06 : 0.09); ctx.fillStyle = ink; ctx.fill() }
    var high = n.priority === "high"
    ctx.globalAlpha = alpha * (high ? 1 : 0.5); ctx.strokeStyle = c
    ctx.lineWidth = Util.clamp(sw * 0.012, 0.75, 1.25) * (high ? 2 : 1); ctx.stroke()

    // The title slides from the middle of a closed container to the top left of an open one.
    var m = meta(n), typing = editing && editing.n === n ? editing.kind : ""
    var mix = function(a, b) { return a + (b - a) * t }
    var f = mix(Math.min(sh * 0.17, sw * 0.84 / n.tw, 56), Math.min(Util.clamp(sh * 0.06, 12, 28), sw * 0.6 / n.tw))
    var tw = n.tw * f
    var x = mix(sx + sw / 2 - tw / 2, sx + sw * 0.05), y = mix(sy + sh / 2 - (m ? f * 0.3 : 0), sy + sh * 0.095)
    n.g = { sx: sx, sy: sy, sw: sw, sh: sh, t: t, f: f, x: x, y: y, tw: tw }
    if (f >= 4) {
      if (typing !== "name") put(ctx, label(n), x, y, f, true, "left", ink, alpha * Util.clamp((f - 4) / 4, 0, 1) * (n.title ? 1 : 0.45))
      if (m && t < 0.98) {
        var mf = f * 0.5, mw = textWidth(m, mf, false)
        if (mw > sw * 0.88) mf *= sw * 0.88 / mw
        var late = n.due && Engine.dayDiff(n.due, new Date()) < 0
        if (mf >= 6) put(ctx, m, sx + sw / 2, sy + sh / 2 + f * 0.75, mf, false, "center", late ? Commons.Color.urgent : dim, alpha * (1 - t) * Util.clamp((mf - 6) / 3, 0, 1))
      }
    }
    if (sw > 70 && sh > 44) {
      // Open, it starts where a short title leaves room.
      var free = Util.clamp(0.1 + n.tw * Math.min(Util.clamp(sh * 0.06, 12, 28) / sw, 0.6 / n.tw), 0.55, 0.7)
      progressBar(ctx, n, mix(sx + sw * 0.1, sx + sw * free), sx + mix(sw * 0.9, sw * 0.95), mix(sy + sh * 0.84, y), Util.clamp(sh * 0.035, 5, 14), Util.clamp(sh * 0.035, 9, 13), alpha)
    }
    if (tree) {
      if (!n.children && t > 0.01) leafBody(ctx, n, alpha * t, c, typing)
      branches(ctx, n, alpha, c, sx, sy, sw, sh, alpha)
      return
    }
    if (t <= 0.01) return
    if (n.children) { for (var i = 0; i < n.children.length; i++) drawNode(ctx, n.children[i], alpha * t); return }
    leafBody(ctx, n, alpha * t, c, typing)
  }

  // How much is done: a framed bar that fills up, with the number beside it when there is room.
  // On a container that holds nothing it is a slider, with a handle.
  function progressBar(ctx, n, x0, x1, y, bh, wf, alpha) {
    // Room is kept for the widest number, so the bar does not change length as it fills.
    var full = Commons.I18n.formatNumber(100), room = x1 - x0
    for (var key of ["meta.pct", "meta.pctShort"]) {
      var keep = textWidth(strings.t(key).arg(full), wf, false)
      if (keep * 2.4 > room) continue
      put(ctx, strings.t(key).arg(Commons.I18n.formatNumber(n.pct)), x1, y, wf, false, "right", n.pct ? ink : dim, alpha)
      x1 -= keep + wf * 0.8
      break
    }
    var edge = bh >= 8 ? 2.5 : 1.5, round = Math.min(Style.cornerRadius, bh / 2), fill = containerColors["--c2"] || accent
    var slider = !n.auto && x1 - x0 >= 60 && alpha > 0.6 && !carry
    var on = slider && (sliding ? sliding.n === n : under(x0 - 8, y - 11, x1 + 8, y + 11))
    box(ctx, x0, y - bh / 2, x1 - x0, bh, round)
    ctx.globalAlpha = alpha * 0.1; ctx.fillStyle = ink; ctx.fill()
    ctx.globalAlpha = alpha * (on ? 0.9 : 0.55); ctx.strokeStyle = ink; ctx.lineWidth = 1; ctx.stroke()
    if (n.pct > 0) {
      box(ctx, x0 + edge, y - bh / 2 + edge, (x1 - x0 - edge * 2) * n.pct / 100, bh - edge * 2, Math.max(0, round - edge))
      ctx.globalAlpha = alpha; ctx.fillStyle = fill; ctx.fill()
    }
    if (!slider) return
    var hw = on ? 4 : 2.5, hh = bh / 2 + (on ? 5 : 3), hx = Util.clamp(x0 + (x1 - x0) * n.pct / 100, x0 + hw, x1 - hw)
    box(ctx, hx - hw, y - hh, hw * 2, hh * 2, Math.min(Style.cornerRadius, hw))
    ctx.globalAlpha = alpha; ctx.fillStyle = on ? ink : fill; ctx.fill()
    hot.push({ x0: x0 - 8, y0: y - 11, x1: x1 + 8, y1: y + 11, n: n, kind: "slide", bar: { n: n, x0: x0, x1: x1 } })
  }

  // The first `need` lines of a note, so a very long one costs no more to draw.
  function wrapped(n, chars, need) {
    var key = chars.toFixed(2) + "|" + Style.font.family
    if (n.wrap && n.wrap.key === key && n.wrap.note === n.note && n.wrap.need >= need) return n.wrap.lines
    var lines = Engine.wrapText(n.note, chars, need, function(t) { return textWidth(t, 1, false) })
    n.wrap = { key: key, note: n.note, need: need, lines: lines }
    return lines
  }
  function leafBody(ctx, n, alpha, c, typing) {
    if (typing === "note") return
    var g = n.g, pad = g.sw * 0.05, nf = noteSize(g), lh = nf * 1.45, y = g.sy + g.sh * 0.22 + lh * 0.6, end = g.sy + g.sh * 0.84
    if (n.note) {
      var lines = wrapped(n, (g.sw - pad * 2) / nf, Util.clamp(Math.ceil((end - y) / lh) + 1, 1, 2000))
      for (var i = 0; i < lines.length && y <= end; i++) { put(ctx, lines[i], g.sx + pad, y, nf, false, "left", ink, alpha * 0.85); y += lh }
      y += lh * 0.5
    } else if (n === engine.active) {
      put(ctx, strings.t("note.placeholder"), g.sx + pad, y, nf, false, "left", dim, alpha * 0.7); y += lh * 1.5
    }
    var files = n.files || []
    for (var k = 0; k < files.length && y <= end; k++) { put(ctx, "󰈔 " + files[k], g.sx + pad, y, nf * 0.92, false, "left", dim, alpha); y += lh * 1.15 }
  }
  function noteSize(g) { return Util.clamp(g.sh * 0.05, 9, 18) }

  // ---- branch view ----
  function branches(ctx, n, alpha, c, sx, sy, sw, sh, vis) {
    var e = engine, x0 = sx + sw, y0 = sy + sh / 2, gap = sw * Engine.GX, k = n.children ? n.ko : 0
    ctx.lineWidth = Util.clamp(sw * 0.008, 0.75, 1.5)
    if (n.children && k < 0.98 && sw > 24) { // closed: a short stub says there is more
      ctx.globalAlpha = alpha * (1 - k) * 0.6; ctx.strokeStyle = c; ctx.fillStyle = c
      line(ctx, x0, y0, x0 + gap * 0.3, y0)
      ctx.beginPath(); ctx.arc(x0 + gap * 0.3, y0, Math.max(1.5, sw * 0.014), 0, 6.2832); ctx.fill()
    }
    if (n.children && k > 0.01) {
      ctx.globalAlpha = alpha * k * 0.55; ctx.strokeStyle = c
      var ends = n.children.map(function(ch) { return [ch.rect.x * e.s + e.tx, (ch.rect.y + ch.rect.h / 2) * e.s + e.ty] })
      ends.forEach(function(p) { ctx.beginPath(); ctx.moveTo(x0, y0); ctx.bezierCurveTo(x0 + gap * 0.5, y0, p[0] - gap * 0.5, p[1], p[0], p[1]); ctx.stroke() })
      n.children.forEach(function(ch) { drawNode(ctx, ch, alpha * k) })
      n.children.forEach(function(ch, i) { if (ch.rect.w * e.s >= 26) linePlus(ctx, (x0 + ends[i][0]) / 2, (y0 + ends[i][1]) / 2, "insert", ch, c, alpha * k) })
      if (sw >= 70) linePlus(ctx, x0 + Math.min(14, gap * 0.16), y0, "add", n, c, alpha * k)
    } else if (!n.children && sw >= 40) {
      var px = x0 + Math.min(gap * 0.3, 24)
      ctx.globalAlpha = alpha * 0.3; ctx.strokeStyle = c
      line(ctx, x0, y0, px, y0)
      linePlus(ctx, px, y0, "add", n, c, vis)
    }
  }
  function linePlus(ctx, x, y, kind, n, c, vis) {
    if (vis < 0.6 || x < -20 || x > engine.vw + 20 || y < -20 || y > engine.vh + 20) return
    var near = hover && Math.abs(hover.x - x) < 40 && Math.abs(hover.y - y) < 40
    plusBox(ctx, x, y, near ? 9 : 7, c, near ? 1 : 0.4)
    hot.push({ x0: x - 15, y0: y - 15, x1: x + 15, y1: y + 15, n: n, kind: kind })
  }

  // ---- controls along the bottom of the container you are in ----
  function plusBox(ctx, x, y, r, c, alpha) {
    var on = under(x - r - 4, y - r - 4, x + r + 4, y + r + 4)
    box(ctx, x - r, y - r, r * 2, r * 2, Math.min(Style.cornerRadius, r))
    ctx.globalAlpha = alpha; ctx.fillStyle = on ? c : paper; ctx.fill()
    ctx.strokeStyle = c; ctx.lineWidth = 1; ctx.stroke()
    ctx.strokeStyle = on ? paper : c; ctx.lineWidth = 1.5
    line(ctx, x - r * 0.5, y, x + r * 0.5, y); line(ctx, x, y - r * 0.5, x, y + r * 0.5)
  }
  readonly property real tagSize: Style.font.bodySmall
  function tagWidth(text) { return textWidth(text, tagSize, false) + 16 }
  function tag(ctx, x, y, text, kind, n, color) {
    var w = tagWidth(text), h = tagSize * 1.9, on = under(x, y - h / 2, x + w, y + h / 2)
    box(ctx, x, y - h / 2, w, h, Math.min(Style.cornerRadius, h / 2))
    ctx.globalAlpha = 1; ctx.fillStyle = paper; ctx.fill()
    ctx.globalAlpha = on ? 0.12 : 0.04; ctx.fillStyle = ink; ctx.fill()
    ctx.globalAlpha = 1; ctx.strokeStyle = on ? dim : faint; ctx.lineWidth = 1; ctx.stroke()
    put(ctx, text, x + 8, y, tagSize, false, "left", color, 1)
    hot.push({ x0: x - 2, y0: y - h / 2 - 4, x1: x + w + 2, y1: y + h / 2 + 4, n: n, kind: kind })
    return w
  }
  function bigPlus(ctx, x, y, n, c) {
    plusBox(ctx, x, y, 10, c, 1)
    hot.push({ x0: x - 16, y0: y - 16, x1: x + 16, y1: y + 16, n: n, kind: "add" })
  }
  // What is being moved follows the pointer, and where it would land is outlined.
  function drawCarry(ctx) {
    if (!carry || !hover) return
    var to = dropAt(hover.x, hover.y), g = to && to.g
    if (g) { box(ctx, g.sx, g.sy, g.sw, g.sh, Math.min(Style.cornerRadius, g.sh * 0.07)); ctx.globalAlpha = 1; ctx.strokeStyle = accent; ctx.lineWidth = 3; ctx.stroke() }
    var name = label(carry.n), size = Style.font.body, where = !to ? strings.t(carry.held ? "move.stay" : "move.pick") : to.parent ? strings.t("move.into").arg(short(label(to))) : strings.t("move.top")
    var w = Math.max(textWidth(short(name), size, true), textWidth(where, tagSize, false)) + 20, h = size * 3.4
    var x = Util.clamp(hover.x + 14, 4, Math.max(4, engine.vw - w - 4)), y = Util.clamp(hover.y + 14, 4, Math.max(4, engine.vh - h - 4))
    box(ctx, x, y, w, h, Math.min(Style.cornerRadius, 6))
    ctx.globalAlpha = 1; ctx.fillStyle = paper; ctx.fill(); ctx.strokeStyle = to ? accent : dim; ctx.lineWidth = 1; ctx.stroke()
    put(ctx, short(name), x + 10, y + h * 0.32, size, true, "left", ink, 1)
    put(ctx, where, x + 10, y + h * 0.7, tagSize, false, "left", to ? ink : dim, 1)
  }
  function short(text) { return text.length > 32 ? text.slice(0, 31) + "\u2026" : text }
  function drawControls(ctx) {
    var e = engine, tree = e.mode === "tree", path = e.focusPath(), n = path[path.length - 1]
    if (e.active !== n) { e.active = n; if (!n.children) Qt.callLater(repaint) }
    var key = path.map(function(p) { return p.id + label(p) }).join(">")
    if (key !== crumbKey) { crumbKey = key; crumbs = path }
    if (!n.parent) { if (!tree) bigPlus(ctx, e.vw / 2, e.vh - 22, n, dim); return }
    var g = n.g
    if (!g || carry) return
    var c = colorOf(n), left, right, y
    if (tree) { // the row sits just under the container
      left = Math.max(8, Math.min(g.sx, e.vw - 480)); right = e.vw - 8
      y = Math.min(g.sy + g.sh + 20, e.vh - 18)
    } else {
      left = Math.max(g.sx, 0) + 12; right = Math.min(g.sx + g.sw, e.vw) - 12
      y = Math.min(g.sy + g.sh, e.vh) - 20
      if (y < g.sy + 44 || right - left < 150) return
    }
    hot.push({ x0: g.x - 6, y0: g.y - g.f * 0.8 - 4, x1: g.x + Math.max(g.tw, 60) + 6, y1: g.y + g.f * 0.8 + 4, n: n, kind: "title" })
    if (!n.children && g.t > 0.5) hot.push({ x0: g.sx, y0: g.sy + g.sh * 0.2, x1: g.sx + g.sw, y1: g.sy + g.sh * 0.85, n: n, kind: "note" })
    var x = left, late = n.due && Engine.dayDiff(n.due, new Date()) < 0
    x += tag(ctx, x, y, n.due ? dueWords(n.due, true) : strings.t("tag.date"), "date", n, late ? Commons.Color.urgent : n.due ? ink : dim) + 6
    x += tag(ctx, x, y, strings.t("priority." + (n.priority || "normal")), "pri", n, n.priority === "high" ? c : dim) + 6
    x += tag(ctx, x, y, estWords(n), "est", n, n.est ? ink : dim) + 6
    x += tag(ctx, x, y, strings.t("tag.move"), "move", n, dim) + 6
    x += tag(ctx, x, y, strings.t("tag.done"), "done", n, ink) + 6
    var armed = delArm === n.id, words = strings.t(armed ? "tag.deleteArmed" : "tag.delete"), dw = tagWidth(words)
    if (tree) { tag(ctx, x, y, words, "del", n, armed ? Commons.Color.urgent : dim); return }
    if (right - dw > x + 30) {
      tag(ctx, right - dw, y, words, "del", n, armed ? Commons.Color.urgent : dim)
      bigPlus(ctx, Math.max(x + 14, Math.min((left + right) / 2, right - dw - 20)), y, n, c)
    } else bigPlus(ctx, Math.min(x + 12, right - 10), y, n, c)
  }

  function placeEditor() {
    if (!editing || !editing.n.g) return
    var g = editing.n.g
    if (editing.kind === "name") {
      var fs = Math.max(13, g.f), closed = g.t < 0.5, w = Math.max(150, closed ? g.sw * 0.92 : g.sw * 0.6)
      nameField.font.pixelSize = Math.round(fs)
      nameField.horizontalAlignment = closed ? TextInput.AlignHCenter : TextInput.AlignLeft
      nameBox.width = w; nameBox.height = fs * 1.6
      nameBox.x = closed ? g.sx + g.sw / 2 - w / 2 : g.x - 6; nameBox.y = g.y - fs * 0.8
      nameField.placed = true
    } else {
      noteField.font.pixelSize = Math.round(Math.max(12, noteSize(g)))
      noteBox.x = g.sx + g.sw * 0.05 - 6; noteBox.y = g.sy + g.sh * 0.2
      noteBox.width = g.sw * 0.9 + 12; noteBox.height = g.sh * 0.62
      noteField.placed = true
    }
  }

  component EditBox: Rectangle {
    color: Util.mix(map.paper, map.ink, 0.06)
    border.width: 1
    border.color: map.accent
    radius: Math.min(Style.cornerRadius, 6)
  }

  // ---- pointer ----
  function hotAt(x, y) {
    for (var i = hot.length - 1; i >= 0; i--) { var h = hot[i]; if (x >= h.x0 && x <= h.x1 && y >= h.y0 && y <= h.y1) return h }
    return null
  }

  MouseArea {
    id: pointer
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    property real lastX: 0
    property real lastY: 0
    property real downX: 0
    property real downY: 0
    property bool moved: false
    property bool overHot: false
    cursorShape: map.sliding ? Qt.SizeHorCursor : map.carry || moved && pressed ? Qt.ClosedHandCursor : overHot ? Qt.PointingHandCursor : Qt.OpenHandCursor

    Timer {
      id: hold
      interval: 520
      onTriggered: {
        var n = map.engine.nodeAt(pointer.downX, pointer.downY)
        if (n && !pointer.moved && !map.carry) { map.carry = { n: n, held: true }; map.hover = { x: pointer.downX, y: pointer.downY }; map.repaint() }
      }
    }
    onPressed: function(mouse) {
      map.pressed(); map.stopEdit(); map.forceActiveFocus()
      map.engine.fly = null; map.engine.pendingZ = 0
      lastX = downX = mouse.x; lastY = downY = mouse.y; moved = false
      if (mouse.button !== Qt.LeftButton) return
      var h = map.hotAt(mouse.x, mouse.y)
      if (h && h.kind === "slide") { map.sliding = h.bar; map.slideTo(mouse.x); map.repaint() }
      else if (!map.carry) hold.restart()
    }
    onPositionChanged: function(mouse) {
      map.hover = { x: mouse.x, y: mouse.y }
      if (!pressed) {
        overHot = !!map.hotAt(mouse.x, mouse.y)
        map.repaint()
        return
      }
      if (map.sliding) { map.slideTo(mouse.x); return }
      if (!moved && Math.abs(mouse.x - downX) + Math.abs(mouse.y - downY) <= 6) return
      if (!moved) { moved = true; hold.stop() }
      if (map.carry && map.carry.held) { map.repaint(); return }
      map.engine.tx += mouse.x - lastX; map.engine.ty += mouse.y - lastY
      lastX = mouse.x; lastY = mouse.y
      map.repaint()
    }
    onReleased: function(mouse) {
      hold.stop()
      if (map.sliding) { map.sliding = null; map.repaint(); return }
      if (map.carry && map.carry.held) { // held and dragged moves it; held and let go renames it
        var held = map.carry.n
        if (moved) map.drop(mouse.x, mouse.y); else { map.cancelCarry(); map.startEdit(held, "name") }
        moved = false
        return
      }
      if (moved) { moved = false; return }
      if (map.carry) { if (mouse.button === Qt.LeftButton) map.drop(mouse.x, mouse.y); else map.cancelCarry(); return }
      var n = map.engine.nodeAt(mouse.x, mouse.y)
      if (mouse.button === Qt.RightButton) { if (n) map.startEdit(n, "name"); return }
      if (mouse.button !== Qt.LeftButton) return
      var h = map.hotAt(mouse.x, mouse.y)
      if (h) { map.act(h, mouse.x, mouse.y); return }
      if (n) map.flyTo(n)
    }
    onCanceled: { hold.stop(); moved = false; map.sliding = null; if (map.carry && map.carry.held) map.cancelCarry() }
    onExited: { if (!pressed) map.hover = null; overHot = false; map.repaint() }
    onWheel: function(wheel) {
      var d = wheel.pixelDelta.y || wheel.angleDelta.y
      map.engine.wheel(wheel.x, wheel.y, d * (wheel.modifiers & Qt.ControlModifier ? 0.012 : 0.0022))
      map.kick()
    }
  }

  PinchHandler {
    target: null
    onScaleChanged: function(delta) {
      map.engine.fly = null
      map.engine.zoomAt(centroid.position.x, centroid.position.y, delta)
      map.repaint()
    }
  }

  EditBox {
    id: nameBox
    visible: !!map.editing && map.editing.kind === "name" && nameField.placed
    TextInput {
      id: nameField
      property bool placed: false
      anchors.fill: parent
      anchors.leftMargin: 6; anchors.rightMargin: 6
      verticalAlignment: TextInput.AlignVCenter
      clip: true
      maximumLength: 500
      color: map.ink
      selectionColor: Style.selectionFill
      selectedTextColor: map.ink
      font.family: Style.font.family
      font.bold: true
      onTextEdited: { map.editing.n.title = text; map.engine.measureNode(map.editing.n); map.touched(true) }
      Keys.onReturnPressed: map.stopEdit()
      Keys.onEnterPressed: map.stopEdit()
      Keys.onEscapePressed: map.stopEdit()
      Text {
        anchors.fill: parent
        visible: nameField.text === "" && nameField.preeditText === ""
        textFormat: Text.PlainText
        text: map.strings.t("name.placeholder")
        color: map.dim
        font: nameField.font
        horizontalAlignment: nameField.horizontalAlignment
        verticalAlignment: Text.AlignVCenter
      }
    }
  }

  EditBox {
    id: noteBox
    visible: !!map.editing && map.editing.kind === "note" && noteField.placed
    Flickable {
      id: noteFlick
      anchors.fill: parent
      anchors.margins: 6
      clip: true
      contentHeight: noteField.implicitHeight
      boundsBehavior: Flickable.StopAtBounds
      TextEdit {
        id: noteField
        property bool placed: false
        width: noteFlick.width
        height: Math.max(implicitHeight, noteFlick.height)
        textFormat: TextEdit.PlainText
        wrapMode: TextEdit.Wrap
        color: map.ink
        selectionColor: Style.selectionFill
        selectedTextColor: map.ink
        font.family: Style.font.family
        onTextChanged: {
          if (!map.editing || map.editing.kind !== "note" || (map.editing.n.note || "") === text) return
          map.editing.n.note = text.slice(0, Engine.MAX_NOTE)
          map.touched(false)
        }
        onCursorRectangleChanged: {
          var r = cursorRectangle
          if (r.y < noteFlick.contentY) noteFlick.contentY = r.y
          else if (r.y + r.height > noteFlick.contentY + noteFlick.height) noteFlick.contentY = r.y + r.height - noteFlick.height
        }
        Keys.onEscapePressed: map.stopEdit()
      }
    }
  }
}
