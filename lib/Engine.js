// The map itself: containers, layout, camera, saving format. Ported from
// docs/web-version/index.html and kept free of Qt, so tests/engine.test.cjs can run it.
// `create(measure)` takes a function giving a title's width at 1px.

var WORLD_W = 1600, WORLD_H = 1000
var COLORS = ["--c1", "--c2", "--c3", "--c4"]
var SHR = 0.45, GX = 0.55, GY = 0.25
// Far past any real map. These only stop a broken file from hanging the shell. Store.qml never
// reads more than MAX_BYTES of a file, and nothing past these limits is saved, so whatever is
// saved can be opened again. Qt's own JSON reader gives up a little past 500 containers deep.
var MAX_BYTES = 8 * 1024 * 1024, MAX_DEPTH = 500, MAX_NODES = 100000, MAX_TITLE = 500, MAX_NOTE = 1000000
var TOO_LARGE = "map too large"

function clamp(v, a, b) { return Math.min(b, Math.max(a, v)) }
function lerp(a, b, t) { return a + (b - a) * t }
function smooth(v, a, b) { var t = clamp((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t) }
function pad2(n) { return (n < 10 ? "0" : "") + n }
function iso(d) { return d.getFullYear() + "-" + pad2(d.getMonth() + 1) + "-" + pad2(d.getDate()) }
function fromIso(s) { var p = s.split("-"); return new Date(+p[0], +p[1] - 1, +p[2]) }
function dayDiff(due, now) {
  var a = fromIso(due), b = new Date(now.getFullYear(), now.getMonth(), now.getDate())
  return Math.round((a - b) / 864e5)
}

// The size of `text` as UTF-8, which is what is on disk.
function byteLength(text) {
  var n = text.length
  for (var i = 0; i < text.length; i++) {
    var c = text.charCodeAt(i)
    if (c > 0x7F) n += c > 0x7FF && (c < 0xD800 || c > 0xDFFF) ? 2 : 1
  }
  return n
}

function has(o, k) { return Object.prototype.hasOwnProperty.call(o, k) }

function isStamp(v) { return typeof v === "string" && /^\d{4}-\d{2}-\d{2}T[\d:.]+Z$/.test(v) }
// Finished and deleted containers keep their place in `kids`. `children` is what is on the canvas.
function filed(n) { return n.status === "done" || !!n.deletedAt }

// A saved map can be edited by other tools, so take only what we know from it.
function cleanNode(raw, depth, counter) {
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) return null
  if (depth > MAX_DEPTH || ++counter.count > MAX_NODES) throw new Error(TOO_LARGE)
  var n = { title: typeof raw.title === "string" ? raw.title.slice(0, MAX_TITLE) : "" }
  if (typeof raw.id === "number" && raw.id > 0 && raw.id % 1 === 0 && !counter.ids[raw.id]) { n.id = raw.id; counter.ids[raw.id] = true }
  if (COLORS.indexOf(raw.color) >= 0) n.color = raw.color
  if (typeof raw.note === "string") n.note = raw.note.slice(0, MAX_NOTE)
  if (Array.isArray(raw.files)) n.files = raw.files.filter(function(f) { return typeof f === "string" }).slice(0, 100)
  if (typeof raw.due === "string" && /^\d{4}-\d{2}-\d{2}$/.test(raw.due)) n.due = raw.due
  if (["high", "normal", "low"].indexOf(raw.priority) >= 0) n.priority = raw.priority
  if (raw.status === "done") n.status = "done"
  if (typeof raw.progress === "number" && raw.progress >= 1) n.progress = Math.min(100, Math.round(raw.progress))
  if (isStamp(raw.doneAt)) n.doneAt = raw.doneAt
  if (isStamp(raw.deletedAt)) n.deletedAt = raw.deletedAt
  if (n.deletedAt && Array.isArray(raw.held)) n.held = raw.held.filter(function(id) { return typeof id === "number" })
  if (typeof raw.est === "number" && raw.est > 0 && raw.est < 1e5) n.est = raw.est
  if (Array.isArray(raw.children)) {
    var kids = raw.children.map(function(c) { return cleanNode(c, depth + 1, counter) }).filter(function(c) { return c !== null })
    if (kids.length || depth === 0) n.kids = kids
  }
  return n
}

