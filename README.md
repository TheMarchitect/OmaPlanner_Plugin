# OmaPlanner

A zoomable map of your projects for the Omarchy bar. Click the icon and it drops down from the top of the screen, like the Super + ` console. Click away, press Escape or click the icon again and it closes. Everything is saved as you go.

It is drawn by the Omarchy shell itself in your current theme. No browser and no other programs are needed.

## Use

- Scroll to zoom toward whatever is under the pointer. Drag to move. Click a container to dive in.
- Click a name or the space under it to type. Right click a container to rename it.
- The plus adds a container inside the one you are in.
- The small buttons along the bottom of a container set its date, priority and status, or delete it.
- Branch view lays the same map out left to right. Today lists what to do next.
- Click the little boxes in the title to see the whole map.

## Your map

The map is one plain file: `~/.local/share/omaplanner/map.json`. Beside it:

- `map.backup.json`: the map as it was when you last opened the planner.
- `map.before-start-over.json`: what "Start over" erased.
- `map.damaged.json`: a copy of a map file that could not be read, if that ever happens.

## Size

Half the screen high and twice as wide as tall. To change it:

    omarchy bar set io.github.themarchitect.omaplanner height 0.6 --json
    omarchy bar set io.github.themarchitect.omaplanner aspect 1.8 --json

## Install

    omarchy plugin add https://github.com/TheMarchitect/OmaPlanner_Plugin --enable

## Remove

    omarchy plugin remove io.github.themarchitect.omaplanner

Your map file stays. Delete `~/.local/share/omaplanner` if you want it gone too.

## Files

`app/index.html` is the original web version this was built from. The plugin does not load it. `node tests/engine.test.cjs` checks the map logic. `ArcText.qml` and `Arc.js` come from Omarchy (MIT).
