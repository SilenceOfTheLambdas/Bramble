extends Node2D
## Bramble walks, waits, naps and flies around the screen in a small transparent window.
## The animations are pictures rendered from 3D models by tools/bake.py.

## Screen pixels per pixel of the rendered pictures, at normal size.
const NORMAL_SCALE := 0.36
## tools/shrink.gd makes the pictures at this scale, the largest size on the menu.
## Run it again after changing this.
const ART_SCALE := 0.45
const WALK_CYCLE := 1.0
const IDLE_CYCLE := 4.0
const FLAPS_PER_SECOND := 1.6
const BREATH_CYCLE := 3.6
## Window speed that matches the planted feet: 0.17 model units (190 picture
## pixels each) travelled in the 65% of a step that a foot is on the ground.
## In picture pixels: see _walk_speed.
const WALK_SPEED := 0.17 * 190.0 / (0.65 * WALK_CYCLE)
const FLY_SPEED := 120.0
const CLIMB_SPEED := 110.0
## Bramble glides this high until the wings are up, then lands.
const LANDING_HEIGHT := 26.0
const HOP_HEIGHT := 6.0
## On an errand Bramble trots, and flies if it is further than this.
const TROT := 1.7
const FAR := 280.0
## How much faster everything goes when the hoard needs defending.
const RUSH_TROT := 3.2
const RUSH_FLIGHT := 2.6
const RUSH_FLAPS := 1.6
const RUSH_MOVES := 1.8
## Sent away, Bramble shoots off upwards, so that it is gone within a few seconds.
const LEAVING_CLIMB := 5.0
## Stealing the pointer: how long Bramble chases it and then keeps it, in seconds, how
## fast it carries it, and how long it leaves the pointer alone afterwards.
const CHASE_SECONDS := 12.0
const KEEP_SECONDS := 1.8
const KEEP_SPEED := 170.0
const STEAL_REST := 90.0
## How close the mouth has to come, and how far the mouse has to be shaken to get away.
const GRAB_REACH := 22.0
const SHAKE := 220.0
## Dragging starts once the mouse has moved this far with the button down. It takes a
## flick to throw Bramble: this many pixels a second, over at least this distance, and
## still going at nearly that speed when let go. Raise THROW to make it harder.
const DRAG_FROM := 6.0
const THROW := 2200.0
const FLICK_LENGTH := 130.0
const THROWN_MOST := 3200.0
## The first is light, so that a throw reaches the edge of the screen.
const THROWN_GRAVITY := 650.0
const FALL_GRAVITY := 1900.0
## Points in the rendered pictures: where Bramble is held, the middle, and the wall it is flat on.
const GRIP := Vector2(289, 80)
const MIDDLE := Vector2(228, 220)
const WALL := Vector2(137, 247)
## How close to the middle of a tumble things are bumped into, in rendered pixels.
const TUMBLE_REACH := 155.0
## Clips in which the picture may turn or be squashed anywhere in the window.
const LOOSE := ["pickup", "held", "letgo", "tumble", "splat", "dazed"]
## Resting on a window: the pictures are drawn this much further right and higher up, in
## rendered pixels, to leave room for the legs below the edge (see tools/bake.py).
const PERCHED := ["settledown", "dangle", "slip"]
const PERCH_SHIFT := Vector2(22.8, 64.6)
## Keep clear of the buttons at the right of a title bar, and this high above the floor.
const PERCH_BUTTONS := 180
const PERCH_LOWEST := 110.0
## Moving the window faster than this, in pixels a second, shakes Bramble off.
const YANK := 1500.0
## Watching a video: how likely a reaction is each time round, for each level of chaos,
## how likely a look over the shoulder is, and how long before watching again, in seconds.
const REACTIONS := ["laugh", "fright", "cheer"]
const REACTION_CHANCE := [0.12, 0.2, 0.3]
const PEEK_CHANCE := 0.35
const VIDEO_REST := 45.0
## Dancing: one dance for slow music or no beat yet, one for medium and one for fast, and
## the movements up into each. They are played backwards on the way down.
const DANCES := ["drift", "nod", "spin"]
const DANCE_STEPS := ["cue", "bopdown", "spinup"]
## Beats a minute from which music counts as medium, and above which it counts as fast.
const MEDIUM_BPM := 90
const FAST_BPM := 125
## The length of the drifting loop in beats a minute, while there is no beat to keep to.
const NO_BEAT_BPM := 48.0
## For medium and fast music there is also the cow dance, reached from drifting. Each time
## Bramble starts dancing, this is the chance of doing that one. Its loop is longer.
const COW_CHANCE := 0.5
const COW_BEATS := 8
## Dancing goes in bursts, with a rest after each, in seconds, for each level of chaos.
const DANCE_BURST := [0.7, 1.0, 1.4]
const DANCE_REST := [80.0, 40.0, 15.0]
## How close counts as being there.
const NEAR := 16.0
## The corner that the hoard is in: 1 is right, -1 is left.
const AWAY_SECONDS := 2.0
## How many pictures to keep ready: more than the longest loop, so that loops load only once.
const PICTURES_KEPT := 80
## Frames a second while keeping still, and while sent away. Moving about, it is an even
## share of the screen's own rate, near 60.
const STILL_FPS := 30
const AWAY_FPS := 10
## Clips that are still enough for that, unless the window is moving.
const STILL := ["idle", "coiled", "dangle", "view"]

## How far the flames carry, where the mark they leave goes.
const FLAME_REACH := 78.0
## After the hoard is touched: how long he chases the pointer before giving up, and how long
## one blast of fire in the air lasts, and when in it the pointer catches.
const HUNT_SECONDS := 8.0
const BLOW_SECONDS := 1.3
const IGNITE_AT := 0.6

## Pouncing on a pointer left lying near Bramble. For each level of chaos: the chance each
## time it comes to rest, and the seconds between pounces. The pointer itself never moves.
const POUNCE_CHANCE := [0.0, 0.25, 0.85]
const POUNCE_REST := [INF, 90.0, 25.0]
const STILL_BEFORE_POUNCE := 1.2
## How often he overdoes it, and how far the pointer must dodge, in pixels, to make him.
const FUMBLE_CHANCE := 0.25
const DODGE := 30.0
const POUNCES := ["stalk", "spring", "fumble"]
## These pictures are drawn this far back from where the others are, in rendered pixels.
const POUNCE_BACK := 24.7
## His front paws land this far ahead of his middle, and this far below the pointer.
const PAWS := Vector2(79.0, 30.0)
## Where he is through each clip: [time, share of the way there, height of the arc in
## rendered pixels, share of the pointer's height]. Times are those in tools/bake.py.
const POUNCE_PATHS := {
	"stalk": [[0.0, 0.0, 0.0, 0.0], [0.1, 0.0, 0.0, 0.0], [0.36, 0.22, 0.0, 0.0], [0.54, 0.22, 0.0, 0.0]],
	"spring": [[0.54, 0.22, 0.0, 0.0], [0.57, 0.22, 0.0, 0.0], [0.64, 0.75, 62.0, 0.75], [0.7, 1.0, 0.0, 1.0],
		[0.87, 1.0, 0.0, 1.0], [0.93, 0.5, 55.0, 0.5], [1.0, 0.0, 0.0, 0.0]],
	"fumble": [[0.32, 0.22, 0.0, 0.0], [0.39, 0.22, 0.0, 0.0], [0.48, 0.55, 75.0, 0.6], [0.58, 0.95, 80.0, 1.0],
		[0.7, 1.35, 0.0, 0.0], [0.9, 1.35, 0.0, 0.0], [0.96, 0.6, 40.0, 0.0], [1.0, 0.0, 0.0, 0.0]],
}
## Squashed and stretched for a moment: [time, width, height].
const SQUASHES := {
	"spring": [[0.57, 1.06, 0.93], [0.61, 0.93, 1.08], [0.7, 1.1, 0.9]],
	"fumble": [[0.37, 1.07, 0.92], [0.42, 0.93, 1.09], [0.71, 1.12, 0.86]],
}
const LANDINGS := {"spring": 0.7, "fumble": 0.7}

## Stroking: the pointer going back and forth over Bramble with no button down. It takes this
## many changes of direction to begin, each after this much travel, and stops this long after
## the last one.
const STROKES := 3
const STROKE_TRAVEL := 12.0
const STROKE_LASTS := 1.0
## Stroking on for this long earns the roll over, then not again for a while.
const TREAT_AFTER := 4.5
const TREAT_REST := 60.0
## On Full menace, this much is too much.
const TOO_MUCH := 11.0
const SULK := 10.0
const MOST_SCORCHES := 3
## Before sleeping Bramble wanders a little, turns back, then circles on the spot.
const POTTER_SECONDS := 7.0

## Movements that play once, in seconds. Each joins two poses, so the pictures
## never jump: standing, mid-walk, mid-flight and curled up.
const ANTICS := ["sneeze", "dizzy", "toast"]
## How far a sneeze shoves him backwards, in the units of a rendered picture.
const RECOIL := 110.0
const MOVES := {
	"setoff": 0.5, "halt": 0.5, "halthalf": 0.5,
	"takeoff": 0.75, "land": 0.8,
	"turn": 1.2, "turnback": 1.2, "flyturn": 1.2, "flyturnback": 1.2,
	"circle": 2.6, "settle": 3.2, "fire": 2.2,
	"pickup": 0.22, "letgo": 0.3, "splat": 0.9, "dazed": 3.2,
	"settledown": 3.6, "slip": 2.3,
	"plonk": 2.0, "peek": 2.8, "laugh": 3.2, "fright": 3.0, "cheer": 2.6,
	"cue": 0.8, "bopdown": 1.1, "spinup": 0.6, "cowon": 0.5,
	"peton": 0.4, "rollon": 0.9,
	"stalk": 2.8, "spring": 1.7, "fumble": 2.4,
	"sneeze": 5.0, "dizzy": 5.0, "toast": 6.75,
}

## How many seconds each activity lasts (shortest, longest).
const DURATIONS := {
	"walk": Vector2(6, 14),
	"idle": Vector2(4, 8),
	"potter": Vector2(POTTER_SECONDS, POTTER_SECONDS),
	"circle": Vector2(0, 0),
	"sleep": Vector2(10, 20),
	"fly": Vector2(5, 9),
	"fire": Vector2(0, 0),
	"fetch": Vector2(0, 0),
	"guard": Vector2(0, 0),
	"hunt": Vector2(0, 0),
	"sneeze": Vector2(0, 0),
	"dizzy": Vector2(0, 0),
	"toast": Vector2(0, 0),
	"nest": Vector2(0, 0),
	"steal": Vector2(0, 0),
	"visit": Vector2(0, 0),
	"perch": Vector2(25, 50),
	"watch": Vector2(0, 0),
	"view": Vector2(120, 300),
	"dance": Vector2(20, 40),
	"pet": Vector2(600, 600),  # lasts as long as the stroking
	"pounce": Vector2(0, 0),
	"talk": Vector2(0, 0),
}

## What Bramble likes to do after walking or idling, for each level of chaos.
const HABITS := [
	{"walk": {"idle": 82, "fly": 13, "visit": 5, "perch": 12}, "idle": {"sneeze": 3, "dizzy": 3, "toast": 3, "walk": 60, "bed": 32, "fly": 8, "perch": 14}},
	{"walk": {"idle": 52, "fly": 25, "fire": 15, "visit": 8, "perch": 10}, "idle": {"sneeze": 5, "dizzy": 5, "toast": 5, "walk": 35, "bed": 17, "fly": 18, "fire": 15, "fetch": 15, "perch": 12}},
	{"walk": {"idle": 20, "fly": 30, "fire": 30, "steal": 10, "visit": 10, "perch": 8}, "idle": {"sneeze": 7, "dizzy": 7, "toast": 7, "walk": 15, "bed": 5, "fly": 20, "fire": 25, "fetch": 20, "steal": 15, "perch": 8}},
]
## How long the quiet activities last, against DURATIONS.
const PATIENCE := [1.6, 1.0, 0.5]

## How many pictures each animation has, and the ones loaded lately, oldest first.
var _counts := {}
var _pictures := {}
## Set by the size on the menu. "ratio" is against ART_SCALE, where distances were tuned.
var _ratio := 1.0
## Empty room on both sides of the picture, for the flames.
var _margin := 0.0
var _walk_speed := 0.0
var _menu := preload("res://src/system/menu.gd").new()
var _hotkey := preload("res://src/system/hotkey.gd").new()
var _voice := preload("res://src/speech/voice.gd").new()
var _tray: StatusIndicator
## Outlines and mouths as rendered, before scaling.
var _raw := {}
## Outline of each animation in screen pixels, facing left.
var _hulls := {}
## Where the mouth is in each picture, and a point ahead of it, by animation.
var _mouths := {}
var _sprite := Sprite2D.new()
var _flames := preload("res://src/effects/flames.gd").new()
var _antics := preload("res://src/effects/antics.gd").new()
const Scorch := preload("res://src/effects/scorch.gd")
var _scorches: Array[Window] = []
var _snores: Array[Label] = []
## Size of the picture; the window also has a margin on each side.
var _size := Vector2.ZERO
## Height of the soles below the top of the window.
var _floor := 0.0

