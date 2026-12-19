# omarchy-snap

Mouse-driven auto-tiling for [Omarchy](https://omarchy.org/) / Hyprland.

Hold `SUPER` and drag a window with the left mouse button. Where you drop it is
what decides where it goes — no new keyboard shortcuts to learn.

![Dragging windows onto screen edges to snap them](demo.gif)

*Dropped on an edge, the window takes that half and the others retile into what
is left. ([sharper version](demo.mp4))*

```
+----------+---------------+----------+
| corner   |   top edge    |   corner |   left / right . half the screen
+----------+---------------+----------+   bottom edge .. bottom half
|   left   |    middle:    |   right  |   top edge ..... maximize
|   edge   |  no snapping  |   edge   |   corner ....... quarter screen
+----------+---------------+----------+   middle ....... normal Hyprland
| corner   |  bottom edge  |   corner |
+----------+---------------+----------+
```

Dropping on an **edge** puts the window in the tiling layout, and every other
window on the workspace retiles into the half that is left over — nothing ends
up hidden underneath. Loose floating windows get pulled back into the layout so
they take part; small pop-ups, dialogs and pinned windows are left alone.

Dropping in a **corner** parks the window in a floating quarter on top of the
others. A quarter cannot be tiled: the tiling layout always fills the whole
screen, so there would be nowhere to put the other windows.

Drop a floating window on any edge to hand it back to the tiling layout.
A plain `SUPER` + click never snaps anything — the mouse has to actually move.

Two extras come with it, both aimed at driving the layout with the mouse alone:
resize any window by dragging its edge with a plain left click, and free-dragged
floating windows snap against screen edges and each other. Border dragging never
applies to fullscreen windows, layer surfaces such as the bar, or the lock
screen — Hyprland guards all three — so a screensaver or a fullscreen video is
untouched.

## Requirements

Omarchy 4.x, or any Hyprland 0.56+ using the Lua config (`~/.config/hypr/hyprland.lua`).
Edge snapping tiles through the `dwindle` layout; on other layouts it falls back
to floating halves.

## Install

```bash
git clone https://github.com/georgeantonopoulos/omarchy-snap.git
cd omarchy-snap
./install.sh
```

That copies `snap.lua` to `~/.config/hypr/plugin` and appends `require("plugin.snap")`
to your `hyprland.lua` (backing it up first). Hyprland reloads on the spot.

## Settings

Edit the `settings` table at the top of `~/.config/hypr/plugin/snap.lua`:

| setting | default | what it does |
| --- | --- | --- |
| `edge` | `0.05` | how deep an edge hotspot is, as a fraction of the screen |
| `corner` | `0.25` | how far along an edge still counts as a corner |
| `drag_threshold` | `10` | pixels of movement before a click counts as a drag |
| `tile_edges` | `true` | edges join the tiling layout; `false` makes floating halves |
| `retile_others` | `true` | snapping pulls loose floating windows back into the layout |
| `resize_by_dragging_borders` | `true` | resize windows by dragging their edge; `false` restores the Omarchy default |
| `top_edge` | `"maximize"` | `"fullscreen"` covers the bar as well |
| `notify` | `false` | flash a label naming the zone on every snap |

Saving the file is enough — Hyprland reloads its Lua config automatically.

## Uninstall

```bash
./uninstall.sh
```

## How it works

`SUPER` + left mouse button gets a second bind alongside Omarchy's own "Move
window" one, using Hyprland's `drag` bind flag so it fires on release only after
a real drag. On release it reads the cursor position, works out which hotspot it
landed in, and places the window a tick later so Hyprland can finish its own
drop handling first.

Tiling a window into a half is done with dwindle's `movetoroot` layout message,
which lifts the window to the top of the layout tree and leaves every other
window in the sibling half; `togglesplit` and `swapsplit` then point that half
in the direction you dropped on. Floating placements are computed from the
monitor's usable area, its gaps and border width, so a snapped half lands on
exactly the same pixels a tiled half would.

Every dispatcher names its window by address rather than acting on "the active
window", because by the time a drop is applied the mouse may be hovering
something else.

## License

MIT

