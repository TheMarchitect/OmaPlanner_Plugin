# OmaPlanner plugin: build brief

> **Update, December 28, 2026: built, and natively.** The web view test in Step 1 failed: it crashes omarchy-shell. Russell then chose a fully native version instead of any web page. It is the QML in the repo root, it opens at the size of the Super + ` console, and it follows the current theme. Where the plan below talks about a web view, 80 percent size, or edits to `app/index.html`, it is out of date. `app/index.html` stays as the reference for how the planner should behave. The save rule, publishing rules and working notes still apply. See `README.md` for how it works now.

Written December 28, 2026, for the coding session that builds this plugin on Russell's Omarchy machine. Read this whole file before writing any code.

## What Russell wants

A small icon in the Omarchy top bar. Clicking it opens a window that takes a fixed percent of the screen and shows the OmaPlanner canvas. Everything inside works as it does today. When he is done adding or editing containers, he clicks away, the window closes, and everything is saved.

## What already exists

- `app/index.html` is the whole OmaPlanner app: one HTML file, plain JavaScript, a canvas, no libraries, no build step. It was tuned over several rounds with Russell and he likes how it feels. Treat its behavior as settled.
- `app/icon.png` is the app icon (256 x 256).

What the app does: a nested view and a left-to-right branch view of the same containers, scroll-wheel zoom that heads for the container under the pointer, a plus to add containers, typing straight into a container, a pop-up calendar for due dates, priority and status tags, and a Today list.

How the app saves today: the whole map goes into the browser's localStorage under the key `zoommap.v2`, on every change. See the "Storage" section near the top of the script (`save()` and `load()`).

## The approach

Do not rewrite the canvas in QML. The plugin is a thin Omarchy wrapper around `app/index.html`:

1. A bar widget that shows the icon.
2. A panel (or overlay) that hosts a web view loading `app/index.html` from the plugin folder.

## Step 1: test the web view first

Nobody has confirmed that omarchy-shell can host a web view. Before building anything else, make the smallest possible plugin: one panel containing a QtWebEngine `WebEngineView` that loads a local HTML file. Report to Russell whether it works.

- If it works: continue with the plan below.
- If it does not: stop and tell Russell. The fallback is a bar widget whose click opens the app in a floating browser window sized by a Hyprland window rule. That is a different build, so get his yes before starting it.

## Behavior to build

- **Bar icon:** one click opens the panel, a second click closes it. It must work on horizontal and vertical bars and on transparent bars.
- **Window size:** a fixed percent of the screen, centered. Start at 80 percent wide and 80 percent tall, and make the two numbers easy to change.
- **Closing:** clicking outside the panel closes it. Escape closes it too, but only when the app is not using Escape for itself (it uses Escape to stop typing in a container and to close the calendar and the Today list).
- **Saving:** nothing may be lost when the panel closes, the shell reloads, the machine restarts, or the plugin updates. See the next section.
- **Reopening:** the panel shows the map where he left it, at the same zoom and position. The app does not save the camera position yet, so add that.
- **Speed:** reopening should be instant. Consider `keepLoaded` in the manifest.

## The save rule

Save the map to one plain JSON file on disk, for example `~/.local/share/omaplanner/map.json`. Do not leave it only in the web view's storage.

Reasons: a plain file survives a plugin update, Russell can back it up, and other tools can read it later.

How the page and the shell pass the map between them is your call (QtWebChannel is the likely route). Keep the change inside `save()` and `load()` in `app/index.html`, and keep localStorage as the fallback when the page is opened in an ordinary browser, so the same file still works outside the plugin.

Write the file safely: write to a temporary file, then rename it over the real one.

## Small app edits that go with this

- The footer line says "Prototype. Changes save in this browser only." Change it to say where the map is saved.
- Keep every other change to `app/index.html` as small as you can.

## Omarchy plugin rules

These come from https://plugins.omarchy.org/publish.html as read on December 28, 2026. Read that page yourself before you start. It also has a copy-paste plugin builder prompt for coding agents and a link to SUBMISSION.md.

- Plugins are QML for Quickshell and run inside omarchy-shell.
- Develop in `~/.config/omarchy/plugins/<id>/`.
- Plugin id: `io.github.themarchitect.omaplanner`. Never use an id that starts with `omarchy.`.
- `manifest.json` needs `schemaVersion` 1, `id`, `name`, `version`, `author`, `description`, `kinds`, and an `entryPoints` QML file for each kind.
- Kinds for this plugin: `bar-widget` and `panel` (or `overlay` if that fits click-away closing better).
- The `barWidget` block needs `displayName`, `category`, `allowMultiple` and `defaultSection`.
- Use the `PluginBarApi` facade. Do not depend on host Bar or Shell internals or on other plugins' services. Do not start a second Quickshell process.
- A good starting point: `omarchy plugin clone omarchy.clock --edit`.

Check your work with:

```
omarchy plugin validate "$PLUGIN_DIR"
qmllint -I "$OMARCHY_PATH/shell" "$PLUGIN_DIR"/*.qml
omarchy-shell shell rescanPlugins && omarchy plugin list --json
```

## Publishing, later

Do not submit to the marketplace until Russell says so. When he does, the repo root needs `manifest.json`, a `README.md` covering install, usage, dependencies and removal, a `LICENSE` file, and a preview image. One plugin per public repo, no symlinks.

Russell has not picked a license. Ask him before adding one.

## Working with Russell

- He is not a programmer. Explain in plain English and keep answers short.
- Make the call yourself on technical choices and tell him what you chose.
- Ask him only what the files cannot answer.
- Show him something working early. He judges by using it.
- No em dashes in anything he will read.

## Not known yet

- Whether omarchy-shell can host a web view (Step 1 settles it).
- How a bar widget opens a panel. The publish page does not show it. Look at a built-in plugin that does this.
- Whether a panel can close on click-away by itself, or whether an overlay is needed.
