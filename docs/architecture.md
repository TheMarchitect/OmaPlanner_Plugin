# Architecture

`BarWidget.qml` is the entry point: the bar icon, and the settings for size. Everything else is in `lib/`.

| File | What it does |
| --- | --- |
| `DropPanel.qml` | The window that drops down from the bar, the dimming, and closing on an outside click |
| `Planner.qml` | Header, buttons, Escape handling and when to save |
| `PlannerMap.qml` | Draws the map; turns clicks, drags, scrolling and typing into changes |
| `Engine.js` | The map itself: containers, layout, zooming, the Today order, the file format. No Qt |
| `Store.qml` | Reads and writes the files on disk |
| `HeroTitle.qml` | The title and its boxes |
| `SideSheet.qml` | The panel and cards that Today, Finished and Search share |
| `TodaySheet.qml`, `FinishedSheet.qml`, `SearchSheet.qml` | The three lists. QML gives list rows a copy of each container, so the map looks up the real one by `id` |
| `CalendarCard.qml` | The date picker |
| `ArcText.qml`, `Arc.js` | Curved text, from Omarchy |

`i18n/en.json` holds the words on screen. Another language is another file beside it.

## Saving

A change is saved 300 ms after the last edit, and when the planner closes. Each write goes to a temporary file that is then renamed over the real one, so a crash cannot leave half a map.

The file is read with `head -c`, which stops just past 8 MB, so an oversized file never gets into the shell. The limits are in `Engine.js`: 8 MB, 100,000 containers, 500 levels. A file past any of them is left as it is, and the planner says so and saves nothing over it. A map that has grown past them is not saved either, so whatever is saved can be opened again.

A file that will not parse is copied to `map.damaged.json`, and the backup is loaded in its place.

## File format

```json
{
  "v": 1,
  "nextId": 3,
  "mode": "nested",
  "tree": {
    "title": "Everything",
    "children": [
      { "id": 2, "title": "Write a book", "color": "--c1", "note": "", "due": "2027-01-04", "priority": "high", "status": "doing" }
    ]
  },
  "camera": { "x": 800, "y": 500, "zoom": 1 }
}
```

- `mode` is `nested` or `tree`.
- `color` is `--c1` to `--c4`, on top-level containers only. The rest take their parent's.
- `priority` is `high`, `normal` or `low`. `status` is `done` or left out.
- `progress` is 5 to 100, set on the slider. A container that holds others ignores it and shows the average of them.
- Finished and deleted containers stay in `children`, in place, and are kept off the canvas. Finished ones have `status` `done` and `doneAt`. Deleted ones have `deletedAt`, and `held` lists the ids that moved up when it went. In `Engine.js`, `kids` is everything and `children` is only what is on the canvas.
- `camera` is what is in the middle of the window, and the zoom compared with the whole map.
- `est` is a task's length in minutes, used by Today. Left out, it counts as 30.
