# Bramble

A cheeky green desktop dragon that wanders your screen and causes mild trouble.
Inspired by Desktop Goose, with its own character and art.

## Status

Early prototype: a see-through, always-on-top dragon that walks, waits, naps, flies, breathes fire and hoards treasure on its own.

## Run it

Needs [Godot 4.8](https://godotengine.org/). From this folder:

```powershell
& C:\Projects\Godot_v4.8-stable_win64.exe --path .
```

- **Left-click** the dragon to make it hop, or to wake it up.
- **Left-click** the treasure to make the dragon come and defend it.
- **Right-click** the dragon for a menu: chaos (calm, mildly annoying or full menace), size, sound and quit.
- **Ctrl+Alt+B**, in any app, sends the dragon and its treasure away, or calls them back (Windows only).

To start with a particular activity (`idle`, `walk`, `sleep`, `fly`, `fire`, `fetch`, `nest` or `guard`), add `-- --state fly`. `sleep` plays the whole bedtime routine: a short wander, a circle on the spot, then curling up.

## The hoard

Bramble flies off the screen and brings back treasure for the pile in the bottom right
corner, which holds 24 pieces. It is only a drawing: your files and icons are never
touched. To start again with an empty pile, close Bramble and delete `hoard.cfg` from
`%APPDATA%\Godot\app_userdata\Bramble`.

## Animations

Bramble is a 3D model (made with Meshy from the 2D drawing), rendered ahead of time
into the pictures in `art/frames`. To change the look or a movement, edit
`tools/bake.py` and render again with [Blender 5.3](https://www.blender.org/). The
`.glb` model is not in Git; it is in the local `meshy_output` folder.

```powershell
blender --background --factory-startup --python tools/bake.py -- bramble.glb art/frames
```

## Sounds

The sounds are made from scratch by `tools/sounds.py`; `voice.gd` sets how loud each one is
and when it plays. Run the script again after changing it, with any Python that has numpy.

## The hotkey

Godot cannot hear keys while another app is in use, so `helpers/hotkey.exe` does it. It asks
Windows for that one combination only, and ends when Bramble does. To rebuild it from
`hotkey.cs`, run `helpers\build.ps1`.

## Plan

- [x] Window test: transparent, always on top, click-through
- [x] Dragon design approved
- [x] Movement: walk, idle, fly, sleep
- [x] Fire breathing
- [x] The hoard: fetching, nesting and guarding
- [x] Right-click menu: chaos, size, sound, quit
- [x] "Go away" hotkey
- [x] Sounds
- [ ] Cursor theft (lowest priority)
- [ ] Packaging: Windows, then Linux

Linux note: X11 should be feasible. Wayland restricts window placement and cursor movement.
