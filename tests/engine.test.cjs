// node tests/engine.test.cjs
const assert = require("assert"), E = require("../lib/Engine.js")
const make = () => { const e = E.create(t => t.length * 0.6); e.reset("Welcome", "note", "Everything"); e.resize(1300, 540); return e }
const near = (a, b, m) => assert(Math.abs(a - b) < 1e-6 * Math.max(1, Math.abs(b)), `${m}: ${a} vs ${b}`)

{ // round trip keeps everything, including the camera
  const e = make(), a = e.addInside(e.root); a.title = "Work <img src=x>"; a.due = "2026-12-28"; a.priority = "high"
  const b = e.addInside(a); b.title = "Call"; b.note = "line 1\nline 2"; b.status = "doing"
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
  const h = e.root.children[1]; h.due = "2026-12-29"; e.root.children.forEach(n => { if (n !== h) n.status = "done" }); assert(!e.today(now).items.some(i => i.node === h)); assert(e.today(new Date(2026, 11, 29, 9)).items.some(i => i.node === h)) // moved to tomorrow: gone today, back tomorrow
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
assert.equal(E.dayDiff("2026-03-09", new Date(2026, 2, 8, 23)), 1) // across a clock change
console.log("engine ok")
