// node tests/engine.test.cjs
const assert = require("assert"), E = require("../lib/Engine.js")
const make = () => { const e = E.create(t => t.length * 0.6); e.reset("Welcome", "note", "Everything"); e.resize(1300, 540); return e }
const near = (a, b, m) => assert(Math.abs(a - b) < 1e-6 * Math.max(1, Math.abs(b)), `${m}: ${a} vs ${b}`)

{ // round trip keeps everything, including the camera
  const e = make(), a = e.addInside(e.root); a.title = "Work <img src=x>"; a.due = "2026-12-28"; a.priority = "high"
  const b = e.addInside(a); b.title = "Call"; b.note = "line 1\nline 2"; b.progress = 40
  e.jump(e.fitOf(b)); const text = e.serialize(), f = make(); f.restore(text); f.applyCamera()
  assert.equal(f.serialize().length, text.length); near(f.s, e.s, "s"); near(f.tx, e.tx, "tx"); near(f.ty, e.ty, "ty")
  assert.equal(f.focusPath().map(n => n.title).join(">"), "Everything>Work <img src=x>>Call")
}
{ // the web app's own save (no camera) loads; new ids never clash
  const e = make(); e.restore(JSON.stringify({ v: 1, nextId: 2, mode: "tree", tree: { id: 1, title: "Everything", children: [{ id: 9, title: "A", color: "--c3" }] } }))
  assert.equal(e.mode, "tree"); assert.equal(e.addInside(e.root).id, 10); assert.equal(e.root.children[0].color, "--c3")
}
{ // damaged files are refused, not read as empty; odd fields are dropped
  for (const bad of ["", "{", "null", "{}", '{"v":1,"tree":{}}', "[]"]) { const e = make(); assert.throws(() => e.restore(bad)); assert.equal(e.root.children.length, 1) }
  let deep = { title: "x" }; for (let i = 0; i < 1100; i++) deep = { title: "x", children: [deep] }
  assert.throws(() => make().restore(JSON.stringify({ v: 1, tree: deep })))
  const e = make(); e.restore(JSON.stringify({ v: 1, tree: { title: "r", children: [{ id: 3, title: 5, due: "soon", color: "red", status: "?" }, null, { id: 3, title: "dup" }] }, camera: { x: null, y: 0, zoom: 1 } }))
  const [n, d] = e.root.children; assert.equal(n.title, ""); assert(!n.due && !n.status); assert.notEqual(n.id, d.id); assert.equal(e.savedCamera, null)
}
{ // the limits: nothing past them opens, and nothing past them counts as fit to save
  const wide = n => JSON.stringify({ v: 1, tree: { title: "r", children: Array.from({ length: n }, () => ({ title: "x" })) } })
  const e = make(); assert(e.fits(e.serialize()))
  e.restore(wide(50000)); assert(e.fits(e.serialize()))
  e.restore(wide(E.MAX_NODES - 1)); assert(e.fits("")); e.addInside(e.root); assert(!e.fits(""))
  assert.throws(() => make().restore(wide(E.MAX_NODES)), { message: E.TOO_LARGE })
  const deep = n => { let t = { title: "x" }; for (let i = 1; i < n; i++) t = { title: "x", children: [t] }; return JSON.stringify({ v: 1, tree: { title: "r", children: [t] } }) }
  const d = make(); d.restore(deep(E.MAX_DEPTH)); assert(d.fits(d.serialize())); let n = d.root; while (n.children) n = n.children[0]
  d.addInside(n); assert(!d.fits(d.serialize())); assert.throws(() => make().restore(deep(E.MAX_DEPTH + 1)), { message: E.TOO_LARGE })
  for (const t of ["", "plain", "h\u00e9llo", "\u20ac", "\ud83d\ude00 ok"]) assert.equal(E.byteLength(t), Buffer.byteLength(t))
  const f = make(), c = f.root.children[0]; for (let i = 0; i < 3; i++) f.addInside(c).note = "\u20ac".repeat(E.MAX_NOTE)
  assert(f.serialize().length < E.MAX_BYTES); assert(!f.fits(f.serialize()))
}
{ // insert and remove
  const e = make(), c = e.root.children[0], m = e.insertBefore(c)
  assert.equal(c.parent, m); assert.equal(m.parent, e.root); assert.equal(e.remove(c), m); assert(!m.children); e.remove(m); assert.equal(e.root.children.length, 0)
  e.setMode("tree"); e.setMode("nested"); assert(isFinite(e.s) && isFinite(e.tx))
}
{ // deleting a container keeps everything after it, in place and in order
  const e = make(), a = e.root.children[0], [x, y, z] = ["x", "y", "z"].map(t => Object.assign(e.addInside(a), { title: t }))
  const deep = Object.assign(e.addInside(y), { title: "deep", note: "kept" }), before = e.serialize().replace(/"nextId": \d+/, "")
  e.remove(e.insertBefore(y)); assert.equal(e.serialize().replace(/"nextId": \d+/, ""), before) // a mistaken + is fully undone
  const y2 = Object.assign(e.addInside(y), { title: "deep2" }); assert.equal(e.remove(y), a)
  assert.deepEqual(a.children, [x, deep, y2, z]); assert.equal(deep.parent, a); assert.equal(deep.depth, 2); assert.equal(deep.note, "kept")
  e.remove(a); assert.deepEqual(e.root.children, [x, deep, y2, z]); assert(e.root.children.every(n => n.parent === e.root && n.color === "--c1"))
  const f = make(); f.restore(e.serialize()); assert.equal(f.root.children.length, 4)
}
for (const mode of ["nested", "tree"]) { // wheel zoom goes in to the container under the pointer and back out
  const e = make(); for (let i = 0; i < 5; i++) e.addInside(e.root).title = "n" + i
  e.setMode(mode); e.jump(e.fitOf(e.root)); e.computeOpen(e.root)
  const r = e.root.children[2].rect, x = (r.x + r.w / 2) * e.s + e.tx, y = (r.y + r.h / 2) * e.s + e.ty, s0 = e.s
  for (let i = 0; i < 12; i++) { e.wheel(x, y, 0.2); for (let k = 0; k < 40; k++) { e.computeOpen(e.root); e.step(0, 16, true) } if (e.focusPath().length > 1) break }
  assert.equal(e.focusPath().pop(), e.root.children[2], mode); assert(e.s > s0)
  for (let i = 0; i < 20; i++) { e.wheel(x, y, -0.4); for (let k = 0; k < 40; k++) { e.computeOpen(e.root); e.step(0, 16, true) } }
  assert.equal(e.focusPath().length, 1, mode)
}
{ // the view survives the window settling through other sizes
  const e = make(), c = e.root.children[0]; e.jump(e.fitOf(c)); e.zoomAt(200, 100, 1.7); const f = make(); f.restore(e.serialize())
  for (const [w, h] of [[1300, 60], [1300, 300], [900, 700], [1300, 540]]) f.resize(w, h)
  near(f.s, e.s, "s"); near(f.tx, e.tx, "tx"); near(f.ty, e.ty, "ty")
}
{ // room to spare: whatever can be made can be reached, saved and opened again
  for (const mode of ["nested", "tree"]) {
    const e = make(); let n = e.root.children[0]
    for (let i = 0; i < 25; i++) { for (let k = 0; k < 3; k++) e.addInside(n); n = n.children[0] }
    e.setMode(mode); const fit = e.fitOf(n); assert(fit.s < e.maxS, mode)
    e.jump(fit); e.zoomAt(650, 270, 1.5); near(e.s, fit.s * 1.5, "no snapping back"); const f = make(); f.restore(e.serialize()); f.applyCamera(); near(f.s, e.s, "deep view")
  }
  const e = make(); let n = e.root.children[0]; for (let i = 0; i < 200; i++) n = e.addInside(n)
  n.note = "x".repeat(300000); const f = make(); f.restore(e.serialize()); assert.equal(f.serialize(), e.serialize())
  const big = { v: 1, tree: { title: "r", children: Array.from({ length: 500 }, () => ({ title: "p", children: Array.from({ length: 99 }, () => ({ title: "t" })) })) } }
  make().restore(JSON.stringify(big))
}
{ // fly lands exactly
  const e = make(), t = e.fitOf(e.root.children[0]); e.flyTo(t, 0, true); e.step(200, 16, true); assert(e.moving()); e.step(5000, 16, true); assert(!e.moving()); assert.equal(e.s, t.s)
}
{ // today: order, six hour cap, counts
  const e = make(), now = new Date(2026, 11, 28, 9, 7); e.remove(e.root.children[0])
  const add = o => Object.assign(e.addInside(e.root), o)
  add({ title: "later", due: "2027-01-05" }); add({ title: "high", priority: "high" }); add({ title: "today", due: "2026-12-28" }); add({ title: "late", due: "2026-12-01" }); add({ title: "done", due: "2026-12-01", status: "done" }); add({ title: "plain" })
  let t = e.today(now); assert.equal(t.items.map(i => i.node.title).join(), "late,today,high"); assert.equal(t.items[0].start.getMinutes(), 15); assert.equal(t.overdue, 1); assert.equal(t.due, 1)
  for (let i = 0; i < 20; i++) add({ due: "2026-12-28" }); t = e.today(now); assert.equal(t.items.length, 12); assert.equal(t.left, 11)
  const h = e.root.children[1]; h.due = "2026-12-29"; e.root.children.slice().forEach(n => { if (n !== h) e.finish(n) }); assert(!e.today(now).items.some(i => i.node === h)); assert(e.today(new Date(2026, 11, 29, 9)).items.some(i => i.node === h)) // moved to tomorrow: gone today, back tomorrow
}
{ // notes wrap, and long paths and links break instead of running out of the container
  const w = t => t.length, path = "`~/Claude/Cowork/Clients/content/video-scripts/company-values-exercise-script.md`"
  const l = E.wrapText("The script is at\n" + path, 30, 99, w)
  assert(l.every(x => x.length <= 30)); assert.equal(l.slice(1).join(""), path); assert(l[1].endsWith("/"))
  assert.deepEqual(E.wrapText("one two three\n\nfour", 8, 99, w), ["one two", "three", "", "four"])
  assert.deepEqual(E.wrapText("one two three\n\nfour", 8, 2, w), ["one two", "three"])
  assert.equal(E.wrapText("x".repeat(100), 30, 99, w).length, 4); assert.equal(E.wrapText("abc", 0.5, 99, w).join(""), "abc")
  assert.equal(E.wrapText("x".repeat(1000000), 30, 20, w).length, 20)
  assert(E.wrapText("😀".repeat(20), 7, 99, w).every(x => x.length % 2 === 0))
}
{ // progress: a slider on what holds nothing, the average on what does, finished ones included
  const e = make(), p = e.root.children[0], a = e.addInside(p), b = e.addInside(p)
  assert(p.auto && !a.auto); assert(e.setProgress(a, 52)); assert(!e.setProgress(a, 50)); e.stats(); assert.equal(a.pct, 50); assert.equal(p.pct, 25)
  e.setProgress(a, 100); e.setProgress(b, 98); e.stats(); assert.equal(p.pct, 100); b.progress = 99.4; e.stats(); assert.equal(p.pct, 99)
  e.setProgress(a, -20); assert.equal(a.progress, undefined); e.setProgress(b, 0); e.finish(b); assert.equal(p.pct, 50); assert.equal(p.children.length, 1)
}
{ // finished leaves the canvas with all it holds, survives a save, and comes back to the same place
  const e = make(), p = e.root.children[0], [a, b, c] = ["a", "b", "c"].map(t => { const n = e.addInside(p); n.title = t; return n })
  const inner = e.addInside(b); inner.title = "inner"; inner.progress = 30
  e.finish(a, new Date(1e12)); e.finish(b, new Date(2e12)); assert.equal(p.children.map(n => n.title).join(), "c")
  assert.equal(e.search("inner", 9).length, 0); assert.equal(e.today(new Date()).items.length, 0)
  const f = make(); f.restore(e.serialize()); assert.equal(f.filed().done.map(n => n.title).join(), "b,a")
  f.filed().done.forEach(n => f.putBack(n)); const q = f.root.children[0]
  assert.equal(q.children.map(n => n.title).join(), "a,b,c"); assert.equal(q.children[1].children[0].progress, 30); assert.equal(f.filed().done.length, 0)
  e.finish(c); assert(!p.children && p.auto && p.pct === 100); e.addInside(p); assert.equal(p.children.length, 1)
}
{ // an older map's done tasks show up as finished; odd new fields are dropped
  const e = make(); e.restore(JSON.stringify({ v: 1, tree: { title: "r", children: [{ title: "old", status: "done" }, { title: "x", status: "doing", progress: "5", doneAt: 4, held: "no" }, { title: "y", progress: 900 }] } }))
  assert.equal(e.filed().done[0].title, "old"); const [x, y] = e.root.children; assert(!x.progress && !x.doneAt && !x.held && !x.status); assert.equal(y.progress, 100)
}
{ // deleted: what it held moves up, and all of it goes back together
  const e = make(), p = e.root.children[0], a = e.addInside(p); a.title = "a"; const z = e.addInside(p); z.title = "z"
  const k = [e.addInside(a), e.addInside(a)]; k[0].title = "k0"; k[1].title = "k1"
  assert.equal(e.remove(a), p); assert.equal(p.children.map(n => n.title).join(), "k0,k1,z")
  const f = make(); f.restore(e.serialize()); const d = f.filed().deleted[0], q = f.root.children[0]; assert.equal(d.title, "a")
  f.putBack(d); assert.equal(q.children.map(n => n.title).join(), "a,z"); assert.equal(d.children.map(n => n.title).join(), "k0,k1")
  e.remove(e.addInside(p)); assert.equal(e.filed().deleted.length, 1) // nothing in it, nothing kept
  e.stats(); assert.equal(p.pct, 0)
}
{ // move: into anything but itself, its own contents or where it already is
  const e = make(), p = e.root.children[0], a = e.addInside(p), b = e.addInside(a), top = e.addInside(e.root)
  assert(!e.move(p, b) && !e.move(p, p) && !e.move(a, p) && !e.canMove(a, null))
  assert(e.move(a, top)); assert(!p.children && !p.kids); assert.equal(a.parent, top); assert.equal(b.color, top.color)
  assert(e.move(b, e.root)); assert.equal(b.depth, 1); assert(!a.children); e.setMode("tree"); assert(isFinite(e.s))
}
{ // branch view: diving into a container opens its branches, however many there are
  const e = make(), p = e.root.children[0]; for (let i = 0; i < 20; i++) e.addInside(p); e.setMode("tree")
  e.jump(e.fitOf(p)); e.computeOpen(e.root); assert(p.ko > 0.9); assert.equal(e.byId(p.id), p); assert.equal(e.byId(-1), null)
}
{ // search: every word, names before notes
  const e = make(), a = e.addInside(e.root), b = e.addInside(a); a.title = "Red Boat"; a.note = "x"; b.title = "Car"; b.note = "a red\nboat trip"
  assert.equal(e.search("boat RED", 9).map(n => n.title).join(), "Red Boat,Car"); assert.equal(e.search("  ", 9).length, 0); assert.equal(e.search("boat", 1).length, 1)
}
{ // today lists a dated container even when it holds others
  const e = make(), p = e.root.children[0], now = new Date(2026, 11, 30, 9); e.addInside(p); p.due = "2026-12-30"
  const t = e.today(now); assert.equal(t.due, 1); assert.equal(t.items[0].node, p)
}
assert.equal(E.dayDiff("2026-03-09", new Date(2026, 2, 8, 23)), 1) // across a clock change
console.log("engine ok")
