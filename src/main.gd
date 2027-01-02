class_name Bramble
extends Node2D
## Bramble walks, waits, naps and flies around the screen in a small transparent window.
## This starts him up and decides what he does next. The rest is in parts, one for each thing he does.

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
## How much faster everything goes when the hoard needs defending.
const RUSH_TROT := 3.2
const RUSH_FLIGHT := 2.6
const RUSH_FLAPS := 1.6
const RUSH_MOVES := 1.8
## How many pictures to keep ready: more than the longest loop, so that loops load only once.
const PICTURES_KEPT := 80
## Frames a second while keeping still, and while sent away. Moving about, it is an even
## share of the screen's own rate, near 60.
const STILL_FPS := 30
const AWAY_FPS := 10
## Clips that are still enough for that, unless the window is moving.
const STILL := ["idle", "coiled", "dangle", "view"]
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

## What he is made of: see the folders beside this one.
var petting := preload("res://src/behaviours/petting.gd").new(self)
var talking := preload("res://src/behaviours/talking.gd").new(self)
var pouncing := preload("res://src/behaviours/pouncing.gd").new(self)
var fire := preload("res://src/behaviours/fire.gd").new(self)
var defending := preload("res://src/behaviours/defending.gd").new(self)
var stealing := preload("res://src/behaviours/stealing.gd").new(self)
var leaving := preload("res://src/behaviours/leaving.gd").new(self)
var errands := preload("res://src/behaviours/errands.gd").new(self)
var watching := preload("res://src/behaviours/watching.gd").new(self)
var dancing := preload("res://src/behaviours/dancing.gd").new(self)
var perching := preload("res://src/behaviours/perching.gd").new(self)
var throwing := preload("res://src/behaviours/throwing.gd").new(self)

## How many pictures each animation has, and the ones loaded lately, oldest first.
var counts := {}
var _pictures := {}
## Set by the size on the menu. "ratio" is against ART_SCALE, where distances were tuned.
var ratio := 1.0
## Empty room on both sides of the picture, for the flames.
var margin := 0.0
var _walk_speed := 0.0
var menu := preload("res://src/system/menu.gd").new()
var hotkey := preload("res://src/system/hotkey.gd").new()
var voice := preload("res://src/speech/voice.gd").new()
var _tray: StatusIndicator
## Outlines and mouths as rendered, before scaling.
var _raw := {}
## Outline of each animation in screen pixels, facing left.
var _hulls := {}
## Where the mouth is in each picture, and a point ahead of it, by animation.
var mouths := {}
var sprite := Sprite2D.new()
var _antics := preload("res://src/effects/antics.gd").new()
var _snores: Array[Label] = []
## Size of the picture; the window also has a margin on each side.
var size := Vector2.ZERO
## Height of the soles below the top of the window.
var soles := 0.0

## What Bramble wants to do, and for how much longer.
var state := "walk"
var state_left := 8.0
## What is playing: a loop (idle, walk, fly, coiled) or one of MOVES.
var clip := "idle"
## How far through it is, from 0 to 1.
var progress := 0.0
var direction := -1
var wants_turn := false
var altitude := 0.0
var landing_from := 0.0
var cruise_altitude := 200.0
var _pace := 1.0
var hoard := preload("res://src/hoard/hoard.gd").new()
var screen := 0
## How the picture is turned and squashed.
var angle := 0.0
var squash := 0.0
var _stars := preload("res://src/effects/stars.gd").new()
var _hearts := preload("res://src/effects/hearts.gd").new()
var _dust := preload("res://src/effects/dust.gd").new()
## What he says about what you are doing, and the bubble it appears in.
var chatter := preload("res://src/speech/chatter.gd").new()
var bubble := preload("res://src/speech/bubble.gd").new()
var _events := preload("res://src/speech/events.gd").new()
var time := 0.0
var hop := 0.0
var x := 0.0
var _shape_key := ""
## When the window last moved.
var _moved_at := 0.0
var snapshot_path := ""


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var is_snapshot := args.size() == 4 and args[0] == "--snapshot"
	menu.watch_with(hotkey)
	if not is_snapshot:
		_settle_in()
	_read_frames()
	screen = get_window().current_screen
	errands.home = screen
	add_child(menu)
	add_child(voice)
	_resize()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(sprite)
	add_child(fire.flames)
	add_child(_antics)
	errands.loot_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(errands.loot_sprite)
	_add_snores()
	add_child(_stars)
	add_child(_hearts)
	add_child(_dust)
	_hearts.visible = false

	# "--snapshot <file> <progress> <clip>" saves one frame and quits.
	# "--state <activity>" starts Bramble off doing that.
	if is_snapshot:
		snapshot_path = args[1]
		progress = args[2].to_float()
		clip = args[3]
		state = "sleep" if clip == "coiled" else "idle"
		if clip == "fire":
			var until := progress
			progress = 0.0
			while progress < until:
				progress += 1.0 / 60.0 / MOVES["fire"]
				fire.breathe(1.0 / 60.0)
		hoard.free()
		hotkey.free()
		_show()
		_save_snapshot()
		return

	# Draw only when something has changed.
	OS.low_processor_usage_mode = true
	var area := DisplayServer.screen_get_usable_rect(screen)
	x = area.end.x - size.x - 40
	place_window(Vector2i(int(x - margin), roundi(area.end.y - soles)))
	hoard.settle(area)
	hotkey.pressed.connect(leaving.toggle)
	hotkey.window_moved.connect(perching.on_window_moved)
	hotkey.window_covered.connect(perching.on_window_covered)
	hotkey.window_gone.connect(perching.on_window_gone)
	hotkey.video_seen.connect(watching.on_video_seen)
	hotkey.video_gone.connect(watching.on_video_gone)
	hotkey.tell("videos on" if menu.videos else "videos off")
	hotkey.music_heard.connect(dancing.on_music_heard)
	hotkey.music_gone.connect(dancing.on_music_gone)
	hotkey.tell("music on" if menu.dance else "music off")
	add_child(chatter)
	add_child(bubble)
	add_child(_events)
	_events.happened.connect(talking.on_event)
	_events.watch(menu.chatter, menu.projects)
	hotkey.game_quit.connect(func() -> void:
		if menu.chatter:
			chatter.notice("quit"))
	hotkey.tell("games " + ProjectSettings.globalize_path("user://games.txt"))
	menu.game_marked.connect(func(game: bool) -> void:
		hotkey.tell("mark game" if game else "mark other"))
	# It is a new window to Windows each time it appears.
	bubble.appeared.connect(func() -> void:
		if DisplayServer.get_name() == "Windows":
			hotkey.tell("through %d" % DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE, bubble.get_window_id())))
	hotkey.activity.connect(func(idle: int, program: int, game: bool, fills: bool, middle: Vector2i) -> void:
		if menu.chatter:
			chatter.heard(idle, program, game, fills, middle))
	hotkey.tell("notice on" if menu.chatter else "notice off")
	hotkey.perches_known.connect(func() -> void:
		if perching.is_wanted and state == "idle" and perching.find():
			perching.is_wanted = false
			start("perch"))
	_add_tray()
	menu.away_chosen.connect(leaving.toggle)
	menu.changed.connect(_on_menu_changed)
	menu.quit_chosen.connect(get_tree().quit)
	hoard.poked.connect(defending.on_hoard_poked)
	hoard.moved.connect(errands.on_hoard_moved)
	hoard.landed.connect(voice.play.bind("clink"))
	hoard.visibility_changed.connect(stay_in_front)
	add_child(hoard)
	stay_in_front()
	if args.size() == 2 and args[0] == "--state" and args[1] in DURATIONS:
		# Asking for sleep shows the whole bedtime routine.
		perching.is_wanted = args[1] == "perch"
		start({"sleep": "potter", "perch": "idle"}.get(args[1], args[1]))
	_leave_standing()