## What Bramble wants to do, and for how much longer.
var _state := "walk"
var _state_left := 8.0
## What is playing: a loop (idle, walk, fly, coiled) or one of MOVES.
var _clip := "idle"
## How far through it is, from 0 to 1.
var _progress := 0.0
var _direction := -1
var _wants_turn := false
var _altitude := 0.0
var _landing_from := 0.0
var _cruise_altitude := 200.0
var _pace := 1.0
## Where an errand ("go") leads, which way to face there (0 is either), and what to do then.
var _target_x := 0.0
var _target_facing := 0
var _then := ""
var _coming_down := false
## Which edge Bramble leaves by to find treasure, and how long it stays away.
var _exit := 1
var _away_left := 0.0
var _loot := ""
## The pointer, while Bramble is after it or has it.
var _has_pointer := false
var _steal_left := 0.0
var _steal_rest := 20.0
var _pointer_put := Vector2i.ZERO
var _struggle := 0.0
var _loot_sprite := Sprite2D.new()
var _hoard := preload("res://src/hoard/hoard.gd").new()
var _screen := 0
## The screen with the treasure on it, and what to do on reaching another screen.
var _home := 0
var _after := ""
## The mouse button went down on Bramble here, and where the pointer has been since.
var _pressed := false
var _press_at := Vector2i.ZERO
var _trail: Array = []
## How far the pointer still is from the tail, just after grabbing.
var _slack := Vector2.ZERO
## While thrown: the middle of the picture on the screen, its speed, and what it has hit.
var _middle := Vector2.ZERO
var _speed := Vector2.ZERO
var _spin := 0.0
var _hits := 0
var _wall := Vector2i.ZERO
## How the picture is turned and squashed.
var _angle := 0.0
var _swing := 0.0
var _squash := 0.0
## The window Bramble is on or flying to: its name, edges, and how far along it to lie.
var _perch := {}
var _on_perch := false
## Where the window has been lately, to notice it being yanked away.
var _ride: Array = []
## Started with "--state perch": go as soon as there is somewhere to rest.
var _seeks_perch := false
## The video playing now: where its window is, and whether it is full screen.
var _video := {}
var _video_rest := 0.0
## A video has just started, so go and see.
var _is_curious := false
## Gone away because of a full-screen video, or called back in spite of it.
var _makes_way := false
var _stays_anyway := false
## The music playing now: its beats a minute (0 for none heard) and when a beat falls.
var _music := {}
var _dance_rest := 0.0
## Whether the step between two dances is going up or back down.
var _dance_up := true
## Whether this time it is the cow dance, and the chance of that (set by tests).
var _cow := false
var _cow_chance := COW_CHANCE
var _stars := preload("res://src/effects/stars.gd").new()
var _hearts := preload("res://src/effects/hearts.gd").new()
## How the stroking is going: where the pointer was, which way it was going, how far it has
## gone that way, and when it last turned back.
var _stroke_from := Vector2i.ZERO
var _stroke_way := Vector2.ZERO
var _stroke_travel := 0.0
var _strokes: Array[float] = []
var _stroked := false
var _petted := 0.0
var _treating := false
var _treat_rest := 0.0
var _sulk := 0.0
var _purr_rest := 0.0
var _huffing := false
var _hunt_left := 0.0
## How far through a blast in the air, or below zero when not blowing.
var _blow := -1.0
## The fire on your pointer, while there is one.
var _burn: Window = null
var _dust := preload("res://src/effects/dust.gd").new()
## Where the pointer last came to rest, for how long, and whether that chance has been taken.
var _rest_spot := Vector2i.ZERO
var _rested := 0.0
var _pounce_rest := 20.0
## A pounce under way: where it started from, where it aims, how high, and at what.
var _pounce_home := 0.0
var _pounce_goal := 0.0
var _pounce_height := 0.0
var _prey := Vector2i.ZERO
var _last_pounce_time := 0.0
## What he says about what you are doing, and the bubble it appears in.
var _chatter := preload("res://src/speech/chatter.gd").new()
var _bubble := preload("res://src/speech/bubble.gd").new()
var _events := preload("res://src/speech/events.gd").new()
var _words := ""
var _time := 0.0
var _hop := 0.0
var _x := 0.0
var _shape_key := ""
## When the window last moved.
var _moved_at := 0.0
var _snapshot_path := ""


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var is_snapshot := args.size() == 4 and args[0] == "--snapshot"
	_menu.watch_with(_hotkey)
	if not is_snapshot:
		_settle_in()
	_read_frames()
	_screen = get_window().current_screen
	_home = _screen
	add_child(_menu)
	add_child(_voice)
	_resize()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_sprite)
	add_child(_flames)
	add_child(_antics)
	_loot_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_loot_sprite)
	_add_snores()
	add_child(_stars)
	add_child(_hearts)
	add_child(_dust)
	_hearts.visible = false

	# "--snapshot <file> <progress> <clip>" saves one frame and quits.
	# "--state <activity>" starts Bramble off doing that.
	if is_snapshot:
		_snapshot_path = args[1]
		_progress = args[2].to_float()
		_clip = args[3]
		_state = "sleep" if _clip == "coiled" else "idle"
		if _clip == "fire":
			var until := _progress
			_progress = 0.0
			while _progress < until:
				_progress += 1.0 / 60.0 / MOVES["fire"]
				_breathe_fire(1.0 / 60.0)
		_hoard.free()
		_hotkey.free()
		_show()
		_save_snapshot()
		return

	# Draw only when something has changed.
	OS.low_processor_usage_mode = true
	var area := DisplayServer.screen_get_usable_rect(_screen)
	_x = area.end.x - _size.x - 40
	_place_window(Vector2i(int(_x - _margin), roundi(area.end.y - _floor)))
	_hoard.settle(area)
	_hotkey.pressed.connect(_on_hotkey)
	_hotkey.window_moved.connect(_on_window_moved)
	_hotkey.window_covered.connect(_on_window_covered)
	_hotkey.window_gone.connect(_on_window_gone)
	_hotkey.video_seen.connect(_on_video_seen)
	_hotkey.video_gone.connect(_on_video_gone)
	_hotkey.tell("videos on" if _menu.videos else "videos off")
	_hotkey.music_heard.connect(_on_music_heard)
	_hotkey.music_gone.connect(_on_music_gone)
	_hotkey.tell("music on" if _menu.dance else "music off")
	add_child(_chatter)
	add_child(_bubble)
	add_child(_events)
	_events.happened.connect(_on_event)
	_events.watch(_menu.chatter, _menu.projects)
	_hotkey.game_quit.connect(func() -> void:
		if _menu.chatter:
			_chatter.notice("quit"))
	_hotkey.tell("games " + ProjectSettings.globalize_path("user://games.txt"))
	_menu.game_marked.connect(func(game: bool) -> void:
		_hotkey.tell("mark game" if game else "mark other"))
	# It is a new window to Windows each time it appears.
	_bubble.appeared.connect(func() -> void:
		if DisplayServer.get_name() == "Windows":
			_hotkey.tell("through %d" % DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE, _bubble.get_window_id())))
	_hotkey.activity.connect(func(idle: int, program: int, game: bool, fills: bool, middle: Vector2i) -> void:
		if _menu.chatter:
			_chatter.heard(idle, program, game, fills, middle))
	_hotkey.tell("notice on" if _menu.chatter else "notice off")
	_hotkey.perches_known.connect(func() -> void:
		if _seeks_perch and _state == "idle" and _find_perches():
			_seeks_perch = false
			_start("perch"))
	_add_tray()
	_menu.away_chosen.connect(_on_hotkey)
	_menu.changed.connect(_on_menu_changed)
	_menu.quit_chosen.connect(get_tree().quit)
	_hoard.poked.connect(_on_hoard_poked)
	_hoard.moved.connect(_on_hoard_moved)
	_hoard.landed.connect(_voice.play.bind("clink"))
	_hoard.visibility_changed.connect(_stay_in_front)
	add_child(_hoard)
	_stay_in_front()
	if args.size() == 2 and args[0] == "--state" and args[1] in DURATIONS:
		# Asking for sleep shows the whole bedtime routine.
		_seeks_perch = args[1] == "perch"
		_start({"sleep": "potter", "perch": "idle"}.get(args[1], args[1]))
	_leave_standing()


## Does what should happen before the slow part of starting.
func _settle_in() -> void:
	_hotkey.settled.connect(_menu.show_hotkey)
	_hotkey.second.connect(get_tree().quit)
	_hotkey.called.connect(func() -> void:
		if _state in ["away", "leave"]:
			_on_hotkey())
	_hotkey.startup_known.connect(_menu.show_startup)
	_menu.startup_chosen.connect(func(on: bool) -> void: _hotkey.tell("startup on" if on else "startup off"))
	add_child(_hotkey)
	if DisplayServer.get_name() == "Windows":
		_hotkey.tell("hide %d" % DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE))
	if OS.has_feature("template"):  # not for a copy run from the project
		_hotkey.tell("single")
		_hotkey.tell("startup ask")


func _add_tray() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_STATUS_INDICATOR):
		return
	_tray = StatusIndicator.new()
	_tray.tooltip = "Bramble"
	_tray.icon = load("res://art/tray.png")
	_tray.pressed.connect(func(_button: int, at: Vector2i) -> void:
		if not _menu.has_just_closed():
			_open_menu(at))
	add_child(_tray)


func _open_menu(at: Vector2i) -> void:
	var screen := DisplayServer.get_screen_from_rect(Rect2(at, Vector2.ONE))
	_menu.open(at, DisplayServer.screen_get_usable_rect(maxi(screen, 0)), _state in ["away", "leave"])


func _read_frames() -> void:
	_raw = JSON.parse_string(FileAccess.get_file_as_string("res://art/small/frames.json"))
	for animation: String in _raw:
		_counts[animation] = int(_raw[animation].count)


## A picture of an animation. Loading one takes about a millisecond, and all of them would
## take up a few hundred megabytes, so only the latest are kept.
func _picture(animation: String, i: int) -> Texture2D:
	var path := "res://art/small/%s/%03d.png" % [animation, i]
	if path not in _pictures:
		if _pictures.size() >= PICTURES_KEPT:
			_pictures.erase(_pictures.keys()[0])
		_pictures[path] = load(path)
	return _pictures[path]


## Fits everything to the size on the menu, keeping Bramble's middle where it was.
func _resize() -> void:
	var art := NORMAL_SCALE * _menu.size_factor
	_ratio = art / ART_SCALE
	_margin = 130.0 * _ratio
	_walk_speed = WALK_SPEED * art
	var middle := _x + _size.x / 2.0
	_size = (_picture("idle", 0).get_size() * _ratio).round()
	_x = middle - _size.x / 2.0
	for animation: String in _raw:
		var hull := PackedVector2Array()
		for point: Array in _raw[animation].hull:
			hull.append(Vector2(point[0], point[1]) * art)
		_hulls[animation] = hull
		_mouths[animation] = []
		for spot: Array in _raw[animation].get("mouth", []):
			var spots := PackedVector2Array()
			for i in range(0, spot.size(), 2):
				spots.append(Vector2(spot[i], spot[i + 1]) * art)
			_mouths[animation].append(spots)
		# Curling up has one head position for all its pictures. Give every picture one:
		# reading past the end crashes the packaged program.
		while _mouths[animation] and _mouths[animation].size() < _counts[animation]:
			_mouths[animation].append(_mouths[animation][-1])
	_floor = _lowest("idle") - 5.0 * art
	_voice.pitch = 1.0 / sqrt(_menu.size_factor)
	_flames.scale = Vector2.ONE * _ratio
	_stars.scale = Vector2.ONE * art
	_dust.scale = Vector2.ONE * art
	_flames.put_out()
	_shape_key = ""
	# Legs that hang over the edge of a window need more room below.
	get_window().size = Vector2i(roundi(_size.x + 2.0 * _margin), ceili(_size.y + 30.0 * art))


