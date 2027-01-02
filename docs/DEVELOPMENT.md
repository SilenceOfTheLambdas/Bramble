# Working on Bramble

[Back to the README](../README.md)

## Run from the project

To run Bramble from the project you need [Godot 4.8](https://godotengine.org/). From the project folder:

```powershell
& C:\Projects\Godot_v4.8-stable_win64.exe --path .
```

To start with a particular activity (`idle`, `walk`, `sleep`, `fly`, `fire`, `fetch`, `nest`, `guard`, `steal` or `perch`), add `-- --state fly`. `sleep` plays the whole bedtime routine: a short wander, a circle on the spot, then curling up.

## Where things are

| Folder | What is in it |
| --- | --- |
| `src/main.gd` | Starts Bramble up and decides what he does next |
| `src/bramble` | How he looks (`look.gd`) and how his clips follow each other and move him (`movement.gd`) |
| `src/behaviours` | One file for each thing he does, such as `petting.gd` or `perching.gd` |
| `src/effects` | Flames, scorch marks, hearts, stars and dust |
| `src/hoard` | The treasure pile |
| `src/speech` | What he says, the bubble, his sounds, and hearing of commits and builds |
| `src/system` | The menu, the screens, and talking to the Windows helper |
| `art` | Pictures, sounds and icons |
| `helpers` | The Windows helper, and the add-ons for scripts and terminals |
| `tools` | Making the pictures, sounds and the packaged program |
| `tests` | Tests: see below |

Everything under `src/bramble` and `src/behaviours` is a part of Bramble, made by `main.gd`. A part
keeps what it needs to remember and reaches the rest of him through `pet`, as in `pet.look.size`.
Godot does not know the types of things reached that way, so write them out: `var art: float = pet.look.ratio`.

To add something for him to do: make a file in `src/behaviours`, add it to the parts in `main.gd`,
give it a place in `DURATIONS` and `HABITS` there, and say in `leave_standing` in `movement.gd`
which clip begins it.

## Tests

```powershell
pwsh tests\run.ps1
```

This plays about 160 cases in the real app, with a pretend pointer and a pretend Windows helper, in
a minute or two. Small windows come and go meanwhile. Add names to run only some: `tests\run.ps1 petting throwing:left`.
Time goes in fixed steps, so a case does exactly the same each time. To change the code without changing Bramble, keep a
trace of all he does beforehand, and compare afterwards:

```powershell
pwsh tests\run.ps1 -Save
pwsh tests\run.ps1 -Compare
```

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

The sounds are made from scratch by `tools/sounds.py`; `src/speech/voice.gd` sets how loud each one is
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