## Does what should happen before the slow part of starting.
func _settle_in() -> void:
	hotkey.settled.connect(menu.show_hotkey)
	hotkey.second.connect(get_tree().quit)
	hotkey.called.connect(func() -> void:
		if state in ["away", "leave"]:
			leaving.toggle())
	hotkey.startup_known.connect(menu.show_startup)
	menu.startup_chosen.connect(func(on: bool) -> void: hotkey.tell("startup on" if on else "startup off"))
	add_child(hotkey)
	if DisplayServer.get_name() == "Windows":
		hotkey.tell("hide %d" % DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE))
	if OS.has_feature("template"):  # not for a copy run from the project
		hotkey.tell("single")
		hotkey.tell("startup ask")


func _add_tray() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_STATUS_INDICATOR):
		return
	_tray = StatusIndicator.new()
	_tray.tooltip = "Bramble"
	_tray.icon = load("res://art/tray.png")
	_tray.pressed.connect(func(_button: int, at: Vector2i) -> void:
		if not menu.has_just_closed():
			_open_menu(at))
	add_child(_tray)


func _open_menu(at: Vector2i) -> void:
	var there := DisplayServer.get_screen_from_rect(Rect2(at, Vector2.ONE))
	menu.open(at, DisplayServer.screen_get_usable_rect(maxi(there, 0)), state in ["away", "leave"])


func _read_frames() -> void:
	_raw = JSON.parse_string(FileAccess.get_file_as_string("res://art/small/frames.json"))
	for animation: String in _raw:
		counts[animation] = int(_raw[animation].count)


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
	var art := NORMAL_SCALE * menu.size_factor
	ratio = art / ART_SCALE
	margin = 130.0 * ratio
	_walk_speed = WALK_SPEED * art
	var middle := x + size.x / 2.0
	size = (_picture("idle", 0).get_size() * ratio).round()
	x = middle - size.x / 2.0
	for animation: String in _raw:
		var hull := PackedVector2Array()
		for point: Array in _raw[animation].hull:
			hull.append(Vector2(point[0], point[1]) * art)
		_hulls[animation] = hull
		mouths[animation] = []
		for spot: Array in _raw[animation].get("mouth", []):
			var spots := PackedVector2Array()
			for i in range(0, spot.size(), 2):
				spots.append(Vector2(spot[i], spot[i + 1]) * art)
			mouths[animation].append(spots)
		# Curling up has one head position for all its pictures. Give every picture one:
		# reading past the end crashes the packaged program.
		while mouths[animation] and mouths[animation].size() < counts[animation]:
			mouths[animation].append(mouths[animation][-1])
	soles = _lowest("idle") - 5.0 * art
	voice.pitch = 1.0 / sqrt(menu.size_factor)
	fire.flames.scale = Vector2.ONE * ratio
	_stars.scale = Vector2.ONE * art
	_dust.scale = Vector2.ONE * art
	fire.flames.put_out()
	_shape_key = ""
	# Legs that hang over the edge of a window need more room below.
	get_window().size = Vector2i(roundi(size.x + 2.0 * margin), ceili(size.y + 30.0 * art))


func _on_menu_changed() -> void:
	if not is_equal_approx(ratio, NORMAL_SCALE * menu.size_factor / ART_SCALE):
		_resize()
	if state == "steal":
		start("fly")
	hotkey.tell("videos on" if menu.videos else "videos off")
	hotkey.tell("music on" if menu.dance else "music off")
	if not menu.dance:
		dancing.on_music_gone()
	hotkey.tell("notice on" if menu.chatter else "notice off")
	_events.watch(menu.chatter, menu.projects)
	if not menu.chatter:
		chatter.reset()
		if state == "talk":
			start("idle")