func _on_menu_changed() -> void:
	if not is_equal_approx(_ratio, NORMAL_SCALE * _menu.size_factor / ART_SCALE):
		_resize()
	if _state == "steal":
		_start("fly")
	_hotkey.tell("videos on" if _menu.videos else "videos off")
	_hotkey.tell("music on" if _menu.dance else "music off")
	if not _menu.dance:
		_on_music_gone()
	_hotkey.tell("notice on" if _menu.chatter else "notice off")
	_events.watch(_menu.chatter, _menu.projects)
	if not _menu.chatter:
		_chatter.reset()
		if _state == "talk":
			_start("idle")


func _lowest(animation: String) -> float:
	var lowest := 0.0
	for point: Vector2 in _hulls[animation]:
		lowest = maxf(lowest, point.y)
	return lowest


func _process(delta: float) -> void:
	if _snapshot_path:
		return
	_set_frame_rate()
	_mind_scorches()
	if _state == "away":
		return
	_time += delta
	_hop = maxf(_hop - delta, 0.0)
	_steal_rest = maxf(_steal_rest - delta, 0.0)
	_video_rest = maxf(_video_rest - delta, 0.0)
	_dance_rest = maxf(_dance_rest - delta, 0.0)
	_notice_drag()
	_mind_petting(delta)
	_mind_pounce(delta)
	_mind_talk()
	_mind_video()
	var clip := _clip
	var before := _progress
	_play(delta)
	if _clip == clip:
		if (_clip != "coiled" or _state == "sleep") and (_clip != "dangle" or _state == "perch"):
			_voice.follow(_clip, before, _progress)
	elif clip in ["coiled", "dangle"]:
		_voice.stop("snore")
	_move(delta)
	if _clip == "fire":
		_breathe_fire(delta)
	elif _clip == "sneeze":
		_sneeze_fire(delta)
	elif _blow >= 0.0:
		_breathe_in_flight(delta)
	elif _huffing:  # a puff of smoke, for too much fuss
		_flames.advance(delta, _mouth()[0] / _ratio, _mouth()[1], 0.0)
		_huffing = not _flames.is_out()
	elif not _flames.is_out():
		_flames.put_out()
	_show()


## Leaves a mark at a point in Bramble's window, unless he is calm or something is full screen.
func _scorch(spot: Vector2) -> void:
	var at := Vector2(get_window().position) + spot
	if _snapshot_path or _menu.chaos == 0 or _hotkey.full or DisplayServer.get_screen_from_rect(Rect2(at, Vector2.ONE)) < 0:
		return
	if _scorches.size() >= MOST_SCORCHES:
		_scorches.pop_front().queue_free()
	var mark := Scorch.new()
	mark.pointer = _pointer
	mark.place(at, _ratio / 1.28)
	mark.tree_exiting.connect(func() -> void: _scorches.erase(mark))
	_scorches.append(mark)
	add_child(mark)
	if DisplayServer.get_name() == "Windows":
		_hotkey.tell("through %d" % DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE, mark.get_window_id()))
	_stay_in_front()


## Marks go when Bramble does, when he is calmed, and when anything takes the whole screen.
func _mind_scorches() -> void:
	if _state in ["away", "leave"] or _menu.chaos == 0 or _hotkey.full:
		for mark in _scorches:
			mark.queue_free()
		_scorches.clear()
	if _burn and (_state in ["away", "leave"] or _hotkey.full):
		_burn.queue_free()
		_burn = null
	_hotkey.watch_screen(_clip == "fire" or not _scorches.is_empty() or _state == "hunt" or _burn != null)


## Whether the pointer is being run back and forth over Bramble.
func _is_being_stroked() -> bool:
	var pointer := _pointer()
	var moved := Vector2(pointer - _stroke_from)
	_stroke_from = pointer
	var on_him := Geometry2D.is_point_in_polygon(Vector2(pointer - get_window().position), get_window().mouse_passthrough_polygon)
	if not on_him or _pressed or _menu.visible:
		_strokes.clear()
		_stroke_travel = 0.0
		return false
	if moved.length() >= 1.0:
		if moved.dot(_stroke_way) < 0.0:
			if _stroke_travel >= STROKE_TRAVEL:
				_strokes.append(_time)
			_stroke_travel = 0.0
		_stroke_way = moved.normalized()
		_stroke_travel += moved.length()
	while _strokes and _time - _strokes[0] > 2.0:
		_strokes.pop_front()
	if not _strokes or _time - _strokes[-1] > STROKE_LASTS:
		return false
	return _stroked or _strokes.size() >= STROKES


## Starts, keeps up and ends the fuss. Asleep, he only purrs.
func _mind_petting(delta: float) -> void:
	_treat_rest = maxf(_treat_rest - delta, 0.0)
	_purr_rest = maxf(_purr_rest - delta, 0.0)
	_sulk = maxf(_sulk - delta, 0.0)
	var was := _stroked
	var free := _sulk <= 0.0 and _state in ["walk", "idle", "potter", "pet", "sleep", "perch"]
	_stroked = free and _is_being_stroked()
	if not _stroked:
		if was and _treating:
			_treating = false
			_treat_rest = TREAT_REST
		_petted = 0.0
		if _state == "pet":
			_start("idle")
		return
	if _purr_rest <= 0.0:
		_voice.play("purr")
		_purr_rest = 1.15
	if _state in ["walk", "idle", "potter"] and _altitude <= 0.0 and not _on_perch and _clip in ["idle", "walk", "setoff", "halt", "halthalf"]:
		_start("pet")
	if _state != "pet" or _clip not in ["pet", "rollon", "roll"]:
		return
	_petted += delta
	if _petted >= TREAT_AFTER and _treat_rest <= 0.0:
		_treating = true
	if _menu.chaos == 2 and _petted >= TOO_MUCH:  # enough!
		_huff()
		_voice.play("growl")
		_treating = false
		_treat_rest = TREAT_REST
		_sulk = SULK
		_stroked = false
		_strokes.clear()
		_start("idle")


func _huff() -> void:
	var mouth := _mouth()
	_flames.smoke(mouth[0] / _ratio, mouth[1])
	_flames.smoke(mouth[0] / _ratio, mouth[1].rotated(-0.5))
	_huffing = true


func _on_event(moment: String) -> void:
	_chatter.notice(moment)
	if _snapshot_path or _state in ["away", "leave"] or _hotkey.full:
		return
	if moment == "pass" and not _hoard.away:
		_hoard.add("coin", _mouth_on_screen())
	elif moment == "fail" and _clip != "fire" and _blow < 0.0 and not _huffing:
		_huff()


## Stops to say what is waiting to be said, then follows him with the bubble.
func _mind_talk() -> void:
	if _state == "talk":
		if _words and _clip == "idle":
			_bubble.say(_words)
			_words = ""
			_voice.play("chirp")
		if _words:
			return  # still coming to a halt
		if not _bubble.is_speaking():
			_start("idle")
			return
		# Just above the snout, and not moving with his breathing.
		var mouth: Vector2 = _mouths["idle"][0][0]
		var at := Vector2(get_window().position) + Vector2((_size.x - mouth.x if _direction > 0 else mouth.x) + _margin, mouth.y - 52.0 * _ratio)
		_bubble.follow(at, DisplayServer.screen_get_usable_rect(_screen), _direction)
		return
	if not _menu.chatter or not _chatter.is_due(_menu.chaos):
		return
	if _state not in ["walk", "idle", "dance"] or _altitude > 0.0 or _on_perch or _loot or _pressed or _menu.visible:
		return
	# Not over something that takes the whole of his screen.
	if _chatter.fills and DisplayServer.get_screen_from_rect(Rect2(_chatter.middle, Vector2.ONE)) == _screen:
		return
	if _state == "dance":
		return  # after this dance
	_words = _chatter.take()
	_start("talk")


## Notices a pointer lying still within reach, and now and then goes for it.
func _mind_pounce(delta: float) -> void:
	_pounce_rest = maxf(_pounce_rest - delta, 0.0)
	var pointer := _pointer()
	if Vector2(pointer - _rest_spot).length() > 3.0:
		_rest_spot = pointer
		_rested = 0.0
		return
	var before := _rested
	_rested += delta
	if before >= STILL_BEFORE_POUNCE or _rested < STILL_BEFORE_POUNCE:
		return  # one chance each time it comes to rest
	if _state not in ["walk", "idle"] or _clip not in ["idle", "walk"] or _altitude > 0.0 or _on_perch or _loot:
		return
	if _pounce_rest > 0.0 or _menu.visible or _pressed or not _hotkey.can_watch() or not _is_prey(pointer):
		return
	if randf() < POUNCE_CHANCE[_menu.chaos]:
		_prey = pointer
		_start("pounce")  # the helper now says whether a button is held or something is full screen


## Whether the pointer is low enough, neither too close nor too far, with room to land.
func _is_prey(pointer: Vector2i) -> bool:
	var area := DisplayServer.screen_get_usable_rect(_screen)
	var height := area.end.y - pointer.y
	var away := absf(pointer.x - (_x + _size.x / 2.0))
	if not area.has_point(pointer) or height > _size.y * 0.8:
		return false
	var side := signf(pointer.x - (_x + _size.x / 2.0))
	var goal := _goal_for(pointer, side)
	return away > _size.x * 0.55 and away < _size.x * 1.6 and goal >= area.position.x and goal <= area.end.x - _size.x


## Where his window goes for his paws to land on the pointer.
func _goal_for(pointer: Vector2i, facing: float) -> float:
	return pointer.x - _size.x / 2.0 - facing * PAWS.x * NORMAL_SCALE * _menu.size_factor


func _is_behind(pointer: Vector2i) -> bool:
	return (pointer.x - (_x + _size.x / 2.0)) * _direction < 0.0


## From standing and facing it, the start of the creep.
func _begin_stalk() -> void:
	var pointer := _pointer()
	if not _is_prey(pointer):
		_start("idle")
		_begin("idle")
		return
	var area := DisplayServer.screen_get_usable_rect(_screen)
	var art: float = NORMAL_SCALE * _menu.size_factor
	_prey = pointer
	_pounce_home = _x
	_pounce_goal = _goal_for(pointer, _direction)
	_pounce_height = clampf(area.end.y - pointer.y - PAWS.y * art, 0.0, 200.0 * art)
	_begin("stalk")


## The time in tools/bake.py that a pounce clip is at.
func _pounce_time(clip: String, progress: float) -> float:
	if clip == "spring":
		return lerpf(0.54, 1.0, progress)
	if clip == "fumble":
		return lerpf(0.32, 1.0, progress)
	var i: float = progress * (_counts["stalk"] - 1)
	return 0.36 * i / 23.0 if i <= 23.0 else 0.36 + 0.18 * (i - 23.0) / (_counts["stalk"] - 24)


## Moves the window through a pounce.
func _pounce_along() -> void:
	var area := DisplayServer.screen_get_usable_rect(_screen)
	var t := _pounce_time(_clip, _progress)
	var keys: Array = POUNCE_PATHS[_clip]
	var at: Array = keys[-1]
	for i in range(1, keys.size()):
		var a: Array = keys[i - 1]
		var b: Array = keys[i]
		if t <= b[0]:
			var u := clampf((t - a[0]) / (b[0] - a[0]), 0.0, 1.0)
			var high: float = b[2] + b[3]
			var rising: bool = high > a[2] + a[3]
			var lift := 1.0 - (1.0 - u) * (1.0 - u) if rising else u * u
			at = [t, lerpf(a[1], b[1], smoothstep(0.0, 1.0, u)), lerpf(a[2], b[2], lift), lerpf(a[3], b[3], lift)]
			break
	_x = clampf(_pounce_home + (_pounce_goal - _pounce_home) * at[1], area.position.x, area.end.x - _size.x)
	_altitude = at[2] * NORMAL_SCALE * _menu.size_factor + at[3] * _pounce_height
	_place_window(Vector2i(roundi(_x - _margin), roundi(area.end.y - _floor - _altitude)))


## How far a pounce picture is drawn to bring it into line with the rest.
func _pounce_shift(mirrored: bool) -> Vector2:
	return Vector2((1.0 if mirrored else -1.0) * POUNCE_BACK * NORMAL_SCALE * _menu.size_factor, 0.0)


func _squashed(clip: String, t: float) -> Vector2:
	for squash: Array in SQUASHES.get(clip, []):
		var off: float = absf(t - squash[0]) / 0.035
		if off < 1.0:
			return Vector2.ONE.lerp(Vector2(squash[1], squash[2]), 1.0 - off * off)
	return Vector2.ONE


## Moving the window is slow, even to where it already is.
func _place_window(at: Vector2i) -> void:
	if at != get_window().position:
		get_window().position = at
		_moved_at = _time


