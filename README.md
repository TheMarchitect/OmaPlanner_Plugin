<div align="center">
  <img src="assets/omaplanner-logo.svg" alt="OmaPlanner" width="112">
  <h3>See everything you're making.</h3>
  <p>
    <a href="https://omarchy.org"><img src="https://img.shields.io/badge/Omarchy-4.6%2B-7FBBB3?style=flat-square" alt="Omarchy 4.6 or later"></a>
    <a href="manifest.json"><img src="https://img.shields.io/badge/OmaPlanner-1.0.0-7FBBB3?style=flat-square" alt="OmaPlanner 1.0.0"></a>
    <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-7FBBB3?style=flat-square" alt="MIT license"></a>
  </p>
  <p>
    <a href="#install-update-uninstall">Install</a> ·
    <a href="#zoom">Zoom</a> ·
    <a href="#new-ideas">New ideas</a> ·
    <a href="#notes-dates-status">Notes</a> ·
    <a href="#branch-view">Branch view</a> ·
    <a href="#today">Today</a> ·
    <a href="#themes">Themes</a> ·
    <a href="#your-map">Your map</a>
  </p>
</div>

![Zooming from the whole map into one task and back out](docs/assets/readme/zoom.gif)

## Meet OmaPlanner

I don't know if something like this already exists. I didn't look. I just built it.

I'm not a developer. I think visually, and I wanted every project I'm working on in one place, on a map I could zoom into.

I described it to Claude, Claude wrote the code, and now it drops down from the top of my screen. We live in a world of creation, and you can do this too.

You have an idea you've been putting off. **Put it on the map, break it into pieces, and start the first piece today.**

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

## Zoom

Every project is a container, and containers hold more containers. Scroll to zoom toward whatever is under your pointer, or click a container to fly to it.

Drag to move around. Click the boxes in the title, or **Whole map**, to see everything again.

## New Ideas

![Adding a container and naming it](docs/assets/readme/add.gif)

The plus adds a container inside the one you are in. Type a name, press **Enter**, and the idea is on the map.

Give a loose idea a container called Someday. When you're ready to start it, add the first steps inside.

## Notes, Dates, Status

![Picking a due date](docs/assets/readme/calendar.png)

Zoom into a container and click the space under its name to write. The small buttons along the bottom set four things:

| Button | What it does |
| --- | --- |
| **Date** | Opens a calendar to pick a due date. |
| **Normal** | Changes the priority: normal, high or low. |
| **Not started** | Changes the status: not started, in progress or done. Shown on containers with nothing inside. |
| **Delete** | Asks for a second click, then deletes the container and everything in it. |

Each project shows how much of it is done, counted from the tasks inside.

## Branch View

![The same map as branches](docs/assets/readme/branch.gif)

**Branch view** lays the same map out from left to right. A plus on a line adds a step between two containers.

## Today

![The Today list](docs/assets/readme/today.png)

**Today** picks what to work on next, from every project at once. Overdue tasks come first, then tasks due today, then high priority, then the next dates.

It lays them against the clock from now, 30 minutes each, up to six hours. Click **Done** to check one off.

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
| **Escape** | Stop typing, close the calendar or Today, then close the planner |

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