func _lowest(animation: String) -> float:
	var lowest := 0.0
	for point: Vector2 in _hulls[animation]:
		lowest = maxf(lowest, point.y)
	return lowest


func _process(delta: float) -> void:
	if snapshot_path:
		return
	_set_frame_rate()
	fire.mind()
	if state == "away":
		return
	time += delta
	hop = maxf(hop - delta, 0.0)
	stealing.rest = maxf(stealing.rest - delta, 0.0)
	watching.rest = maxf(watching.rest - delta, 0.0)
	dancing.rest = maxf(dancing.rest - delta, 0.0)
	throwing.mind()
	petting.mind(delta)
	pouncing.mind(delta)
	talking.mind()
	watching.mind()
	var playing := clip
	var before := progress
	_play(delta)
	if clip == playing:
		if (clip != "coiled" or state == "sleep") and (clip != "dangle" or state == "perch"):
			voice.follow(clip, before, progress)
	elif playing in ["coiled", "dangle"]:
		voice.stop("snore")
	_move(delta)
	if clip == "fire":
		fire.breathe(delta)
	elif clip == "sneeze":
		fire.sneeze(delta)
	elif fire.blow >= 0.0:
		fire.breathe_in_flight(delta)
	elif fire.huffing:  # a puff of smoke, for too much fuss
		fire.flames.advance(delta, mouth()[0] / ratio, mouth()[1], 0.0)
		fire.huffing = not fire.flames.is_out()
	elif not fire.flames.is_out():
		fire.flames.put_out()
	_show()


## Moving the window is slow, even to where it already is.
func place_window(at: Vector2i) -> void:
	if at != get_window().position:
		get_window().position = at
		_moved_at = time


## Draws often only while it shows.
func _set_frame_rate() -> void:
	var rate := STILL_FPS
	if throwing.pressed or defending.burn or state in ["held", "thrown"]:
		rate = 0  # as often as the screen does
	elif menu.visible or (state != "away" and (clip not in STILL or hop > 0.0 or time - _moved_at < 0.5)):
		var hertz := DisplayServer.screen_get_refresh_rate(screen)
		rate = roundi(hertz / maxf(roundf(hertz / 60.0), 1.0)) if hertz > 0.0 else 60
	elif state == "away":
		rate = AWAY_FPS
	if Engine.max_fps != rate:
		Engine.max_fps = rate


## Among windows that are always on top, the last one set to be so is in front.
func stay_in_front() -> void:
	get_window().always_on_top = false
	get_window().always_on_top = true


## The mouth in the window, and which way it points.
func mouth() -> Array[Vector2]:
	var picked := _pick()
	var spot: PackedVector2Array = mouths[picked[0]][picked[1]]
	var at := spot[0]
	var heading := (spot[1] - spot[0]).normalized()
	if picked[2]:
		at.x = size.x - at.x
		heading.x = -heading.x
	return [at + Vector2(margin, 0), heading]


## Somebody touched the treasure, or the pointer is there for the taking.
func is_rushing() -> bool:
	return state == "hunt" or (state == "steal" and not stealing.has_pointer) or (state == "visit" and errands.after in ["guard", "hunt"]) or state == "leave" or (state == "go" and errands.then == "blast") or (state == "blast" and clip != "fire")


func fly_speed() -> float:
	return FLY_SPEED * (RUSH_FLIGHT if is_rushing() else 1.0)


func _climb_speed() -> float:
	if state == "leave":
		return CLIMB_SPEED * leaving.LEAVING_CLIMB
	return CLIMB_SPEED * (RUSH_FLIGHT if is_rushing() else 1.0)