## Draws often only while it shows.
func _set_frame_rate() -> void:
	var rate := STILL_FPS
	if _pressed or _burn or _state in ["held", "thrown"]:
		rate = 0  # as often as the screen does
	elif _menu.visible or (_state != "away" and (_clip not in STILL or _hop > 0.0 or _time - _moved_at < 0.5)):
		var screen := DisplayServer.screen_get_refresh_rate(_screen)
		rate = roundi(screen / maxf(roundf(screen / 60.0), 1.0)) if screen > 0.0 else 60
	elif _state == "away":
		rate = AWAY_FPS
	if Engine.max_fps != rate:
		Engine.max_fps = rate


## Among windows that are always on top, the last one set to be so is in front.
func _stay_in_front() -> void:
	get_window().always_on_top = false
	get_window().always_on_top = true


## The mouth in the window, and which way it points.
func _mouth() -> Array[Vector2]:
	var picked := _pick()
	var spot: PackedVector2Array = _mouths[picked[0]][picked[1]]
	var at := spot[0]
	var heading := (spot[1] - spot[0]).normalized()
	if picked[2]:
		at.x = _size.x - at.x
		heading.x = -heading.x
	return [at + Vector2(_margin, 0), heading]


## Blows flames from the mouth, which moves with the pictures, then a little smoke.
func _breathe_fire(delta: float) -> void:
	var mouth := _mouth()
	var from := mouth[0] / _ratio
	var heading := mouth[1]
	if _state == "blast":  # aim at the cursor, as far as the neck allows
		var cursor := Vector2(_pointer() - get_window().position)
		heading = heading.rotated(clampf(heading.angle_to(cursor - mouth[0]), -0.7, 0.7))
		if heading.y > 0.5:  # any steeper and the flames would go through the floor
			heading = Vector2(signf(heading.x) * sqrt(0.75), 0.5)
	var strength := smoothstep(0.37, 0.44, _progress) * smoothstep(0.74, 0.68, _progress)
	_flames.advance(delta, from, heading, strength)
	var before := _progress - delta / MOVES["fire"]
	if before < 0.55 and _progress >= 0.55:
		_scorch(mouth[0] + heading * FLAME_REACH * _ratio)
	for at: float in [0.76, 0.79, 0.82]:
		if before < at and _progress >= at:
			_flames.smoke(from, heading)


## The sneeze comes out as a burst of flame.
func _sneeze_fire(delta: float) -> void:
	var mouth := _mouth()
	var strength := smoothstep(0.59, 0.61, _progress) * smoothstep(0.75, 0.7, _progress)
	_flames.advance(delta, mouth[0] / _ratio, mouth[1], strength)


## Fire from the air, aimed at the pointer.
func _breathe_in_flight(delta: float) -> void:
	var mouth := _mouth()
	var aim := Vector2(_pointer() - get_window().position) - mouth[0]
	var heading := mouth[1].rotated(clampf(mouth[1].angle_to(aim), -0.9, 0.9))
	var strength := 1.0 if _blow > 0.1 and _blow < 1.0 else 0.0
	_flames.advance(delta, mouth[0] / _ratio, heading, strength)


func _set_alight() -> void:
	_burn = preload("res://src/effects/burn.gd").new()
	_burn.pointer = _pointer
	_burn.start(_menu.size_factor)
	var burn := _burn
	burn.tree_exiting.connect(func() -> void:
		if _burn == burn:
			_burn = null)
	add_child(burn)
	if DisplayServer.get_name() == "Windows":
		_hotkey.tell("through %d" % DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE, burn.get_window_id()))
	_voice.play("chirp")


## Flies after the pointer and, once just short of it, breathes fire. Returns the speed.
func _hunt(delta: float) -> float:
	var area := DisplayServer.screen_get_usable_rect(_screen)
	var pointer := _pointer()
	var mouth := _mouth_on_screen()
	var reach := FLAME_REACH * _ratio
	_cruise_altitude = clampf(_height_to_reach(pointer.y), 5.0, area.size.y - _size.y)
	if _clip != "fly" and _clip != "flyturn" and _clip != "flyturnback":
		return 60.0
	var ahead := (pointer.x - mouth.x) * _direction
	var below := pointer.y - mouth.y
	if _blow >= 0.0:
		_blow += delta
		if not _burn and _blow >= IGNITE_AT and mouth.distance_to(pointer) < reach * 1.6:
			_set_alight()
		if _blow >= BLOW_SECONDS:
			_blow = -1.0
			if _burn:  # got you
				_start("fly")
				return _fly_speed()
	else:
		_hunt_left -= delta
		if _hunt_left <= 0.0 or _menu.visible or _hotkey.full:
			_voice.play("growl")  # it got away
			_start("fly")
			return _fly_speed()
		if _clip == "fly" and ahead > 0.0 and ahead < reach and below > -reach * 0.6 and below < reach * 1.2:
			_blow = 0.0
			_huffing = true  # the last of the flames burn out by themselves
			_voice.play("roar")
	# Turning puts the mouth at the other end, so only turn for a pointer beyond that.
	_wants_turn = _blow < 0.0 and ahead < -absf(_size.x - 2.0 * _mouths["fly"][0][0].x) - 20.0
	# Stop short of it, so that the flames have room.
	var short := ahead - reach * 0.6
	if short > 0.0 and absf(below) > 60.0:
		short = maxf(short - 80.0, 0.0)  # get level with it first
	return clampf(short * 3.0, -90.0, _fly_speed())


## Somebody touched the treasure, or the pointer is there for the taking.
func _rushing() -> bool:
	return _state == "hunt" or (_state == "steal" and not _has_pointer) or (_state == "visit" and _after in ["guard", "hunt"]) or _state == "leave" or (_state == "go" and _then == "blast") or (_state == "blast" and _clip != "fire")


func _fly_speed() -> float:
	return FLY_SPEED * (RUSH_FLIGHT if _rushing() else 1.0)


func _climb_speed() -> float:
	if _state == "leave":
		return CLIMB_SPEED * LEAVING_CLIMB
	return CLIMB_SPEED * (RUSH_FLIGHT if _rushing() else 1.0)


## Moves the current clip on. Changes happen only where the pictures match.
func _play(delta: float) -> void:
	if _state != "held" and _clip == {"potter": "walk", "sleep": "coiled", "perch": "dangle"}.get(_state, _state):
		_state_left -= delta
		if _state == "potter" and _state_left < POTTER_SECONDS * 0.45 and _state_left + delta >= POTTER_SECONDS * 0.45:
			_wants_turn = true
		if _state_left <= 0.0:
			_start(_next_state())

	if _state == "dance" and (_clip in DANCES or _clip == "cow"):
		_state_left -= delta
		if _state_left <= 0.0:
			_start(_next_state())

	var before := _progress
	if _clip in DANCES or _clip == "cow":
		_dance(delta)
		return
	if _clip in MOVES:
		var pace := 1.0
		if _clip == "settle" and _state != "sleep":
			pace = -1.3  # getting up again
		elif _clip == "settledown" and _state != "perch":
			pace = -2.0
		elif _clip == "plonk" and _state != "view":
			pace = -1.3
		elif (_clip in DANCE_STEPS or _clip == "cowon") and not _dance_up:
			pace = -1.0
		elif _clip == "peton" and _state != "pet":
			pace = -1.0
		elif _clip == "rollon" and not (_state == "pet" and _treating):
			pace = -1.3  # back onto his feet
		elif _clip == "stalk" and _state != "pounce":
			pace = -2.5  # thinks better of it
		elif _clip in ["spring", "fumble"] and _state != "pounce":
			pace = 1.8
		elif _clip == "circle" and _state not in ["circle", "sleep"]:
			pace = 2.0  # woken while circling: hurry round
		if _rushing():
			pace *= RUSH_MOVES
		_progress += delta * pace / MOVES[_clip]
		if _progress >= 1.0 or _progress <= 0.0:
			_finish(_progress >= 1.0)
		return

	_pace = move_toward(_pace, (RUSH_TROT if _rushing() else TROT) if _state == "go" else 1.0, delta * (6.0 if _rushing() else 1.5))
	var pace := 1.0
	if _clip == "walk":
		pace = _pace
	elif _clip == "fly" and _rushing():
		pace = RUSH_FLAPS
	elif _clip == "view" and _state != "view":
		pace = 3.0  # get to where the pictures match
	elif _clip == "idle" and _state in ["pet", "pounce"]:
		pace = 5.0  # get to where the pictures match
	elif _clip in ["pet", "roll"] and _state != "pet":
		pace = 2.5
	_progress += delta * pace / {"pet": 1.6, "roll": 1.5, "idle": IDLE_CYCLE, "walk": WALK_CYCLE, "fly": 1.0 / FLAPS_PER_SECOND, "coiled": BREATH_CYCLE, "dangle": 4.2, "view": 5.0, "held": 0.9, "tumble": 0.5}[_clip]
	var wrapped := _progress >= 1.0
	_progress = fposmod(_progress, 1.0)
	match _clip:
		"idle":
			if _state == "pet":
				if wrapped or (before < 0.5 and _progress >= 0.5):
					_leave_standing()
			elif wrapped and _state != "idle":
				_leave_standing()
		"pet":  # the rubbing is level half way round as well as at the start
			var level := wrapped or (before < 0.5 and _progress >= 0.5)
			if level and _state != "pet":
				_begin("peton", 1.0)
			elif wrapped and _treating:
				_begin("rollon")
		"roll":
			if wrapped and not (_state == "pet" and _treating):
				_begin("rollon", 1.0)
		"coiled":
			if _state != "sleep":  # the breathing is slight enough to wake at any point
				_begin("settle", 1.0)
		"view":
			if _state != "view":
				if wrapped or _rushing():
					_begin("plonk", 1.0)
			elif wrapped:
				var roll: float = randf() - REACTION_CHANCE[_menu.chaos]
				if roll < 0.0:
					_begin(REACTIONS.pick_random())
				elif roll < PEEK_CHANCE:
					_begin("peek")
		"dangle":
			if _state != "perch":
				_begin("settledown", 1.0)
		"walk":
			if wrapped or (before < 0.5 and _progress >= 0.5):
				_step_taken(0.0 if wrapped else 0.5)
		"fly":
			if wrapped and _wants_turn:
				_begin_turn()
			elif wrapped and _state == "perch" and _is_over_perch():
				_on_perch = true
				_ride = []
				_landing_from = _altitude - _perch_height()
				_begin("land")
			elif wrapped and not _stays_up() and _altitude <= LANDING_HEIGHT:
				_landing_from = _altitude
				_begin("land")


func _begin(clip: String, progress := 0.0) -> void:
	_clip = clip
	_progress = progress


func _begin_turn() -> void:
	_wants_turn = false
	_begin(("flyturn" if _clip == "fly" else "turn") + ("back" if _direction > 0 else ""))
	_direction = -_direction


func _leave_standing() -> void:
	if _on_perch:
		if _state == "perch":
			_begin("settledown")
		else:  # everything else happens on the ground, so fly down first
			_forget_perch()
			_begin("takeoff")
		return
	match _state:
		"talk":
			_begin("idle")
		"pounce":
			if _is_behind(_pointer()):
				_begin("setoff")
			else:
				_begin_stalk()
		"pet":
			_begin("peton")
		"fly":
			_begin("takeoff")
		"sleep":
			_begin("settle")
		"view":
			_begin("plonk")
		"dance":
			_dance_up = true
			_begin("cue")
		"fire", "blast":
			_begin("fire")
		"sneeze", "dizzy", "toast":
			_begin(_state)
		"fetch", "leave", "steal", "visit", "perch", "hunt":
			_begin("takeoff")
		"drop":
			_hoard.add(_loot, Vector2(get_window().position) + _loot_sprite.position)
			_loot = ""
			_start("idle")
			_begin("idle")
		"go":
			var distance := absf(_target_x - _x)
			if distance > FAR:
				_coming_down = false
				_begin("takeoff")
			elif distance <= NEAR and _target_facing in [0, _direction]:
				_start(_then)
				_leave_standing()
			else:
				_begin("setoff")
		"idle":
			_begin("idle")
		_:
			_begin("setoff")


## Called each half cycle of the walk, when one of the back feet lifts.
func _step_taken(phase: float) -> void:
	if _state == "go":
		var ahead := (_target_x - _x) * _direction
		if absf(ahead) <= NEAR and _target_facing in [0, _direction]:
			_start(_then)
		else:
			_wants_turn = ahead < -NEAR or absf(ahead) <= NEAR
	if _state == "pounce":  # turn round to it first, then stop
		_wants_turn = _is_behind(_pointer())
	# Mirrored pictures swap the near and far legs, which puts them half a cycle out.
	if phase == (0.0 if _direction < 0 else 0.5):
		if _wants_turn:
			_begin_turn()
			return
		if _state == "circle":
			_begin("circle")
			return
	if _state == "pounce" and _wants_turn:
		return  # walk on until the step it turns on
	var too_far := _state == "go" and absf(_target_x - _x) > FAR
	if too_far or _state not in ["walk", "potter", "circle", "go"]:
		_begin("halthalf" if phase == 0.5 else "halt")


