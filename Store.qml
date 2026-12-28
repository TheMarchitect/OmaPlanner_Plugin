import QtQuick
import Quickshell
import Quickshell.Io

// The map's file on disk. Every write goes to a temporary file that is then
// renamed over the real one (FileView's atomicWrites), so a crash mid-save
// leaves the previous map whole.
Item {
  id: root

  readonly property string dir: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/omaplanner"
  readonly property string path: dir + "/map.json"
  readonly property string damagedPath: dir + "/map.damaged.json"

  // "", "failed" (cannot write) or "unreadable" (there, but cannot be read,
  // so nothing is written over it).
  property string problem: ""
  property bool recovered: false
  property string lastText: ""
  property bool missing: false
  property bool loadError: false

  function read(view) {
    missing = false; loadError = false
    view.reload()
    var text = view.text()
    return missing || loadError ? "" : text
  }

  // Calls accept(text) with the saved map, which throws if it is no good, and
  // fresh() when there is none. Returns false if nothing changed since last time.
  function load(accept, fresh) {
    var text = read(file)
    if (loadError) { problem = "unreadable"; if (!lastText) fresh(); return true }
    if (problem === "unreadable") problem = ""
    if (missing) {
      // Gone since it was last read: keep what is in memory and write it again.
      if (lastText) { lastText = ""; return false }
      fresh()
      return true
    }
    if (text === lastText) return false
    try {
      accept(text)
      lastText = text
      if (text !== backup.text()) backup.setText(text)
      return true
    } catch (e) {
      damaged.setText(text)
      recovered = true
      lastText = ""   // so the good map is written back even if it has not changed
      var older = read(backup)
      try { accept(older) } catch (e2) { fresh() }
      return true
    }
  }

  function save(text) {
    if (problem === "unreadable" || text === lastText) return
    problem = ""
    lastText = text
    file.setText(text)
  }

  function keepCopyBeforeReset(text) { reset.setText(text) }

  component DataFile: FileView {
    printErrors: false
    preload: false
    blockAllReads: true
    blockWrites: true
    atomicWrites: true
    onLoadFailed: function(error) {
      if (error === FileViewError.FileNotFound) root.missing = true
      else root.loadError = true
    }
  }

  DataFile {
    id: file
    path: root.path
    onSaveFailed: { root.problem = "failed"; root.lastText = "" }
  }
  DataFile { id: backup; path: root.dir + "/map.backup.json" }
  DataFile { id: damaged; path: root.damagedPath }
  DataFile { id: reset; path: root.dir + "/map.before-start-over.json" }
}