## Moves the current clip on. Changes happen only where the pictures match.
func _play(delta: float) -> void:
	if state != "held" and clip == {"potter": "walk", "sleep": "coiled", "perch": "dangle"}.get(state, state):
		state_left -= delta
		if state == "potter" and state_left < POTTER_SECONDS * 0.45 and state_left + delta >= POTTER_SECONDS * 0.45:
			wants_turn = true
		if state_left <= 0.0:
			start(_next_state())

	if state == "dance" and (clip in dancing.DANCES or clip == "cow"):
		state_left -= delta
		if state_left <= 0.0:
			start(_next_state())

	var before := progress
	if clip in dancing.DANCES or clip == "cow":
		dancing.play(delta)
		return
	if clip in MOVES:
		var pace := 1.0
		if clip == "settle" and state != "sleep":
			pace = -1.3  # getting up again
		elif clip == "settledown" and state != "perch":
			pace = -2.0
		elif clip == "plonk" and state != "view":
			pace = -1.3
		elif (clip in dancing.DANCE_STEPS or clip == "cowon") and not dancing.going_up:
			pace = -1.0
		elif clip == "peton" and state != "pet":
			pace = -1.0
		elif clip == "rollon" and not (state == "pet" and petting.treating):
			pace = -1.3  # back onto his feet
		elif clip == "stalk" and state != "pounce":
			pace = -2.5  # thinks better of it
		elif clip in ["spring", "fumble"] and state != "pounce":
			pace = 1.8
		elif clip == "circle" and state not in ["circle", "sleep"]:
			pace = 2.0  # woken while circling: hurry round
		if is_rushing():
			pace *= RUSH_MOVES
		progress += delta * pace / MOVES[clip]
		if progress >= 1.0 or progress <= 0.0:
			_finish(progress >= 1.0)
		return

	_pace = move_toward(_pace, (RUSH_TROT if is_rushing() else TROT) if state == "go" else 1.0, delta * (6.0 if is_rushing() else 1.5))
	var pace := 1.0
	if clip == "walk":
		pace = _pace
	elif clip == "fly" and is_rushing():
		pace = RUSH_FLAPS
	elif clip == "view" and state != "view":
		pace = 3.0  # get to where the pictures match
	elif clip == "idle" and state in ["pet", "pounce"]:
		pace = 5.0  # get to where the pictures match
	elif clip in ["pet", "roll"] and state != "pet":
		pace = 2.5
	progress += delta * pace / {"pet": 1.6, "roll": 1.5, "idle": IDLE_CYCLE, "walk": WALK_CYCLE, "fly": 1.0 / FLAPS_PER_SECOND, "coiled": BREATH_CYCLE, "dangle": 4.2, "view": 5.0, "held": 0.9, "tumble": 0.5}[clip]
	var wrapped := progress >= 1.0
	progress = fposmod(progress, 1.0)
	match clip:
		"idle":
			if state == "pet":
				if wrapped or (before < 0.5 and progress >= 0.5):
					_leave_standing()
			elif wrapped and state != "idle":
				_leave_standing()
		"pet":  # the rubbing is level half way round as well as at the start
			var level := wrapped or (before < 0.5 and progress >= 0.5)
			if level and state != "pet":
				begin("peton", 1.0)
			elif wrapped and petting.treating:
				begin("rollon")
		"roll":
			if wrapped and not (state == "pet" and petting.treating):
				begin("rollon", 1.0)
		"coiled":
			if state != "sleep":  # the breathing is slight enough to wake at any point
				begin("settle", 1.0)
		"view":
			if state != "view":
				if wrapped or is_rushing():
					begin("plonk", 1.0)
			elif wrapped:
				var roll: float = randf() - watching.REACTION_CHANCE[menu.chaos]
				if roll < 0.0:
					begin(watching.REACTIONS.pick_random())
				elif roll < watching.PEEK_CHANCE:
					begin("peek")
		"dangle":
			if state != "perch":
				begin("settledown", 1.0)
		"walk":
			if wrapped or (before < 0.5 and progress >= 0.5):
				_step_taken(0.0 if wrapped else 0.5)
		"fly":
			if wrapped and wants_turn:
				_begin_turn()
			elif wrapped and state == "perch" and perching.is_over():
				perching.is_on = true
				perching.ride = []
				landing_from = altitude - perching.height()
				begin("land")
			elif wrapped and not _stays_up() and altitude <= LANDING_HEIGHT:
				landing_from = altitude
				begin("land")


func begin(next: String, from := 0.0) -> void:
	clip = next
	progress = from


func _begin_turn() -> void:
	wants_turn = false
	begin(("flyturn" if clip == "fly" else "turn") + ("back" if direction > 0 else ""))
	direction = -direction


func _leave_standing() -> void:
	if perching.is_on:
		if state == "perch":
			begin("settledown")
		else:  # everything else happens on the ground, so fly down first
			perching.forget()
			begin("takeoff")
		return
	match state:
		"talk":
			begin("idle")
		"pounce":
			if pouncing.is_behind(pointer()):
				begin("setoff")
			else:
				pouncing.begin()
		"pet":
			begin("peton")
		"fly":
			begin("takeoff")
		"sleep":
			begin("settle")
		"view":
			begin("plonk")
		"dance":
			dancing.going_up = true
			begin("cue")
		"fire", "blast":
			begin("fire")
		"sneeze", "dizzy", "toast":
			begin(state)
		"fetch", "leave", "steal", "visit", "perch", "hunt":
			begin("takeoff")
		"drop":
			hoard.add(errands.loot, Vector2(get_window().position) + errands.loot_sprite.position)
			errands.loot = ""
			start("idle")
			begin("idle")
		"go":
			var distance := absf(errands.target_x - x)
			if distance > errands.FAR:
				errands.coming_down = false
				begin("takeoff")
			elif distance <= errands.NEAR and errands.target_facing in [0, direction]:
				start(errands.then)
				_leave_standing()
			else:
				begin("setoff")
		"idle":
			begin("idle")
		_:
			begin("setoff")


## Called each half cycle of the walk, when one of the back feet lifts.
func _step_taken(phase: float) -> void:
	if state == "go":
		var ahead := (errands.target_x - x) * direction
		if absf(ahead) <= errands.NEAR and errands.target_facing in [0, direction]:
			start(errands.then)
		else:
			wants_turn = ahead < -errands.NEAR or absf(ahead) <= errands.NEAR
	if state == "pounce":  # turn round to it first, then stop
		wants_turn = pouncing.is_behind(pointer())
	# Mirrored pictures swap the near and far legs, which puts them half a cycle out.
	if phase == (0.0 if direction < 0 else 0.5):
		if wants_turn:
			_begin_turn()
			return
		if state == "circle":
			begin("circle")
			return
	if state == "pounce" and wants_turn:
		return  # walk on until the step it turns on
	var too_far := state == "go" and absf(errands.target_x - x) > errands.FAR
	if too_far or state not in ["walk", "potter", "circle", "go"]:
		begin("halthalf" if phase == 0.5 else "halt")