func _finish(at_end: bool) -> void:
	# Where the walk carries on from after turning or circling.
	var phase := 0.0 if _direction < 0 else 0.5
	match _clip:
		"setoff":
			_begin("walk")
		"takeoff":
			_begin("fly", 0.4)
		"flyturn", "flyturnback":
			_begin("fly")
		"turn", "turnback":
			_begin("walk", phase)
			if _state in ["go", "pounce"]:
				_step_taken(phase)
		"circle":
			if _state == "circle":
				_start("sleep")
			_begin("walk", phase)
			_step_taken(phase)
		"fire":
			if _state in ["fire", "blast"]:
				_start("idle")
			_leave_standing()
		"settle":
			if at_end:
				_begin("coiled")
			else:
				_leave_standing()
		"settledown":
			if at_end:
				_begin("dangle")
			else:
				_leave_standing()
		"slip":
			_fall_off()
		"plonk":
			if at_end:
				_begin("view")
			else:
				_leave_standing()
		"peek", "laugh", "fright", "cheer":
			_begin("view")
		"cue", "bopdown", "spinup":
			# The level reached: this step's dance, or the one below after going back down.
			var level := DANCE_STEPS.find(_clip) - (0 if at_end else 1)
			if level < 0:
				_leave_standing()
			else:
				_next_dance_step(level)
		"cowon":
			if at_end:
				_begin("cow")
			else:
				_next_dance_step(0)
		"stalk":
			# A button held down or a full screen calls it off. A pointer that has moved
			# makes him go for where it was, and miss.
			if _state == "pounce" and at_end and not _hotkey.busy:
				var dodged := Vector2(_pointer() - _prey).length() > DODGE
				_begin("fumble" if dodged or randf() < FUMBLE_CHANCE else "spring")
			else:
				if _state == "pounce":
					_start("idle")
				_leave_standing()
		"spring", "fumble":
			if _state == "pounce":
				_start("idle")
			_leave_standing()
		"peton":
			if at_end:
				_begin("pet")
			else:
				_leave_standing()
		"rollon":
			_begin("roll" if at_end else "pet")
		"pickup":
			_begin("held")
		"letgo":
			_begin("fly")
		"splat":  # peel off and drop
			_begin("tumble")
			_speed = Vector2(-_wall) * 110.0
			_spin = signf(_spin) * 4.0
			_middle -= Vector2(_wall) * 0.3 * _reach()
		"dazed":
			_start("deliver" if _loot else "idle")
			_leave_standing()
		_:  # halted or landed
			_leave_standing()


func _move(delta: float) -> void:
	if _state == "held":
		_hang(delta)
		return
	if _clip == "slip":  # hanging in the air for a moment
		_place_window(Vector2i(roundi(_x - _margin), roundi(DisplayServer.screen_get_usable_rect(_screen).end.y - _floor - _altitude)))
		return
	if _on_perch:
		_ride_along(delta)
		return
	if _state == "thrown" and _clip != "dazed":
		_hurtle(delta)
		return
	_angle = move_toward(_angle, 0.0, delta * 5.0)
	_squash = move_toward(_squash, 0.0, delta * 2.5)
	if _clip in POUNCES:
		# A click while he has it pinned sends him off it at once.
		if _clip == "spring" and _hotkey.busy and _pounce_time(_clip, _progress) > 0.7 and _pounce_time(_clip, _progress) < 0.87:
			_progress = inverse_lerp(0.54, 1.0, 0.87)
		_pounce_along()
		return
	var area := DisplayServer.screen_get_usable_rect(_screen)
	var window := get_window()
	var speed := 0.0
	var heading := float(_direction)
	match _clip:
		"sneeze":  # shoved back, fast and then slowing
			var u := clampf(inverse_lerp(0.58, 0.72, _progress), 0.0, 1.0)
			speed = -RECOIL * NORMAL_SCALE * _menu.size_factor * 6.0 * u * (1.0 - u) / (0.14 * MOVES["sneeze"])
		"walk":
			speed = _walk_speed * _pace
		"setoff":
			speed = _walk_speed * smoothstep(0.0, 1.0, _progress)
		"halt", "halthalf":
			speed = _walk_speed * smoothstep(1.0, 0.0, _progress)
		"takeoff":
			var off := smoothstep(0.55, 1.0, _progress)
			speed = _fly_speed() * off
			_altitude += _climb_speed() * off * delta
		"land":
			speed = _fly_speed() * smoothstep(0.5, 0.0, _progress)
			_altitude = _landing_from * smoothstep(0.4, 0.0, _progress)
		"turn", "turnback", "flyturn", "flyturnback":
			# The window follows the curve: slowing, then setting off back.
			speed = _fly_speed() if _clip.begins_with("fly") else _walk_speed
			heading = -_direction * cos(PI * lerpf(_progress, smoothstep(0.0, 1.0, _progress), 0.6))
	if _clip.begins_with("fly"):
		speed = _fly_speed()
		if _state == "steal":
			speed = _swoop(delta)
		elif _state == "hunt":
			speed = _hunt(delta)
		elif _state == "perch":
			speed = _approach_perch()
		var target := _cruise_altitude if _stays_up() else LANDING_HEIGHT * 0.9
		_altitude = move_toward(_altitude, target, _climb_speed() * delta)

	var left_edge := area.position.x
	var right_edge := area.end.x - _size.x
	var inside := _x >= left_edge and _x <= right_edge
	if _state == "fetch" and not inside and _clip == "fly" and _is_out_of_sight():
		_away_left -= delta
		if _away_left <= 0.0:
			_come_back_with_loot()
	else:
		_x += heading * speed * delta

	# Turning waits for the right moment in the step or wingbeat, so ask early.
	var ahead := (_x - left_edge) if _direction < 0 else (right_edge - _x)
	if _state == "fetch" or (_state == "leave" and _exit):
		_wants_turn = _direction != _exit
	elif _state == "visit":
		_wants_turn = _direction != _exit
		if _clip == "fly":
			_cross_over()
			area = DisplayServer.screen_get_usable_rect(_screen)
	elif _state == "go":
		if _clip == "fly":
			_wants_turn = inside and (_target_x - _x) * _direction < -40.0
	elif _state in ["steal", "perch", "hunt"]:
		pass  # _swoop and _approach_perch decide
	elif _clip == "walk" and ahead < _walk_speed * (WALK_CYCLE + 0.4):
		_wants_turn = true
	elif _clip == "fly" and ahead < FLY_SPEED * (1.0 / FLAPS_PER_SECOND + 0.4):
		_wants_turn = true
	if inside and _state not in ["fetch", "visit"] and not (_state == "leave" and _exit):
		_x = clampf(_x, left_edge, right_edge)
	if _state == "leave" and _clip.begins_with("fly") and _is_gone():
		_vanish()
		return
	_place_window(Vector2i(roundi(_x - _margin), roundi(area.end.y - _floor - _altitude)))
	if _has_pointer:
		_pointer_put = Vector2i(_mouth_on_screen())
		_put_pointer(_pointer_put)


## Chases the pointer and carries it off a short way. Returns the speed, which is
## below zero to hover backwards.
func _swoop(delta: float) -> float:
	_steal_left -= delta
	var area := DisplayServer.screen_get_usable_rect(_screen)
	var pointer := _pointer()
	if _has_pointer:
		# Anywhere the pointer went by itself is somebody pulling at it.
		_struggle = maxf(_struggle - 400.0 * delta, 0.0) + Vector2(pointer - _pointer_put).length()
		var room := (_x - area.position.x) if _direction < 0 else (area.end.x - _size.x - _x)
		if _steal_left <= 0.0 or _struggle > SHAKE or _hotkey.busy or _menu.visible or room < 20.0:
			_start("fly")
		return KEEP_SPEED

	if _steal_left <= 0.0 or _menu.visible or not area.has_point(pointer):
		_start("fly")
		return _fly_speed()
	var mouth := _mouth_on_screen()
	_cruise_altitude = clampf(_height_to_reach(pointer.y), 5.0, area.size.y - _size.y)
	if _clip != "fly":
		return 60.0
	if mouth.distance_to(pointer) < GRAB_REACH * maxf(_ratio, 0.8) and not _hotkey.busy:
		_has_pointer = true
		_steal_left = KEEP_SECONDS
		_struggle = 0.0
		_pointer_put = pointer
		_cruise_altitude = minf(_altitude + 70.0, area.size.y - _size.y)
		_voice.play("chirp")
		return KEEP_SPEED
	var ahead := (pointer.x - mouth.x) * _direction
	# Turning puts the mouth at the other end, so only turn for a pointer beyond that.
	_wants_turn = ahead < -absf(_size.x - 2.0 * _mouths["fly"][0][0].x) - 20.0
	if ahead > 0.0 and absf(pointer.y - mouth.y) > 60.0:
		ahead = maxf(ahead - 80.0, 0.0)  # get level with it first
	return clampf(ahead * 3.0, -90.0, _fly_speed())


func _mouth_on_screen() -> Vector2:
	return Vector2(get_window().position) + _mouth()[0]


## How high to fly for the mouth to be level with this point on the screen.
func _height_to_reach(y: float) -> float:
	var area := DisplayServer.screen_get_usable_rect(_screen)
	return area.end.y - _floor + _mouths["fly"][0][0].y - y


func _can_steal() -> bool:
	var pointer := _pointer()
	return (_steal_rest <= 0.0 and _hotkey.can_watch() and not _menu.visible
		and DisplayServer.screen_get_usable_rect(_screen).has_point(pointer) and _height_to_reach(pointer.y) > -10.0)


func _pointer() -> Vector2i:
	return DisplayServer.mouse_get_position()


func _put_pointer(at: Vector2i) -> void:
	# Godot counts from whichever of our windows was used last, so check and correct.
	var local := at - get_window().position
	DisplayServer.warp_mouse(local)
	var off := at - DisplayServer.mouse_get_position()
	if off != Vector2i.ZERO:
		DisplayServer.warp_mouse(local + off)


## Whether Bramble keeps its height, or comes down to land.
func _stays_up() -> bool:
	if _state == "go" and not _coming_down:
		var area := DisplayServer.screen_get_usable_rect(_screen)
		var ahead := (_target_x - _x) * _direction
		var inside := _x >= area.position.x and _x <= area.end.x - _size.x
		var run := _altitude * FLY_SPEED / CLIMB_SPEED + (150.0 if _rushing() else 90.0)
		_coming_down = inside and (absf(ahead) < 200.0 or (ahead > 0.0 and ahead < run))
	return _state in ["fly", "fetch", "leave", "steal", "visit", "perch", "hunt"] or (_state == "go" and not _coming_down)


func _is_out_of_sight() -> bool:
	var area := DisplayServer.screen_get_usable_rect(_screen)
	return _x < area.position.x - _size.x - 20.0 or _x > area.end.x + 20.0


## Sends Bramble and the treasure away, or calls them back.
func _on_hotkey() -> void:
	if _state in ["held", "thrown"]:
		return
	_stays_anyway = _makes_way
	_makes_way = false
	match _state:
		"away":
			_menu.hide()
			_come_back()
		"leave":  # changed your mind
			_menu.hide()
			_hoard.away = false
			_start("fly")
		_:
			_menu.hide()
			_hoard.away = true
			_start("leave")
			var edges := _free_edges()
			_exit = 0
			if edges:
				_exit = _direction if _direction in edges else edges[0]
			# Right off the top, unless there is another screen up there.
			var area := DisplayServer.screen_get_usable_rect(_screen)
			_cruise_altitude = area.size.y + (100.0 if _is_top_free() else -_size.y)


func _is_top_free() -> bool:
	var area := DisplayServer.screen_get_usable_rect(_screen)
	return _is_clear(Rect2i(area.position.x, area.position.y - 210, area.size.x, 200))


func _is_gone() -> bool:
	return _is_out_of_sight() or _altitude >= _cruise_altitude and (_is_top_free() or _exit == 0)


func _vanish() -> void:
	_state = "away"
	_sprite.visible = false
	_loot_sprite.visible = false
	var area := DisplayServer.screen_get_usable_rect(_screen)
	_place_window(area.position - get_window().size - Vector2i(50, 50))