// The first `need` lines of a note, none wider than `max`. A word too long for a line, such
// as a path or a link, breaks after a slash or similar when it can, and anywhere when it cannot.
function wrapText(text, max, need, width) {
  var lines = [], at = 0, cap = Math.ceil(max * 8) + 1 // more letters than one line can hold
  while (at <= text.length && lines.length < need) {
    var stop = text.indexOf("\n", at)
    if (stop < 0) stop = text.length
    // No more of a paragraph than could fill the lines left.
    var words = text.slice(at, Math.min(stop, at + cap * (need - lines.length) + 200)).split(/\s+/), cur = ""
    for (var i = 0; i < words.length && lines.length < need; i++) {
      var w = words[i], test = cur ? cur + " " + w : w
      if (test.length <= cap && width(test) <= max) { cur = test; continue }
      if (cur) lines.push(cur)
      while (lines.length < need && w.length > 1 && (w.length > cap || width(w) > max)) {
        var lo = 1, hi = Math.min(w.length - 1, cap)
        while (lo < hi) { var mid = Math.ceil((lo + hi) / 2); if (width(w.slice(0, mid)) <= max) lo = mid; else hi = mid - 1 }
        var cut = lo
        while (cut > lo / 2 && !/[\/\-_.?&=]/.test(w[cut - 1])) cut--
        if (cut <= lo / 2) cut = lo
        if (/[\uD800-\uDBFF]/.test(w[cut - 1])) cut += cut > 1 ? -1 : 1 // keep an emoji whole
        lines.push(w.slice(0, cut)); w = w.slice(cut)
      }
      cur = w
    }
    if (lines.length < need) lines.push(cur)
    at = stop + 1
  }
  return lines
}