func _finish(at_end: bool) -> void:
	# Where the walk carries on from after turning or circling.
	var phase := 0.0 if direction < 0 else 0.5
	match clip:
		"setoff":
			begin("walk")
		"takeoff":
			begin("fly", 0.4)
		"flyturn", "flyturnback":
			begin("fly")
		"turn", "turnback":
			begin("walk", phase)
			if state in ["go", "pounce"]:
				_step_taken(phase)
		"circle":
			if state == "circle":
				start("sleep")
			begin("walk", phase)
			_step_taken(phase)
		"fire":
			if state in ["fire", "blast"]:
				start("idle")
			_leave_standing()
		"settle":
			if at_end:
				begin("coiled")
			else:
				_leave_standing()
		"settledown":
			if at_end:
				begin("dangle")
			else:
				_leave_standing()
		"slip":
			perching.fall_off()
		"plonk":
			if at_end:
				begin("view")
			else:
				_leave_standing()
		"peek", "laugh", "fright", "cheer":
			begin("view")
		"cue", "bopdown", "spinup":
			# The level reached: this step's dance, or the one below after going back down.
			var level := dancing.DANCE_STEPS.find(clip) - (0 if at_end else 1)
			if level < 0:
				_leave_standing()
			else:
				dancing.next_step(level)
		"cowon":
			if at_end:
				begin("cow")
			else:
				dancing.next_step(0)
		"stalk":
			# A button held down or a full screen calls it off. A pointer that has moved
			# makes him go for where it was, and miss.
			if state == "pounce" and at_end and not hotkey.busy:
				var dodged := Vector2(pointer() - pouncing.prey).length() > pouncing.DODGE
				begin("fumble" if dodged or randf() < pouncing.FUMBLE_CHANCE else "spring")
			else:
				if state == "pounce":
					start("idle")
				_leave_standing()
		"spring", "fumble":
			if state == "pounce":
				start("idle")
			_leave_standing()
		"peton":
			if at_end:
				begin("pet")
			else:
				_leave_standing()
		"rollon":
			begin("roll" if at_end else "pet")
		"pickup":
			begin("held")
		"letgo":
			begin("fly")
		"splat":  # peel off and drop
			begin("tumble")
			throwing.speed = Vector2(-throwing.wall) * 110.0
			throwing.spin = signf(throwing.spin) * 4.0
			throwing.middle -= Vector2(throwing.wall) * 0.3 * throwing.reach()
		"dazed":
			start("deliver" if errands.loot else "idle")
			_leave_standing()
		_:  # halted or landed
			_leave_standing()


func _move(delta: float) -> void:
	if state == "held":
		throwing.hang(delta)
		return
	if clip == "slip":  # hanging in the air for a moment
		place_window(Vector2i(roundi(x - margin), roundi(DisplayServer.screen_get_usable_rect(screen).end.y - soles - altitude)))
		return
	if perching.is_on:
		perching.ride_along(delta)
		return
	if state == "thrown" and clip != "dazed":
		throwing.hurtle(delta)
		return
	angle = move_toward(angle, 0.0, delta * 5.0)
	squash = move_toward(squash, 0.0, delta * 2.5)
	if clip in pouncing.POUNCES:
		# A click while he has it pinned sends him off it at once.
		if clip == "spring" and hotkey.busy and pouncing.time_in(clip, progress) > 0.7 and pouncing.time_in(clip, progress) < 0.87:
			progress = inverse_lerp(0.54, 1.0, 0.87)
		pouncing.move()
		return
	var area := DisplayServer.screen_get_usable_rect(screen)
	var window := get_window()
	var speed := 0.0
	var heading := float(direction)
	match clip:
		"sneeze":  # shoved back, fast and then slowing
			var u := clampf(inverse_lerp(0.58, 0.72, progress), 0.0, 1.0)
			speed = -RECOIL * NORMAL_SCALE * menu.size_factor * 6.0 * u * (1.0 - u) / (0.14 * MOVES["sneeze"])
		"walk":
			speed = _walk_speed * _pace
		"setoff":
			speed = _walk_speed * smoothstep(0.0, 1.0, progress)
		"halt", "halthalf":
			speed = _walk_speed * smoothstep(1.0, 0.0, progress)
		"takeoff":
			var off := smoothstep(0.55, 1.0, progress)
			speed = fly_speed() * off
			altitude += _climb_speed() * off * delta
		"land":
			speed = fly_speed() * smoothstep(0.5, 0.0, progress)
			altitude = landing_from * smoothstep(0.4, 0.0, progress)
		"turn", "turnback", "flyturn", "flyturnback":
			# The window follows the curve: slowing, then setting off back.
			speed = fly_speed() if clip.begins_with("fly") else _walk_speed
			heading = -direction * cos(PI * lerpf(progress, smoothstep(0.0, 1.0, progress), 0.6))
	if clip.begins_with("fly"):
		speed = fly_speed()
		if state == "steal":
			speed = stealing.swoop(delta)
		elif state == "hunt":
			speed = defending.hunt(delta)
		elif state == "perch":
			speed = perching.approach()
		var target := cruise_altitude if _stays_up() else LANDING_HEIGHT * 0.9
		altitude = move_toward(altitude, target, _climb_speed() * delta)

	var left_edge := area.position.x
	var right_edge := area.end.x - size.x
	var inside := x >= left_edge and x <= right_edge
	if state == "fetch" and not inside and clip == "fly" and is_out_of_sight():
		errands.away_left -= delta
		if errands.away_left <= 0.0:
			errands.come_back_with_loot()
	else:
		x += heading * speed * delta

	# Turning waits for the right moment in the step or wingbeat, so ask early.
	var ahead := (x - left_edge) if direction < 0 else (right_edge - x)
	if state == "fetch" or (state == "leave" and errands.exit):
		wants_turn = direction != errands.exit
	elif state == "visit":
		wants_turn = direction != errands.exit
		if clip == "fly":
			errands.cross_over()
			area = DisplayServer.screen_get_usable_rect(screen)
	elif state == "go":
		if clip == "fly":
			wants_turn = inside and (errands.target_x - x) * direction < -40.0
	elif state in ["steal", "perch", "hunt"]:
		pass  # stealing.swoop and perching.approach decide
	elif clip == "walk" and ahead < _walk_speed * (WALK_CYCLE + 0.4):
		wants_turn = true
	elif clip == "fly" and ahead < FLY_SPEED * (1.0 / FLAPS_PER_SECOND + 0.4):
		wants_turn = true
	if inside and state not in ["fetch", "visit"] and not (state == "leave" and errands.exit):
		x = clampf(x, left_edge, right_edge)
	if state == "leave" and clip.begins_with("fly") and leaving.is_gone():
		leaving.vanish()
		return
	place_window(Vector2i(roundi(x - margin), roundi(area.end.y - soles - altitude)))
	if stealing.has_pointer:
		stealing.pointer_put = Vector2i(mouth_on_screen())
		_put_pointer(stealing.pointer_put)


