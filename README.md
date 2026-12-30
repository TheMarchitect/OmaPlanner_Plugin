<div align="center">
  <img src="assets/omaplanner-logo.svg" alt="OmaPlanner" width="112">
  <h3>An infinite canvas for everything in your head.</h3>
  <p>
    <a href="https://omarchy.org"><img src="https://img.shields.io/badge/Omarchy-4.6%2B-7FBBB3?style=flat-square" alt="Omarchy 4.6 or later"></a>
    <a href="manifest.json"><img src="https://img.shields.io/badge/OmaPlanner-1.0.0-7FBBB3?style=flat-square" alt="OmaPlanner 1.0.0"></a>
    <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-7FBBB3?style=flat-square" alt="MIT license"></a>
  </p>
  <p>
    <a href="#install-update-uninstall">Install</a> ·
    <a href="#infinite-canvas">Infinite canvas</a> ·
    <a href="#brain-dump">Brain-dump</a> ·
    <a href="#notes-dates-progress">Notes</a> ·
    <a href="#branch-view">Branch view</a> ·
    <a href="#today">Today</a> ·
    <a href="#themes">Themes</a> ·
    <a href="#your-map">Your map</a>
  </p>
</div>

![A three-minute walkthrough of every feature, with captions](docs/assets/readme/walkthrough.gif)

## Meet OmaPlanner

OmaPlanner is like an infinite canvas for your brain-dump. Get every project, idea and note out of your head and onto one map.

Every container opens into more containers, as deep as you want to go. Zoom in to work on one step, and zoom out to see everything.

Give each task a due date, then mark what matters most as high priority. **OmaPlanner pulls it all into one Today list, across every project.**

<p align="center">· · ───────── ▣ ───────── · ·</p>

I don't know if something like this already exists. I didn't look. I just built it.

I'm not a developer. I think visually, and I wanted one place to hold everything I'm working on.

<p align="center">· · ───────── ▣ ───────── · ·</p>

You have ideas in your head right now. **Dump them all on the canvas, pick one, and start it today.**

Russell Lundstrom, [The Marchitect](https://github.com/TheMarchitect)

## Install, Update, Uninstall

To install OmaPlanner:

```bash
omarchy plugin add https://github.com/TheMarchitect/OmaPlanner_Plugin.git --enable
```

To update it:

```bash
omarchy plugin update io.github.themarchitect.omaplanner
omarchy restart shell
```

To remove it:

```bash
omarchy plugin remove io.github.themarchitect.omaplanner
```

Removing the plugin leaves your map on your computer. There is nothing else to install.

## Getting Started

Click the OmaPlanner icon in the bar. The planner drops down, half the height of your screen, and everything behind it dims.

Click a container's name to rename it. Click the plus to add another.

To close it, click anywhere outside, press **Escape**, or click the icon again. It opens next time right where you left it.

The pictures on this page show a sample map.

## Infinite Canvas

![Moving through the canvas, from every project down four levels to one note, and back](docs/assets/readme/zoom.gif)

The canvas grows as you add to it. A project holds tasks, a task holds steps, and a step holds anything you like.

Scroll toward a container to go inside it, or click it to fly there. Scroll back to come out.

Drag to move around. Click the boxes in the title, or **Whole map**, to see everything again.

## Brain-Dump

![Adding a container and naming it](docs/assets/readme/add.gif)

Click the plus, type a name, press **Enter**, and the idea is out of your head. Don't sort it yet.

Try a container called Someday for loose ideas. When you're ready to start one, add the first steps inside.

## Notes, Dates, Progress

![Picking a due date](docs/assets/readme/calendar.png)

Go inside a container and click the space under its name to write. Write as much as you like. The small buttons along the bottom do the rest:

| Button | What it does |
| --- | --- |
| **Date** | Opens a calendar to pick a due date. |
| **Normal** | Changes the priority: normal, high or low. |
| **30 min** | Changes how long it should take, from 15 minutes to 4 hours. Today uses it. |
| **Move** | Picks the container up. Click where it should go. You can zoom and drag on the way. |
| **Done** | Files it under **Finished**, with everything in it. |
| **Delete** | Asks for a second click, then deletes that one container. Everything in it moves up a level. |

You can also hold the mouse button on a container for a moment, then drag it into another one.

![Dragging the progress bar, marking a chapter done, then bringing it back from Finished](docs/assets/readme/progress.gif)

**Drag the bar** on a container to show how far along it is. A rough guess is enough. A container that holds others fills its own bar: the average of what is inside.

## Finished

**Finished** lists what you have done, newest first. Click **Undone** and a container goes back where it was, progress and all.

Containers you deleted are listed below, with a **Put back** button.

## Search

**Search** finds a word in any name or note. Click a result to fly there.

## Branch View

![The same map as branches](docs/assets/readme/branch.gif)

**Branch view** lays the same map out from left to right. A plus on a line adds a step between two containers.

## Today

![The Today list](docs/assets/readme/today.png)

**Today** picks what to work on next, from every project at once.

Overdue tasks come first, then tasks due today, then high priority tasks with no date.

Move a due date into the future and the task leaves the list. It comes back on its day.

It lays them against the clock from now, 30 minutes each unless you set another time, up to six hours. Click **Done** to check one off.

## Themes

![The same map in four Omarchy themes](docs/assets/readme/themes.png)

OmaPlanner takes its colors and font from your Omarchy theme. Change the theme and the planner changes with it.

Shown here: Tokyo Night, Rosé Pine, Gruvbox and Catppuccin Latte.

## Your Map

Your map is one plain file on your computer: `~/.local/share/omaplanner/map.json`. OmaPlanner has no account and never goes online.

It saves as you type. These copies sit beside the map:

| File | What it holds |
| --- | --- |
| `map.backup.json` | The map from the last time you opened the planner. |
| `map.before-start-over.json` | What **Start over** erased. |
| `map.damaged.json` | A map file that could not be read, if that ever happens. |

## Size

The planner is half the height of your screen and twice as wide as it is tall. Change either number:

```bash
omarchy bar set io.github.themarchitect.omaplanner height 0.6 --json
omarchy bar set io.github.themarchitect.omaplanner aspect 1.8 --json
```

## Keyboard

Everything works with the mouse. These keys work too while the planner is open:

| Key | What it does |
| --- | --- |
| **+** and **−** | Zoom in and out |
| **Arrow keys** | Move around |
| **0** or **Home** | See the whole map |
| **Ctrl + F** | Search |
| **Escape** | Stop typing or moving, close the calendar or a list, then close the planner |

OmaPlanner does not change your Omarchy shortcuts. To open it with **Alt + P**, add this line to `~/.config/hypr/bindings.lua`:

```lua
o.bind("ALT + P", "OmaPlanner", "omarchy-shell shell toggle io.github.themarchitect.omaplanner")
```

## Development

[AGENTS.md](AGENTS.md) has the rules for changing OmaPlanner, and [docs/architecture.md](docs/architecture.md) says what each file does. It started as [one web page](docs/web-version/index.html), kept here for reference.

```bash
node tests/engine.test.cjs
```

OmaPlanner is free and open source under the [MIT License](LICENSE). Two files come from Omarchy, listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
