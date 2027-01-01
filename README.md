# Bramble

A cheeky green desktop dragon that wanders your screen and causes mild trouble.
Inspired by Desktop Goose, with its own character and art.

## Status

Early prototype: a see-through, always-on-top dragon that walks, waits, naps, flies, breathes fire and hoards treasure on its own.

## Run it

Download `Bramble-windows.zip` from [Releases](https://github.com/SilenceOfTheLambdas/Bramble/releases),
unzip it and open `Bramble.exe`, which needs nothing else installed. Keep `hotkey.exe` beside it, or
Ctrl+Alt+B will not work. To make them from this project, see [Packaging](#packaging).

To run it from the project instead, you need [Godot 4.8](https://godotengine.org/). From this folder:

```powershell
& C:\Projects\Godot_v4.8-stable_win64.exe --path .
```

- **Left-click** the dragon to make it hop, or to wake it up.
- **Drag** the dragon to carry it about by the tail. Let go gently and it flies down; throw it and it
  hits the edge of the screen.
- **Left-click** the treasure to make the dragon come and defend it.
- **Right-click** the dragon, or click its icon in the system tray, for a menu: chaos (calm, mildly annoying or full menace), size, sound, watching videos, start with Windows, send away and quit.
- **Ctrl+Alt+B**, in any app, sends the dragon and its treasure away, or calls them back (Windows only).

Bramble has no taskbar button, only the tray icon, which Windows may tuck behind the small
arrow beside the clock. Before deleting the program, switch off "Start with Windows".

The menu settings and the treasure are remembered between runs.

To start with a particular activity (`idle`, `walk`, `sleep`, `fly`, `fire`, `fetch`, `nest`, `guard`, `steal` or `perch`), add `-- --state fly`. `sleep` plays the whole bedtime routine: a short wander, a circle on the spot, then curling up.

## Resting on windows

Bramble sometimes flies up and lies along the top of a window, with two legs hanging over the
edge. It picks windows with enough room, mostly ones you are not using, and never maximised,
full-screen or covered ones; it keeps off the minimise and close buttons. It rides along when you
move the window gently, and falls off if you yank, minimise, maximise or close it. Click it to
make it get up (Windows only). For this the helper only looks at where windows are.

## Dancing

When Spotify or YouTube Music is playing, or a YouTube video whose title or channel says it is
a song and that has a steady beat, Bramble dances where it is: drifting with its eyes shut to
slow songs and quiet openings, nodding and tapping to medium ones (from 90 beats a minute), and
spinning to fast ones (above 125). For medium and fast songs it sometimes does the cow dance
instead: kicking out both legs of one side for two bounces, then the other, turning as it swaps.
It dances in bursts with rests between (Windows 10 2004 or
later only).

To find the beat, the helper listens to the one app playing the music, never the microphone. The
sound is examined in memory and thrown away. "Dance to music" on the menu switches this off.
A song in a browser only counts while its tab is the one showing in its window.

## Watching videos

When YouTube or Twitch is playing in a window you can see, Bramble comes and sits with its back
to you to watch. It looks round at you now and then, and laughs, cheers or jumps, though it cannot
tell what is in the video. It wanders off when the video stops, or when you click it. When the
video is full screen, Bramble and its treasure go away until it is over; Ctrl+Alt+B calls them
back anyway (Windows only).

To notice a video, the helper asks Windows which apps are playing something, and checks their
window titles for "YouTube" or "Twitch". Titles are never kept, passed on or sent anywhere. "Watch
videos with me" on the menu switches all of this off.

## Pointer theft

On Full menace only, Bramble sometimes swoops in, grabs the mouse pointer and carries it a
short way. It lets go after 1.8 seconds, or at once if you shake the mouse or press a mouse
button. It never takes the pointer while a button is held or something is full screen, and
leaves it alone for at least 90 seconds afterwards (Windows only).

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