func mouth_on_screen() -> Vector2:
	return Vector2(get_window().position) + mouth()[0]


## How high to fly for the mouth to be level with this point on the screen.
func height_to_reach(y: float) -> float:
	var area := DisplayServer.screen_get_usable_rect(screen)
	return area.end.y - soles + mouths["fly"][0][0].y - y


func pointer() -> Vector2i:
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
	if state == "go" and not errands.coming_down:
		var area := DisplayServer.screen_get_usable_rect(screen)
		var ahead := (errands.target_x - x) * direction
		var inside := x >= area.position.x and x <= area.end.x - size.x
		var run := altitude * FLY_SPEED / CLIMB_SPEED + (150.0 if is_rushing() else 90.0)
		errands.coming_down = inside and (absf(ahead) < 200.0 or (ahead > 0.0 and ahead < run))
	return state in ["fly", "fetch", "leave", "steal", "visit", "perch", "hunt"] or (state == "go" and not errands.coming_down)


func is_out_of_sight() -> bool:
	var area := DisplayServer.screen_get_usable_rect(screen)
	return x < area.position.x - size.x - 20.0 or x > area.end.x + 20.0


func is_top_free() -> bool:
	var area := DisplayServer.screen_get_usable_rect(screen)
	return _is_clear(Rect2i(area.position.x, area.position.y - 210, area.size.x, 200))


## The screen edges with no other screen beyond them, where Bramble can vanish.
func free_edges() -> Array[int]:
	var area := DisplayServer.screen_get_usable_rect(screen)
	var free: Array[int] = []
	for side: int in [-1, 1]:
		var beyond := Rect2i(area.end.x + 10 if side > 0 else area.position.x - 210, area.position.y, 200, area.size.y)
		if _is_clear(beyond):
			free.append(side)
	return free


## The screen next to this one on a side, or -1.
func neighbour(side: int) -> int:
	var area := DisplayServer.screen_get_usable_rect(screen)
	var beyond := Rect2i(area.end.x + 10 if side > 0 else area.position.x - 210, area.position.y, 200, area.size.y)
	for other in DisplayServer.get_screen_count():
		if other != screen and beyond.intersects(DisplayServer.screen_get_usable_rect(other)):
			return other
	return -1


func screen_at(point: Vector2) -> int:
	for i in DisplayServer.get_screen_count():
		if Rect2(DisplayServer.screen_get_position(i), DisplayServer.screen_get_size(i)).has_point(point):
			return i
	return -1


## Whether no other screen shows this part of the desktop.
func _is_clear(part: Rect2i) -> bool:
	for other in DisplayServer.get_screen_count():
		if other != screen and part.intersects(Rect2i(DisplayServer.screen_get_position(other), DisplayServer.screen_get_size(other))):
			return false
	return true


func _next_state() -> String:
	if errands.loot:
		return "deliver"
	if state in ["walk", "idle"] and dancing.can_dance():
		return "dance"
	if state in ["walk", "idle", "fly"] and watching.can_watch() and (watching.is_curious or randf() < 0.5):
		watching.is_curious = false
		return "watch"
	match state:
		"walk", "idle":
			return _pick_next(HABITS[menu.chaos][state])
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
		if activity in ["fire", "sneeze", "toast"] and not fire.has_room():
			continue
		if activity == "fetch" and (hoard.is_full() or not free_edges()):
			continue
		if activity == "visit" and ((neighbour(-1) < 0 and neighbour(1) < 0) or watching.video.get("full", false)):
			continue
		if activity == "steal" and not stealing.can_steal():
			continue
		if activity == "perch" and not perching.find():
			continue
		possible[activity] = weights[activity]
		total += weights[activity]
	var roll := randf() * total
	for activity: String in possible:
		roll -= possible[activity]
		if roll < 0.0:
			if activity == "bed":  # sometimes on top of the treasure
				return "nest" if hoard.pieces and randf() < 0.5 else "potter"
			return activity
	return "walk"


