# OmaPlanner plugin

This repo is the Omarchy plugin version of OmaPlanner. Everything for the plugin lives here.

Before any work, read `BRIEF.md`. It holds what Russell wants, what already exists, the build plan and the Omarchy plugin rules.

- The plugin is the QML in the repo root, with the map logic in `Engine.js`. It does not load `app/index.html`, which is the original web version, kept as the reference for how things should behave.
- After editing, run `node tests/engine.test.cjs`, then `omarchy restart shell` to load the change.
- Russell is not a programmer. Use plain English, keep answers short, and make technical calls yourself.
- No em dashes in anything he will read.
- Do not submit to the plugin marketplace or add a license without his yes.