func _come_back() -> void:
	var area := DisplayServer.screen_get_usable_rect(_screen)
	var edges := _free_edges()
	var side: int = edges.pick_random() if edges else _hoard.side()
	_x = area.position.x - _size.x - 20.0 if side < 0 else area.end.x + 20.0
	if not edges:
		_x = clampf(_x, area.position.x, area.end.x - _size.x)
	_direction = -side
	_altitude = 200.0
	_sprite.visible = true
	_hoard.away = false
	_begin("fly")
	if _loot:  # it was carrying something when it was sent away
		_start("deliver")
	else:
		_go(randf_range(area.position.x + 250.0, area.end.x - _size.x - 250.0), 0, "idle")
	_cruise_altitude = 200.0


## The screen edges with no other screen beyond them, where Bramble can vanish.
func _free_edges() -> Array[int]:
	var area := DisplayServer.screen_get_usable_rect(_screen)
	var free: Array[int] = []
	for side: int in [-1, 1]:
		var beyond := Rect2i(area.end.x + 10 if side > 0 else area.position.x - 210, area.position.y, 200, area.size.y)
		if _is_clear(beyond):
			free.append(side)
	return free


## The screen next to this one on a side, or -1.
func _neighbour(side: int) -> int:
	var area := DisplayServer.screen_get_usable_rect(_screen)
	var beyond := Rect2i(area.end.x + 10 if side > 0 else area.position.x - 210, area.position.y, 200, area.size.y)
	for other in DisplayServer.get_screen_count():
		if other != _screen and beyond.intersects(DisplayServer.screen_get_usable_rect(other)):
			return other
	return -1


## Which side to leave by for the screen with the treasure, or with the video when that is
## the errand, or 0 if there is no way.
func _way_there() -> int:
	var goal := _video_screen() if _after == "watch" else _home
	var there := DisplayServer.screen_get_usable_rect(goal).get_center().x
	var side := signi(there - DisplayServer.screen_get_usable_rect(_screen).get_center().x)
	return side if side and _neighbour(side) >= 0 else 0


## Flies from one screen to the next, at a height that both of them have.
func _cross_over() -> void:
	var here := DisplayServer.screen_get_usable_rect(_screen)
	var other := _neighbour(_exit)
	if other < 0:  # unplugged
		_start("fly")
		return
	var there := DisplayServer.screen_get_usable_rect(other)
	var lowest := here.end.y - mini(here.end.y, there.end.y) + 40.0
	var highest := here.end.y - maxi(here.position.y, there.position.y) - _size.y
	_cruise_altitude = clampf(_cruise_altitude, lowest, maxf(lowest, highest))
	var border := here.end.x if _exit > 0 else here.position.x
	var past := (_x + _size.x / 2.0 - border) * _exit
	if absf(_altitude - _cruise_altitude) > 30.0 and past > -_size.x / 2.0:
		_x -= (past + _size.x / 2.0) * _exit  # wait at the border until level
	elif past >= 0.0:
		_screen = other
		_altitude += there.end.y - here.end.y
		var next := _after
		_after = ""
		_start(next if next else "fly")


func _screen_at(point: Vector2) -> int:
	for screen in DisplayServer.get_screen_count():
		if Rect2(DisplayServer.screen_get_position(screen), DisplayServer.screen_get_size(screen)).has_point(point):
			return screen
	return -1


# ---- Watching videos.

func _on_video_seen(at: Rect2i, full_screen: bool) -> void:
	var is_new := _video.is_empty()
	_video = {"at": at, "full": full_screen}
	if full_screen:
		return  # see _mind_video
	_come_back_from_full_screen()
	if is_new:
		_is_curious = true
		if _state in ["walk", "idle"]:
			_state_left = minf(_state_left, randf_range(1.0, 3.0))


func _on_video_gone() -> void:
	_video = {}
	_is_curious = false
	_come_back_from_full_screen()
	_stop_watching()


func _stop_watching() -> void:
	if _state == "view" or (_state == "go" and _then == "view"):
		_start("idle")
	elif _state == "visit" and _after == "watch":
		_start("fly")


func _come_back_from_full_screen() -> void:
	_stays_anyway = false
	if _makes_way:
		_makes_way = false
		if _state in ["away", "leave"]:
			_on_hotkey()


## Keeps out of the way of a full-screen video, and facing one that is moved about.
func _mind_video() -> void:
	if not _video:
		return
	if _video.full:
		_stop_watching()
		if not _stays_anyway and _state not in ["away", "leave", "held", "thrown"] and _video_screen() in [_screen, _home]:
			_on_hotkey()
			_makes_way = true
	elif _clip == "view" and _state == "view":
		var ahead: float = (_video.at.get_center().x - _x - _size.x / 2.0) * _direction
		if _video_screen() != _screen or ahead < -60.0:
			_start("watch")


func _video_screen() -> int:
	return maxi(_screen_at(_video.at.get_center()), 0) if _video else _home


func _can_watch() -> bool:
	if not _video or _video.full or _video_rest > 0.0:
		return false
	var side := signi(_video.at.get_center().x - DisplayServer.screen_get_usable_rect(_screen).get_center().x)
	return _video_screen() == _screen or (side != 0 and _neighbour(side) == _video_screen())


## Sits to one side of the middle of the video, whichever is nearer, and faces it.
func _go_and_watch() -> void:
	var area := DisplayServer.screen_get_usable_rect(_screen)
	var middle: float = _video.at.get_center().x
	var aside := clampf(_video.at.size.x * 0.22, 80.0, 320.0)
	var side := 1 if _x + _size.x / 2.0 > middle else -1
	var seat := middle + side * aside
	if seat + _size.x / 2.0 > area.end.x or seat - _size.x / 2.0 < area.position.x:
		side = -side
		seat = middle + side * aside
	_go(seat - _size.x / 2.0, -side, "view")


# ---- Dancing.

func _on_music_heard(bpm: int, next: float) -> void:
	if _music.is_empty() and _menu.chatter:
		_chatter.notice("music")
	var is_new := _music.is_empty()
	_music = {"bpm": bpm, "beat": _time + next}
	if is_new and _dance_rest <= 0.0 and _state in ["walk", "idle", "view"]:
		if _state == "view":
			_start("idle")
		_state_left = minf(_state_left, randf_range(0.5, 1.5))


func _on_music_gone() -> void:
	_music = {}
	if _state == "dance":
		_start("idle")


func _can_dance() -> bool:
	return (not _music.is_empty() and _menu.dance and _dance_rest <= 0.0 and not _loot
		and not _on_perch and not _video.get("full", false))


## Which of the DANCES suits the music now, or -1 when it is time to stop.
func _dance_level() -> int:
	if _state != "dance" or not _music:
		return -1
	if _music.bpm > FAST_BPM:
		return 2
	return 1 if _music.bpm >= MEDIUM_BPM else 0


## From the dance at this level, carries on with it or steps towards the one that suits.
func _next_dance_step(level: int) -> void:
	var wanted := _dance_level()
	if _cow and level == 0 and wanted >= 1:
		_dance_up = true
		_begin("cowon")
	elif wanted > level:
		_dance_up = true
		_begin(DANCE_STEPS[level + 1])
	elif wanted < level:
		_dance_up = false
		_begin(DANCE_STEPS[level], 1.0)
	else:
		_begin(DANCES[level])


## Plays a dance in time with the music. It changes only as a loop comes round, where the
## pictures match, unless there is a hurry.
func _dance(delta: float) -> void:
	var bpm: float = _music.get("bpm", 0)
	var beats := COW_BEATS if _clip == "cow" else 4
	var rate := (bpm if bpm > 0.0 else NO_BEAT_BPM) / (60.0 * beats)  # loops a second
	if bpm > 0.0:  # ease the beats of the dance onto those of the music
		var late := wrapf(fposmod((_time - _music.beat) * bpm / 60.0, 1.0) - fposmod(_progress * beats, 1.0), -0.5, 0.5)
		rate += clampf(late, -0.3, 0.3) * 1.6 / beats
	if _clip == "cow" and _state != "dance":
		rate *= 2.5  # it is a long way round, so hurry
	_progress += delta * rate
	var wrapped := _progress >= 1.0
	_progress = fposmod(_progress, 1.0)
	var hurry := _state != "dance" and _rushing()
	if _clip == "cow":
		if hurry or (wrapped and _dance_level() < 1):
			_dance_up = false
			_begin("cowon", 1.0)
		return
	var level := DANCES.find(_clip)
	if (wrapped and _dance_level() != level) or hurry:
		_next_dance_step(level)


# ---- Resting on top of a window.

## The stretches of window edges on this screen with enough room to lie down.
func _find_perches() -> Array[Dictionary]:
	var area := DisplayServer.screen_get_usable_rect(_screen)
	var found: Array[Dictionary] = []
	for perch in _hotkey.perches:
		var left := maxi(perch.left, area.position.x) + 10
		var right := mini(mini(perch.right, perch.window_right - PERCH_BUTTONS), area.end.x) - 10
		var above: float = perch.top - area.position.y
		if right - left < _size.x or above < _floor + LANDING_HEIGHT + 10.0 or area.end.y - perch.top < PERCH_LOWEST:
			continue
		var choice := perch.duplicate()
		choice.first = left + _size.x / 2.0
		choice.last = right - _size.x / 2.0
		found.append(choice)
	return found


## Mostly a window that is not being used. Returns whether there is one.
func _choose_perch() -> bool:
	var found := _find_perches()
	if not found or not _hotkey.can_watch():
		return false
	var quiet := found.filter(func(perch: Dictionary) -> bool: return not perch.in_use)
	var choice: Dictionary = (quiet if quiet and randf() < 0.85 else found).pick_random()
	var middle := randf_range(choice.first, choice.last)
	_perch = {"window": choice.window, "left": choice.window_left, "right": choice.window_right, "top": choice.top,
		"along": middle - choice.window_left}
	var half := int(_size.x * 0.3)
	_hotkey.follow(choice.window, int(_perch.along) - half, int(_perch.along) + half)
	return true


func _forget_perch() -> void:
	if _perch:
		_hotkey.unfollow()
	_perch = {}
	_on_perch = false


## How high the edge is above the floor of this screen.
func _perch_height() -> float:
	return DisplayServer.screen_get_usable_rect(_screen).end.y - _perch.top


func _perch_x() -> float:
	return _perch.left + _perch.along - _size.x / 2.0


func _is_over_perch() -> bool:
	return absf(_perch_x() - _x) < 14.0 and absf(_altitude - _perch_height() - LANDING_HEIGHT * 0.9) < 6.0


## Flies to above the spot, then down to it. Returns the speed, as _swoop does.
func _approach_perch() -> float:
	var ahead := (_perch_x() - _x) * _direction
	var highest := DisplayServer.screen_get_usable_rect(_screen).size.y - _floor
	_cruise_altitude = minf(_perch_height() + (LANDING_HEIGHT * 0.9 if absf(ahead) < 50.0 else 80.0), highest)
	_wants_turn = ahead < -100.0
	return clampf(ahead * 3.0, -90.0, _fly_speed())


## Stays put on the window while it is moved about, unless it is yanked away.
func _ride_along(delta: float) -> void:
	_squash = move_toward(_squash, 0.0, delta * 2.5)
	_angle = move_toward(_angle, 0.0, delta * 5.0)
	var spot := Vector2(_perch.left + _perch.along, _perch.top)
	_ride.append([_time, spot])
	while _ride.size() > 2 and _time - _ride[0][0] > 0.12:
		_ride.pop_front()
	var screen := _screen_at(spot - Vector2(0, 5))
	if screen >= 0:
		_screen = screen
	var area := DisplayServer.screen_get_usable_rect(_screen)
	var is_off: bool = (screen < 0 or spot.y - area.position.y < _floor * 0.6 or _perch.along + _size.x * 0.25 > _perch.right - _perch.left
		or _ride[0][1].distance_to(spot) > YANK * 0.12)
	if is_off:
		_slip()
		return
	# The landing is drawn from above, and drifts to the exact spot.
	_x = lerpf(_x, _perch_x(), 1.0 - exp(-delta * 8.0)) if _clip == "land" else _perch_x()
	_altitude = _perch_height()
	if _clip == "land":
		_altitude += _landing_from * smoothstep(0.4, 0.0, _progress)
	_place_window(Vector2i(roundi(_x - _margin), roundi(area.end.y - _floor - _altitude)))


## Nothing underneath any more: hang there for a moment, then fall.
func _slip() -> void:
	# Where Bramble last lay, not where the window went.
	var was_lying := _clip == "dangle"
	_forget_perch()
	_start("thrown")
	_begin("slip", 0.0 if was_lying else 0.15)
	_voice.stop("snore")