func start(wanted: String) -> void:
	if wanted == "watch" and (not watching.video or watching.video.full):
		wanted = "idle"
	if (wanted in ["nest", "guard", "hunt", "deliver", "fetch"] and screen != errands.home) or (wanted == "watch" and watching.video_screen() != screen):
		errands.after = wanted
		wanted = "visit" if errands.way_there() else "idle"
	elif wanted != "visit":
		errands.after = ""
	if state == "view" and wanted != "view":
		watching.rest = watching.VIDEO_REST
	if state == "dance" and wanted != "dance":
		dancing.rest = dancing.DANCE_REST[menu.chaos]
	if state == "talk" and wanted != "talk":
		talking.words = ""
		bubble.hush()
	fire.blow = -1.0
	if wanted == "hunt":
		defending.time_left = defending.HUNT_SECONDS
	if wanted == "watch":
		watching.go_and_watch()
		return
	if wanted == "deliver":
		errands.go(errands.beside_hoard(0.0), hoard.side(), "drop")
		return
	if wanted == "nest":
		errands.go(errands.hoard_middle() - size.x / 2.0, 0, "circle")
		return
	if wanted == "guard":
		errands.go(errands.beside_hoard(70.0 * ratio), hoard.side(), "blast")
		return
	if state == "steal" or wanted == "steal":
		stealing.has_pointer = false
		stealing.time_left = stealing.CHASE_SECONDS
		stealing.rest = stealing.STEAL_REST
		hotkey.watch(wanted == "steal" or menu.visible)
	if wanted == "perch" and not perching.choose():
		wanted = "fly"
	elif wanted != "perch" and not perching.is_on:
		perching.forget()
	if wanted == "pounce":
		hotkey.watch(true)
	elif state == "pounce":
		hotkey.watch(wanted == "steal" or menu.visible)
		pouncing.rest = pouncing.POUNCE_REST[menu.chaos]
	if wanted in ["walk", "idle"]:
		hotkey.look_for_perches()  # so that it is known by the time this ends
	if wanted == "dance" and state != "dance":
		dancing.cow = randf() < dancing.cow_chance
	state = wanted
	var lasts: Vector2 = DURATIONS.get(wanted, Vector2.ZERO)
	state_left = randf_range(lasts.x, lasts.y)
	if wanted in ["walk", "idle", "sleep", "perch"]:
		state_left *= PATIENCE[menu.chaos]
	if wanted == "dance":
		state_left *= dancing.DANCE_BURST[menu.chaos]
	if wanted == "fetch":
		var edges := free_edges()
		errands.exit = edges.pick_random() if edges else hoard.side()
		errands.away_left = errands.AWAY_SECONDS
	if wanted == "visit":
		var sides: Array = [-1, 1].filter(func(side: int) -> bool: return neighbour(side) >= 0)
		errands.exit = errands.way_there() if errands.after else (sides.pick_random() if sides else 0)
	# A turn asked for earlier, such as by pottering, is no longer wanted.
	wants_turn = wanted in ["walk", "fly"] and randf() < 0.3
	if wanted in ["fly", "fetch", "go", "visit"]:
		var area := DisplayServer.screen_get_usable_rect(screen)
		var highest := maxf(area.size.y - size.y, 0.0)
		cruise_altitude = minf(randf_range(120.0, 400.0), highest)


## Which picture to draw: [animation, frame number, mirrored to face right].
func _pick() -> Array:
	var count: int = counts[clip]
	var right := direction > 0
	match clip:
		"turnback", "flyturnback":
			# Made from left to right like the others, so these play in reverse.
			return [clip, clampi(int((1.0 - progress) * count), 0, count - 1), false]
		"turn", "flyturn":
			right = false
		"circle":
			# The pictures turn a full circle, starting and ending facing left.
			var offset := 0.5 if right else 0.0
			return [clip, int(fposmod(offset + minf(progress, 0.999), 1.0) * count), false]
	if clip == "fly" and fire.blow >= 0.0:
		return ["flyfire", clampi(int(progress * count), 0, count - 1), right]
	if clip == "idle" and state == "talk" and bubble.mouth:
		return ["talk%d" % bubble.mouth, clampi(int(progress * count), 0, count - 1), right]
	return [clip, clampi(int(progress * count), 0, count - 1), right]


func _show() -> void:
	var picked := _pick()
	var animation: String = picked[0]
	var mirrored: bool = picked[2]
	var lift := sin(hop / 0.4 * PI) * HOP_HEIGHT if hop > 0.0 else 0.0
	sprite.texture = _picture(animation, picked[1])
	sprite.flip_h = mirrored
	sprite.centered = false
	# Turned and squashed about the point that stays put: where Bramble is held or
	# touching something.
	var art := NORMAL_SCALE * menu.size_factor
	var pivot := Vector2(throwing.MIDDLE.x, soles / art)
	if animation in ["pickup", "held", "letgo"]:
		pivot = throwing.GRIP
	elif animation == "tumble":
		pivot = throwing.MIDDLE
	elif animation == "splat":
		pivot = throwing.WALL
	var spot := pivot * art
	if mirrored:
		spot.x = size.x - spot.x
	sprite.offset = -spot / ratio
	sprite.position = spot + Vector2(margin, -lift)
	if animation in perching.PERCHED:
		sprite.position += perching.shift(mirrored)
	sprite.scale = Vector2(1.0 - squash, 1.0 + squash * 0.15) * ratio
	if animation == "splat":
		sprite.position = Vector2(sprite.position.x, size.y / 2.0) if throwing.wall.x else Vector2(margin + size.x / 2.0, 1.0)
	elif squash:  # squashed downwards, by landing
		sprite.scale = Vector2(1.0 + squash * 0.3, 1.0 - squash) * ratio
	if animation in pouncing.POUNCES:
		var t := pouncing.time_in(animation, progress)
		sprite.position += pouncing.shift(mirrored)
		sprite.scale = pouncing.squashed(animation, t) * ratio
		var lands: float = pouncing.LANDINGS.get(animation, 2.0)
		if t >= lands and pouncing.last_time < lands and altitude < 5.0:
			_dust.position = sprite.position - pouncing.shift(mirrored)
			_dust.puff()
		pouncing.last_time = t
	else:
		pouncing.last_time = 0.0
	var turned := throwing.held_angle() if state == "held" else angle
	sprite.rotation = turned

	errands.loot_sprite.visible = errands.loot != ""
	if errands.loot:
		errands.loot_sprite.texture = hoard.texture(errands.loot)
		errands.loot_sprite.scale = Vector2.ONE * hoard.PIECE / errands.loot_sprite.texture.get_width()
		errands.loot_sprite.position = sprite.position + ((mouth()[0] - spot - Vector2(margin, 0)) * sprite.scale / ratio).rotated(turned) + Vector2(0, 5.0)
		errands.loot_sprite.rotation = sin(time * 6.0) * 0.2

	var dizzy := animation == "fumble" and pouncing.time_in(animation, progress) > 0.75 and pouncing.time_in(animation, progress) < 0.9
	_stars.visible = (animation == "dazed" and progress > 0.05 and progress < 0.34) or dizzy or (animation == "dizzy" and progress > 0.62 and progress < 0.92)
	if _stars.visible:
		var crown: Vector2 = mouths[animation][picked[1]][2]
		_stars.position = Vector2((size.x - crown.x if mirrored else crown.x) + margin, crown.y - 2.0)
		if dizzy:
			_stars.position += pouncing.shift(mirrored)

	if animation in ANTICS:
		_antics.show_antic(animation, progress, mouths[animation][picked[1]], mirrored, size.x, margin, NORMAL_SCALE * menu.size_factor)
	else:
		_antics.show_antic()

	_hearts.visible = petting.stroked
	if petting.stroked:
		var head := Vector2(size.x * 0.3, size.y * 0.5)  # curled up or lying on a window
		if animation not in ["coiled", "dangle", "settle", "settledown"]:
			# The top of the head, or for older pictures, a little above the mouth.
			var spots: PackedVector2Array = mouths[animation][picked[1]]
			head = spots[2] if spots.size() > 2 else spots[0] - Vector2(0, 25.0 * ratio)
		if mirrored:
			head.x = size.x - head.x
		_hearts.scale = Vector2.ONE * ratio
		_hearts.position = Vector2(head.x + margin, maxf(head.y, 46.0 * ratio))
	var asleep := (animation == "coiled" and state == "sleep") or (animation == "dangle" and state == "perch")
	for i in _snores.size():
		var rise := fposmod(time * 0.4 + i / 3.0, 1.0)
		var at := Vector2(0.3 - rise * 0.14, 0.52 - rise * 0.25) * size
		if mirrored:
			at.x = size.x - at.x - 10.0
		_snores[i].position = at + Vector2(margin, 0)
		_snores[i].modulate.a = sin(rise * PI)
		_snores[i].visible = asleep

	_set_shape(animation, mirrored)


