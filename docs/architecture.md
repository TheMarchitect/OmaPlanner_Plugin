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
| `TodaySheet.qml` | The Today list |
| `CalendarCard.qml` | The date picker |
| `ArcText.qml`, `Arc.js` | Curved text, from Omarchy |

`i18n/en.json` holds the words on screen. Another language is another file beside it.

## Saving

A change is saved 300 ms after the last edit, and when the planner closes. Each write goes to a temporary file that is then renamed over the real one, so a crash cannot leave half a map.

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
- `priority` is `high`, `normal` or `low`. `status` is `todo`, `doing` or `done`.
- `camera` is what is in the middle of the window, and the zoom compared with the whole map.
- `est` is a task's length in minutes, used by Today. There is no button for it yet.
