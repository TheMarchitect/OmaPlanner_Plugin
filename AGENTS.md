# Working on OmaPlanner

OmaPlanner is an Omarchy bar plugin in QML. It runs inside omarchy-shell. Read [docs/architecture.md](docs/architecture.md) first.

## Rules

- Keep the map safe. Every write goes through `lib/Store.qml`. A file that cannot be read is never written over.
- Old maps must keep loading. The format is described in `docs/architecture.md`.
- Keep `lib/Engine.js` free of Qt so the tests can run it in Node.
- Show map text as plain text only (`Text.PlainText` or the canvas).
- Take colors, fonts and spacing from the theme (`Commons.Color`, `Style`). Give animations `Style.duration()`.
- Put every visible string in `i18n/en.json`.
- No network access and no other programs.
- Never load a `WebEngineView`. It crashes omarchy-shell.
- Write for people who are not developers: plain English, short sentences, no em dashes.

## Checking a change

```bash
node tests/engine.test.cjs
omarchy plugin validate .
/usr/lib/qt6/bin/qmllint -I /usr/share/omarchy/shell BarWidget.qml lib/*.qml
omarchy restart shell
```

Open the planner afterward and look at it. If the plugin folder is a link to your git folder, switch branches in a separate `git worktree`: files that vanish for a moment leave the running shell without its text.