func _fall_off() -> void:
	var art := NORMAL_SCALE * _menu.size_factor
	var soles := DisplayServer.screen_get_usable_rect(_screen).end.y - _altitude
	_begin("tumble")
	_voice.play("yelp")
	_middle = Vector2(_x + _size.x / 2.0 + PERCH_SHIFT.x * art * _direction, soles - 71.0 * art)
	_speed = Vector2.ZERO
	_spin = _direction * 5.0
	_hits = 1  # straight down, without bouncing off anything
	_follow_middle()


func _on_window_moved(window: String, left: int, right: int, top: int) -> void:
	if _perch and _perch.window == window:
		_perch.left = left
		_perch.right = right
		_perch.top = top


func _on_window_gone(window: String) -> void:
	if not _perch or _perch.window != window:
		return
	if _on_perch:
		_slip()
	else:
		_start("fly")


## Something else is in front now, so go and find another place.
func _on_window_covered(window: String) -> void:
	if _perch and _perch.window == window and _state == "perch":
		_start("fly")


# ---- Picked up and thrown.

## A press that moves far enough becomes a drag.
func _notice_drag() -> void:
	if _pressed and _state != "held" and Vector2(_pointer() - _press_at).length() > DRAG_FROM:
		_pick_up()


func _pick_up() -> void:
	if _state == "leave":  # caught while on the way out
		_hoard.away = false
	_menu.hide()
	_after = ""
	_forget_perch()
	_start("held")
	_begin("pickup")
	_voice.play("yelp")
	_hop = 0.0
	_angle = 0.0
	_swing = 0.0
	_squash = 0.0
	_trail = []
	_slack = Vector2(_pointer() - get_window().position) - _spot_in_window(GRIP)


## A point of the rendered pictures, in the window, before any turning.
func _spot_in_window(raw: Vector2) -> Vector2:
	var spot := raw * NORMAL_SCALE * _menu.size_factor
	if _direction > 0:
		spot.x = _size.x - spot.x
	return spot + Vector2(_margin, 0)


func _hang(delta: float) -> void:
	var pointer := Vector2(_pointer())
	_trail.append([_time, pointer])
	while _trail.size() > 2 and _time - _trail[0][0] > 0.1:
		_trail.pop_front()
	# The body trails behind the pointer, and swings when it stops.
	var behind := clampf(_trail_speed().x * 0.0008, -0.75, 0.75)
	_swing += ((behind - _angle) * 90.0 - _swing * 5.0) * delta
	_angle = clampf(_angle + _swing * delta, -0.9, 0.9)
	_slack = _slack.lerp(Vector2.ZERO, 1.0 - exp(-delta * 14.0))

	var screen := _screen_at(pointer)
	if screen >= 0:
		_screen = screen
	var area := DisplayServer.screen_get_usable_rect(_screen)
	var corner := pointer - _slack - _spot_in_window(GRIP)
	_x = corner.x + _margin
	_altitude = maxf(area.end.y - _floor - corner.y, 0.0)
	_place_window(Vector2i(roundi(corner.x), roundi(area.end.y - _floor - _altitude)))


## Held by the tail, the body hangs a little in front. Swinging further that way would
## lift it out of the window, so it goes less far.
func _held_angle() -> float:
	return _angle * (0.35 if _angle * _direction < 0.0 else 1.0)


## The speed of the pointer over the last tenth of a second, or less.
func _trail_speed(seconds := 0.1) -> Vector2:
	var first := 0
	while first < _trail.size() - 2 and _trail[-1][0] - _trail[first][0] > seconds + 0.001:
		first += 1
	if _trail.size() < 2 or _trail[-1][0] - _trail[first][0] < 0.005:
		return Vector2.ZERO
	return (_trail[-1][1] - _trail[first][1]) / (_trail[-1][0] - _trail[first][0])


func _is_flicked() -> bool:
	return (_trail_speed().length() > THROW and _trail_speed(0.035).length() > THROW * 0.8
		and _trail[0][1].distance_to(_trail[-1][1]) > FLICK_LENGTH)


func _let_go() -> void:
	var speed := _trail_speed()
	_angle = _held_angle()
	if not _is_flicked():
		_start("deliver" if _loot else "idle")
		_begin("letgo")
		return
	_start("thrown")
	_begin("tumble")
	_speed = speed.normalized() * minf(speed.length(), THROWN_MOST)
	_direction = 1 if _speed.x > 0.0 else -1
	_spin = _direction * clampf(_speed.length() / 200.0, 7.0, 14.0)
	_hits = 0
	_middle = Vector2(get_window().position) + Vector2(_margin, 0) + _size / 2.0


func _reach() -> float:
	return TUMBLE_REACH * NORMAL_SCALE * _menu.size_factor


## Tumbling through the air, or flat against the edge of the screen.
func _hurtle(delta: float) -> void:
	if _clip == "splat":
		if _wall.x and _progress > 0.45:
			_middle.y += 70.0 * delta  # slide down it
		_squash = _splat_squash(_progress)
		_follow_middle()
		return
	_squash = 0.0
	_speed.y += (FALL_GRAVITY if _hits else THROWN_GRAVITY) * delta
	_angle += _spin * delta
	_middle += _speed * delta
	var reach := _reach()
	var bounds := Rect2(DisplayServer.screen_get_position(_screen), DisplayServer.screen_get_size(_screen))
	var floor_y: float = DisplayServer.screen_get_usable_rect(_screen).end.y

	# Sideways: on to the next screen, or into the outer edge.
	var side := 1 if _speed.x > 0.0 else -1
	var edge := bounds.end.x if side > 0 else bounds.position.x
	if (_middle.x - edge) * side > -reach and _screen_at(Vector2(edge + 10.0 * side, _middle.y)) < 0:
		_middle.x = edge - reach * side
		if _hits == 0:
			_hit(Vector2i(side, 0), edge)
			return
		_speed.x = 0.0
	elif (_middle.x - edge) * side > 0.0:
		_screen = maxi(_screen_at(Vector2(edge + 10.0 * side, _middle.y)), 0)
		return
	if _speed.y < 0.0 and _middle.y - reach < bounds.position.y and _screen_at(Vector2(_middle.x, bounds.position.y - 10.0)) < 0:
		_middle.y = bounds.position.y + reach
		if _hits == 0:
			_hit(Vector2i(0, -1), bounds.position.y)
			return
		_speed.y = 0.0
	elif _middle.y < bounds.position.y:
		_screen = maxi(_screen_at(_middle), 0)
	elif _speed.y > 0.0 and _middle.y + reach > floor_y:
		_middle.y = floor_y - reach
		if _hits == 0 and absf(_speed.x) > 700.0:  # skim off the floor, and on to the edge
			_speed = Vector2(_speed.x * 0.9, -minf(absf(_speed.y) * 0.5, 500.0))
			_voice.play("bonk")
		else:
			_land_in_a_heap()
			return
	_follow_middle()


## Slams flat against an edge, which is at this position across the screen or down it.
func _hit(wall: Vector2i, at: float) -> void:
	_hits += 1
	_wall = wall
	_voice.play("bonk")
	_begin("splat")
	_squash = 0.0
	if wall.x:
		_direction = wall.x
		_angle = 0.0
		_middle.x = at - (_spot_in_window(WALL).x - _margin - _size.x / 2.0)
	else:
		_direction = -1
		_angle = PI / 2.0
		_middle.y = at + _size.y / 2.0
	_follow_middle()


func _land_in_a_heap() -> void:
	_voice.play("bonk")
	_begin("dazed")
	_angle = 0.0
	_squash = 0.45
	var area := DisplayServer.screen_get_usable_rect(_screen)
	_x = clampf(_middle.x - _size.x / 2.0, area.position.x, area.end.x - _size.x)
	_altitude = 0.0
	_place_window(Vector2i(roundi(_x - _margin), roundi(area.end.y - _floor)))


func _follow_middle() -> void:
	var corner := _middle - _size / 2.0
	_x = corner.x
	_altitude = DisplayServer.screen_get_usable_rect(_screen).end.y - _floor - corner.y
	_place_window(Vector2i(roundi(corner.x - _margin), roundi(corner.y)))


## Squashed flat on impact, quivering, then filling out again.
func _splat_squash(t: float) -> float:
	if t < 0.07:
		return 0.62 * t / 0.07
	var settled := lerpf(0.52, 0.15, smoothstep(0.5, 1.0, t))
	return settled + 0.1 * cos((t - 0.07) * 45.0) * exp(-(t - 0.07) * 7.0)


## Whether no other screen shows this part of the desktop.
func _is_clear(part: Rect2i) -> bool:
	for other in DisplayServer.get_screen_count():
		if other != _screen and part.intersects(Rect2i(DisplayServer.screen_get_position(other), DisplayServer.screen_get_size(other))):
			return false
	return true


func _come_back_with_loot() -> void:
	_loot = _hoard.KINDS.pick_random()
	_direction = -_exit
	_go(_beside_hoard(0.0), _hoard.side(), "drop")
	_cruise_altitude = minf(_cruise_altitude, 160.0)


func _hoard_middle() -> float:
	return _hoard.position.x + _hoard.size.x / 2.0


## Where to stand, facing the hoard, with the mouth this far short of its middle.
func _beside_hoard(gap: float) -> float:
	var mouth: float = _mouths["idle"][0][0].x
	if _hoard.side() > 0:
		return _hoard_middle() - (_size.x - mouth) - gap
	return _hoard_middle() - mouth + gap


## If he is on his way to it, he heads for where it is now.
func _on_hoard_moved() -> void:
	if _state != "go" or _then not in ["drop", "blast", "circle"]:
		return
	var x := _hoard_middle() - _size.x / 2.0
	if _then != "circle":
		x = _beside_hoard(70.0 * _ratio if _then == "blast" else 0.0)
		_target_facing = _hoard.side()
	var area := DisplayServer.screen_get_usable_rect(_screen)
	_target_x = clampf(x, area.position.x, area.end.x - _size.x)


func _on_hoard_poked() -> void:
	# Not while away or carrying something, nor when already on the way.
	if _loot or _burn or _state in ["fetch", "blast", "leave", "away", "held", "thrown", "hunt"] or (_state == "visit" and _after in ["guard", "hunt"]) or (_state == "go" and _then == "blast"):
		return
	_voice.play("growl")
	# After your pointer, unless the menu or something full screen is in the way.
	_start("guard" if _menu.visible or _hotkey.full else "hunt")
	if _state == "go":
		_cruise_altitude = 70.0  # no time to climb


func _go(x: float, facing: int, then: String) -> void:
	var area := DisplayServer.screen_get_usable_rect(_screen)
	_start("go")
	_target_x = clampf(x, area.position.x, area.end.x - _size.x)
	_target_facing = facing
	_then = then
	_coming_down = false


func _next_state() -> String:
	if _loot:
		return "deliver"
	if _state in ["walk", "idle"] and _can_dance():
		return "dance"
	if _state in ["walk", "idle", "fly"] and _can_watch() and (_is_curious or randf() < 0.5):
		_is_curious = false
		return "watch"
	match _state:
		"walk", "idle":
			return _pick_next(HABITS[_menu.chaos][_state])
		"potter":
			return "circle"
		"circle":
			return "sleep"
		"perch":
			return "fly"
	return "idle"


## Picks one of the activities that are possible now, by their weights.
func _pick_next(weights: Dictionary) -> String:
	var possible := {}
	var total := 0.0
	for activity: String in weights:
		if activity in ["fire", "sneeze", "toast"] and not _has_room_for_fire():
			continue
		if activity == "fetch" and (_hoard.is_full() or not _free_edges()):
			continue
		if activity == "visit" and ((_neighbour(-1) < 0 and _neighbour(1) < 0) or _video.get("full", false)):
			continue
		if activity == "steal" and not _can_steal():
			continue
		if activity == "perch" and not _find_perches():
			continue
		possible[activity] = weights[activity]
		total += weights[activity]
	var roll := randf() * total
	for activity: String in possible:
		roll -= possible[activity]
		if roll < 0.0:
			if activity == "bed":  # sometimes on top of the treasure
				return "nest" if _hoard.pieces and randf() < 0.5 else "potter"
			return activity
	return "walk"


## Flames would go off the screen if Bramble were facing a nearby edge.
func _has_room_for_fire() -> bool:
	var area := DisplayServer.screen_get_usable_rect(_screen)
	return (_x - area.position.x if _direction < 0 else area.end.x - _size.x - _x) > _margin


