# Working on Bramble

[Back to the README](../README.md)

## Run from the project

To run Bramble from the project you need [Godot 4.8](https://godotengine.org/). From the project folder:

```powershell
& C:\Projects\Godot_v4.8-stable_win64.exe --path .
```

To start with a particular activity (`idle`, `walk`, `sleep`, `fly`, `fire`, `fetch`, `nest`, `guard`, `steal` or `perch`), add `-- --state fly`. `sleep` plays the whole bedtime routine: a short wander, a circle on the spot, then curling up.

## Animations

Bramble is a 3D model (made with Meshy from the 2D drawing), rendered ahead of time
into the pictures in `art/frames`. To change the look or a movement, edit
`tools/bake.py` and render again with [Blender 5.3](https://www.blender.org/). The
`.glb` model is not in Git; it is in the local `meshy_output` folder.

```powershell
blender --background --factory-startup --python tools/bake.py -- bramble.glb art/frames
```

Then make the smaller copies in `art/small`, which are the ones Bramble loads:

```powershell
& C:\Projects\Godot_v4.8-stable_win64_console.exe --headless --path . --script tools/shrink.gd
```

To stay light, Bramble loads each picture when it is first needed and keeps only the last 80. It
draws only when something changes, and checks 30 times a second while still, 10 while sent away.

## Sounds

The sounds are made from scratch by `tools/sounds.py`; `voice.gd` sets how loud each one is
and when it plays. Run the script again after changing it, with any Python that has numpy.

## The hotkey

Godot cannot hear keys while another app is in use, so `helpers/hotkey.exe` does it. It asks
Windows for that one combination only, and ends when Bramble does. While Bramble is after the
pointer, it also tells him when a mouse button is held or something is full screen. It keeps Bramble off
the taskbar, closes the menu when you click elsewhere, says where windows are for resting on, notices videos playing, stops a second copy from running, and
switches starting with Windows on and off. To rebuild it from
`hotkey.cs`, run `helpers\build.ps1`.

## Packaging

`tools\package.ps1` builds the Windows program into `build\windows`, and a zip of it to share.
It needs Godot's export templates (in Godot: Editor > Manage Export Templates). `tools\icon.ps1`
makes the icon. The program is not signed, so Windows may warn about it on other PCs.

### Releases

GitHub does the same by itself (`.github/workflows/release.yml`): each push to `main` replaces
the "Latest build" release, and a version tag makes a permanent one:

```powershell
git tag v1.0.0
git push origin v1.0.0
```

## Plan

- [x] Window test: transparent, always on top, click-through
- [x] Dragon design approved
- [x] Movement: walk, idle, fly, sleep
- [x] Fire breathing
- [x] The hoard: fetching, nesting and guarding
- [x] Right-click menu: chaos, size, sound, quit
- [x] "Go away" hotkey
- [x] Sounds
- [x] Pointer theft
- [x] Packaging for Windows
- [x] Hidden from the taskbar, with a tray icon and a start with Windows switch
- [x] Drag and throw, with a bumped head, and using both monitors
- [x] Resting on top of windows with two legs dangling
- [x] Watching videos on YouTube and Twitch, and keeping clear of full-screen ones
- [x] Dancing to the beat of Spotify, YouTube Music and music on YouTube
- [ ] A dance of its own for slow songs, and glances at a music video while dancing
- [ ] Packaging for Linux

Linux note: X11 should be feasible. Wayland restricts window placement and cursor movement.