## The click area. Windows also clips drawing to it, so it covers the whole
## animation, the hop, and the sleeping z's.
func _set_shape(animation: String, mirrored: bool) -> void:
	var key := "%s %s %s %s %s" % [animation, mirrored, errands.loot, petting.stroked, animation == "flyfire"]
	if key == _shape_key:
		return
	_shape_key = key
	var points := PackedVector2Array()
	for point: Vector2 in _hulls[animation]:
		var across := size.x - point.x if mirrored else point.x
		points.append(Vector2(across, point.y))
		points.append(Vector2(across, point.y - HOP_HEIGHT))
	if animation in perching.PERCHED:
		for i in points.size():
			points[i] += perching.shift(mirrored)
	if animation in pouncing.POUNCES:  # shifted like the picture, with room for squashing it
		var foot := Vector2(size.x / 2.0, soles)
		for i in points.size():
			points[i] = foot + (points[i] - foot) * Vector2(1.17, 1.1) + pouncing.shift(mirrored)
	if animation in ["coiled", "dangle"]:
		for corner: Vector2 in [Vector2(0.1, 0.2), Vector2(0.4, 0.2), Vector2(0.4, 0.62)]:
			var across := 1.0 - corner.x if mirrored else corner.x
			points.append(Vector2(across, corner.y) * size)
	if errands.loot:
		for spot: PackedVector2Array in mouths[animation]:
			var at := Vector2(size.x - spot[0].x if mirrored else spot[0].x, spot[0].y + 5.0)
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				points.append(at + corner * hoard.PIECE * 0.7)
	if animation in ["fire", "sneeze", "toast"]:  # room in front for flames and the stick
		for corner: Vector2 in [Vector2(-margin, 0), Vector2(-margin, size.y), Vector2(size.x * 0.3, size.y)]:
			points.append(Vector2(size.x - corner.x if mirrored else corner.x, corner.y))
	if petting.stroked:  # room for the hearts
		for corner: Vector2 in [Vector2(-margin * 0.5, 0.0), Vector2(size.x + margin * 0.5, 0.0)]:
			points.append(corner)
	if animation in throwing.LOOSE or animation == "flyfire":
		points = [Vector2(-margin, 0), Vector2(size.x + margin, 0), size + Vector2(margin, 0), Vector2(-margin, size.y)]
	for i in points.size():
		points[i].x += margin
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
			throwing.press_at = pointer()
		elif state == "held":
			throwing.let_go()
		elif throwing.pressed:
			_click()
		throwing.pressed = event.pressed
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT and state != "held":
			_open_menu(pointer())


func _click() -> void:
	if state == "thrown":
		return
	voice.play("chirp")
	if state == "pounce":
		if clip not in ["spring", "fumble"]:
			start("idle")
	elif state in ["potter", "circle", "sleep", "perch", "view", "dance", "pet", "talk"]:
		start("idle")
	elif clip in ["idle", "walk"]:
		hop = 0.4


func _save_snapshot() -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	# Report anything drawn outside the click shape, which Windows would cut off.
	var image := get_viewport().get_texture().get_image()
	var shape := get_window().mouse_passthrough_polygon
	var clipped := 0
	for row in image.get_height():
		for column in image.get_width():
			if image.get_pixel(column, row).a > 0.2 and not Geometry2D.is_point_in_polygon(Vector2(column + 0.5, row + 0.5), shape):
				clipped += 1
	print("clipped pixels: ", clipped)
	var error := image.save_png(snapshot_path)
	get_tree().quit(0 if error == OK else 1)
