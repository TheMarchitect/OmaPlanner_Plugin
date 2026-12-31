import QtQuick
import Quickshell
import Quickshell.Io
import "Engine.js" as Engine

// The map's file on disk. Every write goes to a temporary file that is then
// renamed over the real one (FileView's atomicWrites), so a crash mid-save
// leaves the previous map whole.
Item {
  id: root

  readonly property string dir: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/omaplanner"
  readonly property string path: dir + "/map.json"
  readonly property string damagedPath: dir + "/map.damaged.json"

  // "", "failed" (cannot write), "full" (the map in memory is past the size
  // limits), or one of two where nothing is written over the file: "unreadable"
  // (there, but cannot be read) and "toobig" (past the limits).
  property string problem: ""
  readonly property bool untouchable: problem === "unreadable" || problem === "toobig"
  property bool recovered: false
  property string lastText: ""
  property bool loading: false
  signal loaded()

  // Calls accept(text) with the saved map, which throws if it is no good, and
  // fresh() when there is none. Neither is called if nothing changed since last
  // time. Then loaded().
  function load(accept, fresh) {
    if (loading) return
    loading = true
    reader.read(path, function(result, text) {
      if (result === "unreadable" || result === "toobig") { giveUp(result, fresh); return }
      if (untouchable) problem = ""
      if (result === "missing") {
        // Gone since it was last read: keep what is in memory and write it again.
        if (lastText) lastText = ""
        else fresh()
        done()
        return
      }
      if (text === lastText) { done(); return }
      try {
        accept(text)
      } catch (e) {
        if (e.message === Engine.TOO_LARGE) { giveUp("toobig", fresh); return }
        damaged.setText(text)
        recovered = true
        lastText = ""   // so the good map is written back even if it has not changed
        reader.read(backup.path, function(result, older) {
          try { accept(older) } catch (e2) { fresh() }
          done()
        })
        return
      }
      lastText = text
      backup.setText(text)
      done()
    })
  }
  function giveUp(why, fresh) { problem = why; if (!lastText) fresh(); done() }
  function done() { loading = false; loaded() }

  // `fits` is false for a map that could not be opened again.
  function save(text, fits) {
    if (loading || untouchable || text === lastText) return
    if (!fits) { problem = "full"; return }
    problem = ""
    lastText = text
    file.setText(text)
  }

  function keepCopyBeforeReset(text) { reset.setText(text) }

  component DataFile: FileView {
    printErrors: false
    preload: false
    blockWrites: true
    atomicWrites: true
  }

  // Reads a file without ever taking in more than the limit, whatever its size.
  // Calls back with "ok", "missing", "unreadable" or "toobig", and the text.
  Process {
    id: reader
    property var callback: null
    property int code: -1
    property bool ended: false

    function read(path, then) {
      callback = then; code = -1; ended = false
      command = ["sh", "-c", '[ -e "$1" ] || exit 3; [ -f "$1" ] || exit 4; exec head -c "$2" -- "$1"', "sh", path, String(Engine.MAX_BYTES + 1)]
      running = true
      patience.restart()
    }
    function finish() {
      if (code < 0 || !ended) return
      if (code === 3) answer("missing", "")
      else if (code !== 0) answer("unreadable", "")
      else if (output.data.byteLength > Engine.MAX_BYTES) answer("toobig", "")
      else answer("ok", output.text)
    }
    function answer(result, text) {
      patience.stop()
      var then = callback
      callback = null
      // Not from inside the process's own signal, so that it can be started again.
      if (then) Qt.callLater(function() { then(result, text) })
    }
    stdout: StdioCollector { id: output; onStreamFinished: { reader.ended = true; reader.finish() } }
    onExited: function(exitCode) { reader.code = exitCode; reader.finish() }
  }
  // A disk that does not answer must not leave the planner waiting for good.
  Timer { id: patience; interval: 5000; onTriggered: { reader.running = false; reader.answer("unreadable", "") } }

  DataFile {
    id: file
    path: root.path
    onSaveFailed: { root.problem = "failed"; root.lastText = "" }
  }
  DataFile { id: backup; path: root.dir + "/map.backup.json" }
  DataFile { id: damaged; path: root.damagedPath }
  DataFile { id: reset; path: root.dir + "/map.before-start-over.json" }
}