func _start(state: String) -> void:
	if state == "watch" and (not _video or _video.full):
		state = "idle"
	if (state in ["nest", "guard", "hunt", "deliver", "fetch"] and _screen != _home) or (state == "watch" and _video_screen() != _screen):
		_after = state
		state = "visit" if _way_there() else "idle"
	elif state != "visit":
		_after = ""
	if _state == "view" and state != "view":
		_video_rest = VIDEO_REST
	if _state == "dance" and state != "dance":
		_dance_rest = DANCE_REST[_menu.chaos]
	if _state == "talk" and state != "talk":
		_words = ""
		_bubble.hush()
	_blow = -1.0
	if state == "hunt":
		_hunt_left = HUNT_SECONDS
	if state == "watch":
		_go_and_watch()
		return
	if state == "deliver":
		_go(_beside_hoard(0.0), _hoard.side(), "drop")
		return
	if state == "nest":
		_go(_hoard_middle() - _size.x / 2.0, 0, "circle")
		return
	if state == "guard":
		_go(_beside_hoard(70.0 * _ratio), _hoard.side(), "blast")
		return
	if _state == "steal" or state == "steal":
		_has_pointer = false
		_steal_left = CHASE_SECONDS
		_steal_rest = STEAL_REST
		_hotkey.watch(state == "steal" or _menu.visible)
	if state == "perch" and not _choose_perch():
		state = "fly"
	elif state != "perch" and not _on_perch:
		_forget_perch()
	if state == "pounce":
		_hotkey.watch(true)
	elif _state == "pounce":
		_hotkey.watch(state == "steal" or _menu.visible)
		_pounce_rest = POUNCE_REST[_menu.chaos]
	if state in ["walk", "idle"]:
		_hotkey.look_for_perches()  # so that it is known by the time this ends
	if state == "dance" and _state != "dance":
		_cow = randf() < _cow_chance
	_state = state
	var lasts: Vector2 = DURATIONS.get(state, Vector2.ZERO)
	_state_left = randf_range(lasts.x, lasts.y)
	if state in ["walk", "idle", "sleep", "perch"]:
		_state_left *= PATIENCE[_menu.chaos]
	if state == "dance":
		_state_left *= DANCE_BURST[_menu.chaos]
	if state == "fetch":
		var edges := _free_edges()
		_exit = edges.pick_random() if edges else _hoard.side()
		_away_left = AWAY_SECONDS
	if state == "visit":
		var sides: Array = [-1, 1].filter(func(side: int) -> bool: return _neighbour(side) >= 0)
		_exit = _way_there() if _after else (sides.pick_random() if sides else 0)
	# A turn asked for earlier, such as by pottering, is no longer wanted.
	_wants_turn = state in ["walk", "fly"] and randf() < 0.3
	if state in ["fly", "fetch", "go", "visit"]:
		var area := DisplayServer.screen_get_usable_rect(_screen)
		var highest := maxf(area.size.y - _size.y, 0.0)
		_cruise_altitude = minf(randf_range(120.0, 400.0), highest)


## Which picture to draw: [animation, frame number, mirrored to face right].
func _pick() -> Array:
	var count: int = _counts[_clip]
	var right := _direction > 0
	match _clip:
		"turnback", "flyturnback":
			# Made from left to right like the others, so these play in reverse.
			return [_clip, clampi(int((1.0 - _progress) * count), 0, count - 1), false]
		"turn", "flyturn":
			right = false
		"circle":
			# The pictures turn a full circle, starting and ending facing left.
			var start := 0.5 if right else 0.0
			return [_clip, int(fposmod(start + minf(_progress, 0.999), 1.0) * count), false]
	if _clip == "fly" and _blow >= 0.0:
		return ["flyfire", clampi(int(_progress * count), 0, count - 1), right]
	if _clip == "idle" and _state == "talk" and _bubble.mouth:
		return ["talk%d" % _bubble.mouth, clampi(int(_progress * count), 0, count - 1), right]
	return [_clip, clampi(int(_progress * count), 0, count - 1), right]


func _show() -> void:
	var picked := _pick()
	var animation: String = picked[0]
	var mirrored: bool = picked[2]
	var hop := sin(_hop / 0.4 * PI) * HOP_HEIGHT if _hop > 0.0 else 0.0
	_sprite.texture = _picture(animation, picked[1])
	_sprite.flip_h = mirrored
	_sprite.centered = false
	# Turned and squashed about the point that stays put: where Bramble is held or
	# touching something.
	var art := NORMAL_SCALE * _menu.size_factor
	var pivot := Vector2(MIDDLE.x, _floor / art)
	if animation in ["pickup", "held", "letgo"]:
		pivot = GRIP
	elif animation == "tumble":
		pivot = MIDDLE
	elif animation == "splat":
		pivot = WALL
	var spot := pivot * art
	if mirrored:
		spot.x = _size.x - spot.x
	_sprite.offset = -spot / _ratio
	_sprite.position = spot + Vector2(_margin, -hop)
	if animation in PERCHED:
		_sprite.position += _perch_shift(mirrored)
	_sprite.scale = Vector2(1.0 - _squash, 1.0 + _squash * 0.15) * _ratio
	if animation == "splat":
		_sprite.position = Vector2(_sprite.position.x, _size.y / 2.0) if _wall.x else Vector2(_margin + _size.x / 2.0, 1.0)
	elif _squash:  # squashed downwards, by landing
		_sprite.scale = Vector2(1.0 + _squash * 0.3, 1.0 - _squash) * _ratio
	if animation in POUNCES:
		var t := _pounce_time(animation, _progress)
		_sprite.position += _pounce_shift(mirrored)
		_sprite.scale = _squashed(animation, t) * _ratio
		var lands: float = LANDINGS.get(animation, 2.0)
		if t >= lands and _last_pounce_time < lands and _altitude < 5.0:
			_dust.position = _sprite.position - _pounce_shift(mirrored)
			_dust.puff()
		_last_pounce_time = t
	else:
		_last_pounce_time = 0.0
	var angle := _held_angle() if _state == "held" else _angle
	_sprite.rotation = angle

	_loot_sprite.visible = _loot != ""
	if _loot:
		_loot_sprite.texture = _hoard.texture(_loot)
		_loot_sprite.scale = Vector2.ONE * _hoard.PIECE / _loot_sprite.texture.get_width()
		_loot_sprite.position = _sprite.position + ((_mouth()[0] - spot - Vector2(_margin, 0)) * _sprite.scale / _ratio).rotated(angle) + Vector2(0, 5.0)
		_loot_sprite.rotation = sin(_time * 6.0) * 0.2

	var dizzy := animation == "fumble" and _pounce_time(animation, _progress) > 0.75 and _pounce_time(animation, _progress) < 0.9
	_stars.visible = (animation == "dazed" and _progress > 0.05 and _progress < 0.34) or dizzy or (animation == "dizzy" and _progress > 0.62 and _progress < 0.92)
	if _stars.visible:
		var crown: Vector2 = _mouths[animation][picked[1]][2]
		_stars.position = Vector2((_size.x - crown.x if mirrored else crown.x) + _margin, crown.y - 2.0)
		if dizzy:
			_stars.position += _pounce_shift(mirrored)

	if animation in ANTICS:
		_antics.show_antic(animation, _progress, _mouths[animation][picked[1]], mirrored, _size.x, _margin, NORMAL_SCALE * _menu.size_factor)
	else:
		_antics.show_antic()

	_hearts.visible = _stroked
	if _stroked:
		var head := Vector2(_size.x * 0.3, _size.y * 0.5)  # curled up or lying on a window
		if animation not in ["coiled", "dangle", "settle", "settledown"]:
			# The top of the head, or for older pictures, a little above the mouth.
			var spots: PackedVector2Array = _mouths[animation][picked[1]]
			head = spots[2] if spots.size() > 2 else spots[0] - Vector2(0, 25.0 * _ratio)
		if mirrored:
			head.x = _size.x - head.x
		_hearts.scale = Vector2.ONE * _ratio
		_hearts.position = Vector2(head.x + _margin, maxf(head.y, 46.0 * _ratio))
	var asleep := (animation == "coiled" and _state == "sleep") or (animation == "dangle" and _state == "perch")
	for i in _snores.size():
		var rise := fposmod(_time * 0.4 + i / 3.0, 1.0)
		var at := Vector2(0.3 - rise * 0.14, 0.52 - rise * 0.25) * _size
		if mirrored:
			at.x = _size.x - at.x - 10.0
		_snores[i].position = at + Vector2(_margin, 0)
		_snores[i].modulate.a = sin(rise * PI)
		_snores[i].visible = asleep

	_set_shape(animation, mirrored)


## From where a picture of resting on a window is drawn to where it belongs.
func _perch_shift(mirrored: bool) -> Vector2:
	return Vector2(PERCH_SHIFT.x if mirrored else -PERCH_SHIFT.x, PERCH_SHIFT.y) * NORMAL_SCALE * _menu.size_factor


## The click area. Windows also clips drawing to it, so it covers the whole
## animation, the hop, and the sleeping z's.
func _set_shape(animation: String, mirrored: bool) -> void:
	var key := "%s %s %s %s %s" % [animation, mirrored, _loot, _stroked, animation == "flyfire"]
	if key == _shape_key:
		return
	_shape_key = key
	var points := PackedVector2Array()
	for point: Vector2 in _hulls[animation]:
		var x := _size.x - point.x if mirrored else point.x
		points.append(Vector2(x, point.y))
		points.append(Vector2(x, point.y - HOP_HEIGHT))
	if animation in PERCHED:
		for i in points.size():
			points[i] += _perch_shift(mirrored)
	if animation in POUNCES:  # shifted like the picture, with room for squashing it
		var foot := Vector2(_size.x / 2.0, _floor)
		for i in points.size():
			points[i] = foot + (points[i] - foot) * Vector2(1.17, 1.1) + _pounce_shift(mirrored)
	if animation in ["coiled", "dangle"]:
		for corner: Vector2 in [Vector2(0.1, 0.2), Vector2(0.4, 0.2), Vector2(0.4, 0.62)]:
			var x := 1.0 - corner.x if mirrored else corner.x
			points.append(Vector2(x, corner.y) * _size)
	if _loot:
		for spot: PackedVector2Array in _mouths[animation]:
			var at := Vector2(_size.x - spot[0].x if mirrored else spot[0].x, spot[0].y + 5.0)
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				points.append(at + corner * _hoard.PIECE * 0.7)
	if animation in ["fire", "sneeze", "toast"]:  # room in front for flames and the stick
		for corner: Vector2 in [Vector2(-_margin, 0), Vector2(-_margin, _size.y), Vector2(_size.x * 0.3, _size.y)]:
			points.append(Vector2(_size.x - corner.x if mirrored else corner.x, corner.y))
	if _stroked:  # room for the hearts
		for corner: Vector2 in [Vector2(-_margin * 0.5, 0.0), Vector2(_size.x + _margin * 0.5, 0.0)]:
			points.append(corner)
	if animation in LOOSE or animation == "flyfire":
		points = [Vector2(-_margin, 0), Vector2(_size.x + _margin, 0), _size + Vector2(_margin, 0), Vector2(-_margin, _size.y)]
	for i in points.size():
		points[i].x += _margin
	get_window().mouse_passthrough_polygon = Geometry2D.convex_hull(points)


func _add_snores() -> void:
	for i in 3:
		var snore := Label.new()
		snore.text = "z"
		snore.add_theme_font_size_override("font_size", 12 + i * 2)
		snore.add_theme_color_override("font_color", Color("f4efd8"))
		snore.add_theme_color_override("font_outline_color", Color("2b2321"))
		snore.add_theme_constant_override("outline_size", 4)
		snore.mouse_filter = Control.MOUSE_FILTER_IGNORE
		snore.visible = false
		add_child(snore)
		_snores.append(snore)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press_at = _pointer()
		elif _state == "held":
			_let_go()
		elif _pressed:
			_click()
		_pressed = event.pressed
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT and _state != "held":
			_open_menu(_pointer())


func _click() -> void:
	if _state == "thrown":
		return
	_voice.play("chirp")
	if _state == "pounce":
		if _clip not in ["spring", "fumble"]:
			_start("idle")
	elif _state in ["potter", "circle", "sleep", "perch", "view", "dance", "pet", "talk"]:
		_start("idle")
	elif _clip in ["idle", "walk"]:
		_hop = 0.4


func _save_snapshot() -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	# Report anything drawn outside the click shape, which Windows would cut off.
	var image := get_viewport().get_texture().get_image()
	var shape := get_window().mouse_passthrough_polygon
	var clipped := 0
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.2 and not Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), shape):
				clipped += 1
	print("clipped pixels: ", clipped)
	var error := image.save_png(_snapshot_path)
	get_tree().quit(0 if error == OK else 1)