function create(measure) {
  var e = {
    root: null, nextId: 1, mode: "nested",
    vw: 0, vh: 0, top: 8, bottom: 8,
    s: 1, tx: 0, ty: 0, fitS: 1, minS: 0.1, maxS: 100,
    active: null, fly: null, pendingZ: 0, anchor: { x: 0, y: 0 }
  }

  e.availH = function() { return Math.max(120, e.vh - e.top - e.bottom) }

  // ---- saving ----
  // What is in the middle and how close, in terms that hold at any window size.
  function camera() {
    return { x: (e.vw / 2 - e.tx) / e.s, y: (e.top + e.availH() / 2 - e.ty) / e.s, zoom: e.s / e.fitS }
  }
  function strip(n) {
    var o = { id: n.id, title: n.title }
    var keys = ["color", "note", "files", "due", "priority", "status", "progress", "est", "doneAt", "deletedAt", "held"]
    for (var i = 0; i < keys.length; i++) {
      var k = keys[i]
      if (n[k] && !(k === "color" && n.parent && n.parent.parent)) o[k] = n[k]
    }
    if (n.kids) o.children = n.kids.map(strip)
    return o
  }
  e.serialize = function() {
    var out = { v: 1, nextId: e.nextId, mode: e.mode, tree: strip(e.root) }
    if (e.savedCamera) out.camera = e.savedCamera
    else if (e.vw > 0) out.camera = camera()
    return JSON.stringify(out, null, 2) + "\n"
  }
  // Whether `text`, from serialize(), is within the limits that restore() and Store.qml hold to.
  e.fits = function(text) {
    var count = 0
    function within(n, depth) {
      if (depth > MAX_DEPTH || ++count > MAX_NODES) return false
      return (n.kids || []).every(function(k) { return within(k, depth + 1) })
    }
    return within(e.root, 0) && text.length <= MAX_BYTES && (text.length * 3 <= MAX_BYTES || byteLength(text) <= MAX_BYTES)
  }
  // Throws when the text is not a map, so a damaged file is never mistaken for an empty one.
  e.restore = function(text) {
    var d = JSON.parse(text)
    if (!d || d.v !== 1 || !d.tree || !Array.isArray(d.tree.children)) throw new Error("not a map")
    var counter = { count: 0, ids: {} }, tree = cleanNode(d.tree, 0, counter), top = 0
    for (var id in counter.ids) top = Math.max(top, +id)
    e.root = tree
    e.nextId = Math.max(top + 1, typeof d.nextId === "number" && d.nextId > 0 && d.nextId < 1e12 ? Math.floor(d.nextId) : 1)
    e.mode = d.mode === "tree" ? "tree" : "nested"
    e.active = null; e.fly = null; e.pendingZ = 0
    var c = d.camera
    e.savedCamera = c && isFinite(c.x) && isFinite(c.y) && isFinite(c.zoom) && c.zoom > 0 && c.x !== null && c.y !== null ? c : null
    e.rebuild()
  }
  e.reset = function(title, note, rootTitle) {
    e.root = { title: rootTitle, kids: [{ title: title, color: "--c1", priority: "normal", note: note }] }
    e.nextId = 1; e.active = null; e.fly = null; e.pendingZ = 0; e.savedCamera = null
    e.rebuild()
  }

  // ---- structure ----
  function prep(n, parent, color, depth, at) {
    n.parent = parent; n.depth = depth
    if (!n.id) n.id = e.nextId++
    if (depth === 1 && !n.color) n.color = COLORS[at % 4]
    if (depth !== 1) n.color = color
    var kids = n.kids || []
    for (var i = 0; i < kids.length; i++) prep(kids[i], n, n.color, depth + 1, i)
    var shown = kids.filter(function(k) { return !filed(k) })
    if (shown.length || !parent) n.children = shown; else delete n.children
  }
  // How far along each container is. One that holds others is the average of them, finished
  // ones included; any other has the figure set on its own slider.
  function stats(n) {
    var parts = (n.kids || []).filter(function(k) { return !k.deletedAt }), sum = 0
    for (var i = 0; i < parts.length; i++) sum += stats(parts[i])
    var v = n.status === "done" ? 100 : parts.length ? sum / parts.length : n.progress || 0
    n.auto = parts.length > 0
    // Never rounded up to 100 while something is left.
    n.pct = v < 100 ? Math.min(99, Math.round(v)) : 100
    return v
  }
  e.stats = function() { stats(e.root) }
  e.measureNode = function(n) { n.tw = Math.max(0.3, measure(n.title)) }
  e.measureAll = function() {
    (function walk(n) { e.measureNode(n); (n.children || []).forEach(walk) })(e.root)
  }

  function layout(n, x, y, w, h) {
    n.rect = { x: x, y: y, w: w, h: h }
    if (!n.children || !n.children.length) return
    var root = !n.parent
    var px = w * (root ? 0.02 : 0.05), top = h * (root ? 0.03 : 0.17), bot = h * (root ? 0.07 : 0.1)
    var ax = x + px, ay = y + top, aw = w - 2 * px, ah = h - top - bot, k = n.children.length
    var cols = 1, best = -1
    for (var c = 1; c <= k; c++) {
      var score = Math.min(aw / c, (ah / Math.ceil(k / c)) * 1.5)
      if (score > best) { best = score; cols = c }
    }
    var rows = Math.ceil(k / cols), cw = aw / cols, ch = ah / rows, gap = Math.min(cw, ch) * 0.09
    for (var i = 0; i < k; i++) {
      var r = Math.floor(i / cols), inRow = r === rows - 1 ? k - r * cols : cols
      var off = (cols - inRow) * cw / 2, ci = i - r * cols
      layout(n.children[i], ax + off + ci * cw + gap / 2, ay + r * ch + gap / 2, cw - gap, ch - gap)
    }
  }
  // Branch view: each level sits right of its parent, drawn smaller, with room for every branch.
  function ext(n) {
    if (!n.children) { n.kidsH = 0; n.ext = 1; return 1 }
    var k = (n.children.length - 1) * SHR * GY
    for (var i = 0; i < n.children.length; i++) k += SHR * ext(n.children[i])
    n.kidsH = k; n.ext = Math.max(1, k)
    return n.ext
  }
  function place(n, x, yc, w, h) {
    n.rect = { x: x, y: yc - h / 2, w: w, h: h }
    if (!n.children) return
    var y = yc - n.kidsH * h / 2
    for (var i = 0; i < n.children.length; i++) {
      var c = n.children[i], slot = SHR * c.ext * h
      place(c, x + w + w * GX, y + slot / 2, w * SHR, h * SHR)
      y += slot + SHR * GY * h
    }
  }
  function layoutTree() {
    var W = 300, H = 200, y = 0, x0 = 0, y0 = 1e9, x1 = W, y1 = -1e9
    e.root.children.forEach(function(c) { var h = ext(c) * H; place(c, 0, y + h / 2, W, H); y += h + H * 0.3 })
    ;(function grow(n) {
      if (n.parent) { var r = n.rect; x0 = Math.min(x0, r.x); y0 = Math.min(y0, r.y); x1 = Math.max(x1, r.x + r.w); y1 = Math.max(y1, r.y + r.h) }
      (n.children || []).forEach(grow)
    })(e.root)
    if (!e.root.children.length) { y0 = 0; y1 = H }
    e.root.rect = { x: x0 - 40, y: y0 - 40, w: x1 - x0 + 80, h: y1 - y0 + 150 }
  }
  e.rebuild = function() {
    prep(e.root, null, "--c1", 0)
    if (e.mode === "tree") layoutTree(); else layout(e.root, 0, 0, WORLD_W, WORLD_H)
    e.measureAll(); stats(e.root)
    if (e.vw > 0) e.setLimits()
  }

  e.addInside = function(parent) {
    var n = { title: "", priority: "normal" }
    if (!parent.kids) parent.kids = []
    parent.kids.push(n); e.rebuild()
    return n
  }
  e.insertBefore = function(c) {
    var p = c.parent, m = { title: "", priority: "normal", kids: [c] }
    if (p === e.root && c.color) m.color = c.color
    p.kids[p.kids.indexOf(c)] = m; e.rebuild()
    return m
  }
  function trim(p) { if (p.parent && !p.kids.length) delete p.kids }
  // Takes one container off the canvas. Whatever it held moves up into its place, in order.
  // It stays in the file so it can be put back, unless there was nothing in it to keep.
  e.remove = function(n, now) {
    var p = n.parent, i = p.kids.indexOf(n), up = n.kids || []
    var keep = n.title.trim() || (n.note || "").trim() || (n.files || []).length
    p.kids = p.kids.slice(0, i).concat(keep ? [n] : [], up, p.kids.slice(i + 1))
    if (keep) { n.deletedAt = (now || new Date()).toISOString(); n.held = up.map(function(k) { return k.id }); delete n.kids }
    trim(p)
    if (e.active === n) e.active = null
    e.rebuild()
    return p
  }
  // Files a container as finished, with everything in it.
  e.finish = function(n, now) {
    n.status = "done"; n.doneAt = (now || new Date()).toISOString()
    e.rebuild()
    return n.parent
  }
  // Puts a finished or deleted container back where it was.
  e.putBack = function(n) {
    if (n.deletedAt) {
      var p = n.parent, held = n.held || []
      var mine = p.kids.filter(function(k) { return k !== n && held.indexOf(k.id) >= 0 })
      if (mine.length) {
        p.kids = p.kids.filter(function(k) { return mine.indexOf(k) < 0 })
        n.kids = mine
      }
      delete n.deletedAt; delete n.held
    }
    delete n.status; delete n.doneAt
    e.rebuild()
    return n
  }
  e.canMove = function(n, to) {
    if (!to || to === n.parent) return false
    for (var p = to; p; p = p.parent) if (p === n) return false
    return true
  }
  // Moves a container, with everything in it, into another one.
  e.move = function(n, to) {
    if (!e.canMove(n, to)) return false
    var p = n.parent
    p.kids.splice(p.kids.indexOf(n), 1); trim(p)
    if (!to.kids) to.kids = []
    to.kids.push(n); e.rebuild()
    return true
  }
  // In steps of 5, since it is only ever an estimate.
  e.setProgress = function(n, value) {
    var v = clamp(Math.round(value / 5) * 5, 0, 100)
    if ((n.progress || 0) === v) return false
    if (v) n.progress = v; else delete n.progress
    return true
  }
  // Finished and deleted containers, newest first. What is inside a finished one goes with it.
  e.filed = function() {
    var done = [], deleted = []
    ;(function walk(n) { (n.kids || []).forEach(function(k) { if (k.deletedAt) deleted.push(k); else if (k.status === "done") done.push(k); else walk(k) }) })(e.root)
    function newest(key) { return function(a, b) { var x = a[key] || "", y = b[key] || ""; return x < y ? 1 : x > y ? -1 : 0 } }
    return { done: done.sort(newest("doneAt")), deleted: deleted.sort(newest("deletedAt")) }
  }
  // Containers on the canvas with every word in the name or the note, names first.
  e.search = function(text, max) {
    var words = text.toLowerCase().split(/\s+/).filter(function(w) { return w }), names = [], notes = []
    if (!words.length) return []
    function all(t) { return words.every(function(w) { return t.indexOf(w) >= 0 }) }
    ;(function walk(n) {
      (n.children || []).forEach(function(c) {
        var name = c.title.toLowerCase()
        if (all(name)) names.push(c); else if (c.note && all(name + "\n" + c.note.toLowerCase())) notes.push(c)
        walk(c)
      })
    })(e.root)
    return names.concat(notes).slice(0, max)
  }
  e.setMode = function(mode) {
    var keep = e.active && e.active.parent ? e.active : e.root
    e.mode = mode; e.fly = null; e.pendingZ = 0
    e.rebuild(); e.jump(e.fitOf(keep))
  }

  // ---- camera: screen = world * s + t ----
  e.fitOf = function(n) {
    var r = n.rect, margin = n.parent ? 0.88 : 0.96, h = e.availH()
    if (e.mode === "tree" && n.parent) {
      // Frame the container together with its next level of branches.
      var x1 = r.x + r.w * (n.children ? 1 : 1.25), y0 = r.y, y1 = r.y + r.h
      ;(n.children || []).forEach(function(c) { x1 = Math.max(x1, c.rect.x + c.rect.w); y0 = Math.min(y0, c.rect.y); y1 = Math.max(y1, c.rect.y + c.rect.h) })
      r = { x: r.x, y: y0, w: x1 - r.x, h: y1 - y0 }; margin = n.children ? 0.84 : 0.6
    }
    var sc = Math.min(e.vw / r.w, h / r.h) * margin
    // With many branches the container itself must stay big enough for them to open.
    if (e.mode === "tree" && n.parent) sc = Math.max(sc, 0.36 * Math.sqrt(e.vw * h / (n.rect.w * n.rect.h)))
    return { s: sc, tx: e.vw / 2 - (r.x + r.w / 2) * sc, ty: e.top + h / 2 - (r.y + r.h / 2) * sc }
  }
  // There is always room to zoom past the smallest container, however deep it is.
  e.setLimits = function() {
    var smallest = Infinity
    ;(function walk(n) { smallest = Math.min(smallest, n.rect.w); (n.children || []).forEach(walk) })(e.root)
    e.fitS = e.fitOf(e.root).s; e.minS = e.fitS * 0.55
    e.maxS = Math.max(e.fitS * 800, e.vw / smallest * 8)
  }
  e.jump = function(t) { e.s = t.s; e.tx = t.tx; e.ty = t.ty; e.fly = null; e.pendingZ = 0 }
  e.resize = function(w, h) {
    if (w < 2 || h < 2) return
    if (w === e.vw && h === e.vh && !e.savedCamera) return
    if (e.vw > 0 && !e.savedCamera) e.savedCamera = camera()
    e.fly = null
    e.vw = w; e.vh = h; e.setLimits(); e.applyCamera()
  }
  e.applyCamera = function() {
    var c = e.savedCamera; e.savedCamera = null
    if (!c) { e.jump(e.fitOf(e.root)); return }
    var s = clamp(c.zoom * e.fitS, e.minS, e.maxS)
    e.jump({ s: s, tx: e.vw / 2 - c.x * s, ty: e.top + e.availH() / 2 - c.y * s })
  }
  e.zoomAt = function(px, py, f) {
    var ns = clamp(e.s * f, e.minS, e.maxS); f = ns / e.s
    e.tx = px - (px - e.tx) * f; e.ty = py - (py - e.ty) * f; e.s = ns
  }
  e.flyTo = function(target, now, animate) {
    e.pendingZ = 0
    if (!animate) { e.jump(target); return }
    e.fly = { a: { s: e.s, tx: e.tx, ty: e.ty }, b: target, t0: now, dur: Math.min(1100, 420 + 190 * Math.abs(Math.log(target.s / e.s))) }
  }
  // Move a share `f` of the way from a to b, zooming about the one screen
  // point both views share, so it reads as a single push in or pull back.
  function between(a, b, f) {
    if (Math.abs(b.s - a.s) / a.s < 0.02) {
      e.s = lerp(a.s, b.s, f); e.tx = lerp(a.tx, b.tx, f); e.ty = lerp(a.ty, b.ty, f)
      return
    }
    var qx = (a.tx * b.s - b.tx * a.s) / (b.s - a.s), qy = (a.ty * b.s - b.ty * a.s) / (b.s - a.s)
    e.s = a.s * Math.pow(b.s / a.s, f)
    e.tx = qx - (qx - a.tx) * e.s / a.s; e.ty = qy - (qy - a.ty) * e.s / a.s
  }
  function stepFly(now) {
    var fly = e.fly, u = clamp((now - fly.t0) / fly.dur, 0, 1)
    between(fly.a, fly.b, u < 0.5 ? 4 * u * u * u : 1 - Math.pow(-2 * u + 2, 3) / 2)
    if (u >= 1) e.jump(fly.b)
  }
  // Scrolling in heads for the container under the pointer until it is framed;
  // scrolling out heads for the one around it.
  function steer(st) {
    var a = e.nodeAt(e.anchor.x, e.anchor.y)
    if (st < 0) { a = a || e.root; while (a.parent && e.fitOf(a).s >= e.s * 0.98) a = a.parent }
    var T = a ? e.fitOf(a) : null, rem = T ? Math.log(T.s / e.s) : 0
    if (!T || (st > 0 ? rem <= 0.02 : rem >= -0.02)) { e.zoomAt(e.anchor.x, e.anchor.y, Math.exp(st)); return }
    between({ s: e.s, tx: e.tx, ty: e.ty }, T, Math.min(1, st / rem))
  }
  e.wheel = function(x, y, amount) {
    e.fly = null
    e.pendingZ = clamp(e.pendingZ + amount, -2.5, 2.5)
    e.anchor = { x: x, y: y }
  }
  e.moving = function() { return !!e.fly || Math.abs(e.pendingZ) > 0.0008 }
  // One frame. `dt` in ms keeps wheel zoom the same speed on any refresh rate.
  e.step = function(now, dt, animate) {
    if (e.fly) stepFly(now)
    if (Math.abs(e.pendingZ) > 0.0008) {
      var st = animate ? e.pendingZ * (1 - Math.pow(0.8, clamp(dt, 1, 100) / 16.67)) : e.pendingZ
      steer(st); e.pendingZ -= st
    } else e.pendingZ = 0
  }

  // ---- where things are on screen ----
  e.ratio = function(sw, sh) { return Math.max(sw / e.vw, sh / e.availH()) }
  // Branch view frames a container at 0.6 of the window, so it has to be fully open by then.
  e.openness = function(sw, sh) { return e.mode === "tree" ? smooth(e.ratio(sw, sh), 0.4, 0.56) : smooth(e.ratio(sw, sh), 0.5, 0.8) }
  function size(r) { return Math.sqrt((r.w * e.s / e.vw) * (r.h * e.s / e.availH())) }
  function focusOf(n, a, b) {
    var r = n.rect, cx = (r.x + r.w / 2) * e.s + e.tx, cy = (r.y + r.h / 2) * e.s + e.ty
    var d = Math.max(Math.abs(cx - e.vw / 2) / e.vw, Math.abs(cy - (e.vh + e.top - e.bottom) / 2) / e.vh)
    return smooth(size(r), a, b) * (1 - smooth(d, 0.35, 0.6))
  }
  // Branches show once their container is big and near the middle, or once you are on one of them.
  e.computeOpen = function(n) {
    if (!n.children) { n.ko = 0; return 0 }
    var o = n.parent ? focusOf(n, 0.18, 0.26) : 1
    for (var i = 0; i < n.children.length; i++) o = Math.max(o, e.computeOpen(n.children[i]), focusOf(n.children[i], 0.09, 0.12))
    n.ko = o
    return o
  }
  function pick(n, wx, wy) {
    var r = n.rect, i, hit, inside = wx >= r.x && wx <= r.x + r.w && wy >= r.y && wy <= r.y + r.h
    var open = !n.parent || (e.mode === "tree" ? n.ko > 0.5 : e.openness(r.w * e.s, r.h * e.s) > 0.5)
    if (e.mode !== "tree" && !inside) return null
    if (n.children && open) for (i = 0; i < n.children.length; i++) { hit = pick(n.children[i], wx, wy); if (hit) return hit }
    return n.parent && inside ? n : null
  }
  e.nodeAt = function(x, y) { return pick(e.root, (x - e.tx) / e.s, (y - e.ty) / e.s) }
  e.focusPath = function() {
    var my = (e.vh + e.top - e.bottom) / 2, n, path
    if (e.mode === "tree") {
      var best = null, bd = 1e9
      ;(function walk(m) {
        if (m.parent) {
          var r = m.rect, dx = (r.x + r.w / 2) * e.s + e.tx - e.vw / 2, dy = (r.y + r.h / 2) * e.s + e.ty - my, d = Math.sqrt(dx * dx + dy * dy)
          if (size(r) >= 0.2 && d < bd && d < Math.max(e.vw, e.vh) * 0.5) { bd = d; best = m }
        }
        if (m.children && (!m.parent || m.ko > 0.5)) m.children.forEach(walk)
      })(e.root)
      path = []
      for (n = best; n; n = n.parent) path.unshift(n)
      return path.length ? path : [e.root]
    }
    var cx = (e.vw / 2 - e.tx) / e.s, cy = (my - e.ty) / e.s
    path = [e.root]; n = e.root
    while (n && n.children) {
      var next = null
      for (var i = 0; i < n.children.length && !next; i++) {
        var c = n.children[i], q = c.rect
        if (cx >= q.x && cx <= q.x + q.w && cy >= q.y && cy <= q.y + q.h && e.ratio(q.w * e.s, q.h * e.s) > 0.6) next = c
      }
      if (next) path.push(next)
      n = next
    }
    return path
  }
  e.pathOf = function(n) {
    var a = []
    for (var p = n.parent; p && p.parent; p = p.parent) a.unshift(p.title)
    return a.join(" \u203A ")
  }

  e.byId = function(id) {
    var found = null
    ;(function walk(n) { if (n.id === id) found = n; (n.kids || []).forEach(walk) })(e.root)
    return found
  }

  // ---- today ----
  function everyone(n, out) {
    if (n.parent) out.push(n)
    ;(n.children || []).forEach(function(c) { everyone(c, out) })
    return out
  }
  // What to do today, laid end to end from the next quarter hour, up to six hours.
  e.today = function(now) {
    var t = iso(now), pr = { high: 0, normal: 1, low: 2 }
    // Overdue, then due today, then high priority with no date. A later date waits for its day.
    function rank(n) { return n.due ? (n.due < t ? 0 : n.due === t ? 1 : 9) : n.priority === "high" ? 2 : 9 }
    var all = everyone(e.root, []).filter(function(n) { return rank(n) < 9 })
    all.sort(function(a, b) {
      var x = a.due || "9", y = b.due || "9"
      return rank(a) - rank(b) || (x < y ? -1 : x > y ? 1 : 0) || pr[a.priority || "normal"] - pr[b.priority || "normal"]
    })
    var clock = new Date(now); clock.setSeconds(0, 0); clock.setMinutes(Math.ceil(clock.getMinutes() / 15) * 15)
    var used = 0, items = []
    for (var i = 0; i < all.length; i++) {
      var mins = all[i].est || 30
      if (used + mins > 360 && items.length) break
      var start = new Date(clock); clock = new Date(clock.getTime() + mins * 6e4); used += mins
      items.push({ node: all[i], start: start, end: clock })
    }
    return {
      items: items, left: all.length - items.length,
      overdue: all.filter(function(n) { return rank(n) === 0 }).length,
      due: all.filter(function(n) { return rank(n) === 1 }).length
    }
  }
  return e
}

if (typeof module !== "undefined") module.exports = { create: create, iso: iso, dayDiff: dayDiff, fromIso: fromIso, MAX_NOTE: MAX_NOTE, MAX_BYTES: MAX_BYTES, MAX_DEPTH: MAX_DEPTH, MAX_NODES: MAX_NODES, TOO_LARGE: TOO_LARGE, byteLength: byteLength, wrapText: wrapText }
