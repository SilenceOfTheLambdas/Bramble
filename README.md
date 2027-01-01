# Bramble

A cheeky green desktop dragon that wanders your screen and causes mild trouble.
Inspired by Desktop Goose, with its own character and art.

## Status

Early prototype: a see-through, always-on-top dragon that strolls along the bottom of the screen.

## Run it

Needs [Godot 4.8](https://godotengine.org/). From this folder:

```powershell
& C:\Projects\Godot_v4.8-stable_win64.exe --path .
```

- **Left-click** the dragon to make it hop.
- **Right-click** the dragon to send it away (quit).

## Plan

- [x] Window test: transparent, always on top, click-through
- [ ] Dragon design approved
- [ ] Movement: idle, walk, fly, sleep
- [ ] Mischief: fire, then the hoard
- [ ] Controls: chaos slider (default "mildly annoying"), sounds, "go away" hotkey
- [ ] Cursor theft (lowest priority)
- [ ] Packaging: Windows, then Linux

Linux note: X11 should be feasible. Wayland restricts window placement and cursor movement.
