extends Node2D
## Bramble walks, waits, naps and flies around the screen in a small transparent window.
## This starts him up and decides what he does next. The rest is in parts, one for each thing he does.

## Frames a second while keeping still, and while sent away. Moving about, it is an even
## share of the screen's own rate, near 60.
const STILL_FPS := 30
const AWAY_FPS := 10
## Clips that are still enough for that, unless the window is moving.
const STILL := ["idle", "coiled", "dangle", "view"]
## Before sleeping Bramble wanders a little, turns back, then circles on the spot.
const POTTER_SECONDS := 7.0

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
var gaming := preload("res://src/behaviours/gaming.gd").new(self)
var dancing := preload("res://src/behaviours/dancing.gd").new(self)
var perching := preload("res://src/behaviours/perching.gd").new(self)
var throwing := preload("res://src/behaviours/throwing.gd").new(self)
var screens := preload("res://src/system/screens.gd").new(self)
var look := preload("res://src/bramble/look.gd").new(self)
var movement := preload("res://src/bramble/movement.gd").new(self)

var menu := preload("res://src/system/menu.gd").new()
var hotkey := preload("res://src/system/hotkey.gd").new()
var voice := preload("res://src/speech/voice.gd").new()
var _tray: StatusIndicator

## What Bramble wants to do, and for how much longer.
var state := "walk"
var state_left := 8.0
## What is playing: a loop (idle, walk, fly, coiled) or one of the MOVES in movement.gd.
var clip := "idle"
## How far through it is, from 0 to 1.
var progress := 0.0
var direction := -1
var altitude := 0.0
var hoard := preload("res://src/hoard/hoard.gd").new()
var screen := 0
## What he says about what you are doing, and the bubble it appears in.
var chatter := preload("res://src/speech/chatter.gd").new()
var bubble := preload("res://src/speech/bubble.gd").new()
var _events := preload("res://src/speech/events.gd").new()
var time := 0.0
var hop := 0.0
var x := 0.0
var snapshot_path := ""


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var is_snapshot := args.size() == 4 and args[0] == "--snapshot"
	menu.watch_with(hotkey)
	if not is_snapshot:
		_settle_in()
	look.read_frames()
	screen = get_window().current_screen
	errands.home = screen
	add_child(menu)
	add_child(voice)
	look.resize()
	look.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(look.sprite)
	add_child(fire.flames)
	add_child(look.antics)
	errands.loot_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(errands.loot_sprite)
	look.add_snores()
	add_child(look.stars)
	add_child(look.hearts)
	add_child(look.dust)
	look.hearts.visible = false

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
				progress += 1.0 / 60.0 / movement.MOVES["fire"]
				fire.breathe(1.0 / 60.0)
		hoard.free()
		hotkey.free()
		look.show()
		_save_snapshot()
		return

	# Draw only when something has changed.
	OS.low_processor_usage_mode = true
	var area := DisplayServer.screen_get_usable_rect(screen)
	x = area.end.x - look.size.x - 40
	movement.place_window(Vector2i(int(x - look.margin), roundi(area.end.y - look.soles)))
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
	hotkey.game_seen.connect(func(at: Rect2i, full_screen: bool, title: String) -> void:
		if menu.chatter:
			gaming.on_game_seen(at, full_screen, title))
	hotkey.game_gone.connect(gaming.on_game_gone)
	hotkey.program_named.connect(menu.show_program)
	hotkey.tell("music on" if menu.dance else "music off")
	add_child(chatter)
	add_child(bubble)
	add_child(_events)
	_events.happened.connect(talking.on_event)
	_events.watch(menu.chatter, menu.projects)
	hotkey.game_quit.connect(func() -> void:
		if menu.chatter:
			chatter.notice("quit"))
	hotkey.pc_noticed.connect(func(what: String) -> void:
		if menu.chatter:
			chatter.notice("pc_" + what))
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
	menu.lines_chosen.connect(chatter.edit_own)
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
	movement.leave_standing()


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


func _on_menu_changed() -> void:
	if not is_equal_approx(look.ratio, look.NORMAL_SCALE * menu.size_factor / look.ART_SCALE):
		look.resize()
	if state == "steal":
		start("fly")
	hotkey.tell("videos on" if menu.videos else "videos off")
	hotkey.tell("music on" if menu.dance else "music off")
	if not menu.dance:
		dancing.on_music_gone()
	hotkey.tell("notice on" if menu.chatter else "notice off")
	_events.watch(menu.chatter, menu.projects)
	if not menu.chatter:
		gaming.on_game_gone()
	if menu.talk == 0:
		bubble.hush()
	if not menu.chatter or menu.talk == 0:
		chatter.reset()
		if state == "talk":
			start("idle")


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
	gaming.mind(delta)
	var playing := clip
	var before := progress
	movement.play(delta)
	if clip == playing:
		if (clip != "coiled" or state == "sleep") and (clip != "dangle" or state == "perch"):
			voice.follow(clip, before, progress)
	elif playing in ["coiled", "dangle"]:
		voice.stop("snore")
	movement.move(delta)
	if clip == "fire":
		fire.breathe(delta)
	elif clip == "sneeze":
		fire.sneeze(delta)
	elif fire.blow >= 0.0:
		fire.breathe_in_flight(delta)
	elif fire.huffing:  # a puff of smoke, for too much fuss
		fire.flames.advance(delta, look.mouth()[0] / look.ratio, look.mouth()[1], 0.0)
		fire.huffing = not fire.flames.is_out()
	elif not fire.flames.is_out():
		fire.flames.put_out()
	look.show()


## Draws often only while it shows.
func _set_frame_rate() -> void:
	var rate := STILL_FPS
	if throwing.pressed or defending.burn or state in ["held", "thrown"]:
		rate = 0  # as often as the screen does
	elif menu.visible or (state != "away" and (clip not in STILL or hop > 0.0 or time - movement.moved_at < 0.5)):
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


func pointer() -> Vector2i:
	return DisplayServer.mouse_get_position()


func put_pointer(at: Vector2i) -> void:
	# Godot counts from whichever of our windows was used last, so check and correct.
	var local := at - get_window().position
	DisplayServer.warp_mouse(local)
	var off := at - DisplayServer.mouse_get_position()
	if off != Vector2i.ZERO:
		DisplayServer.warp_mouse(local + off)


func next_state() -> String:
	if errands.loot:
		return "deliver"
	if state in ["walk", "idle", "fly"] and gaming.is_taking_turns() and not perching.is_on:
		return gaming.take_turn()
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
		if activity == "fetch" and (hoard.is_full() or not screens.free_edges()):
			continue
		if activity == "visit" and ((screens.neighbour(-1) < 0 and screens.neighbour(1) < 0) or watching.video.get("full", false)):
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
	if (wanted in ["nest", "guard", "hunt", "deliver", "fetch"] and screen != errands.home) or (wanted == "watch" and watching.target_screen() != screen):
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
		errands.go(errands.hoard_middle() - look.size.x / 2.0, 0, "circle")
		return
	if wanted == "guard":
		errands.go(errands.beside_hoard(70.0 * look.ratio), hoard.side(), "blast")
		return
	if state == "steal" or wanted == "steal":
		stealing.has_pointer = false
		stealing.time_left = stealing.CHASE_SECONDS
		stealing.rest = stealing.STEAL_REST
		hotkey.watch(wanted == "steal" or menu.visible)
		if wanted == "steal":
			talking.quip("chase")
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
		var edges := screens.free_edges()
		errands.exit = edges.pick_random() if edges else hoard.side()
		errands.away_left = errands.AWAY_SECONDS
	if wanted == "visit":
		var sides: Array = [-1, 1].filter(func(side: int) -> bool: return screens.neighbour(side) >= 0)
		errands.exit = errands.way_there() if errands.after else (sides.pick_random() if sides else 0)
	# A turn asked for earlier, such as by pottering, is no longer wanted.
	movement.wants_turn = wanted in ["walk", "fly"] and randf() < 0.3
	if wanted in ["fly", "fetch", "go", "visit"]:
		var area := DisplayServer.screen_get_usable_rect(screen)
		var highest := maxf(area.size.y - look.size.y, 0.0)
		movement.cruise_altitude = minf(randf_range(120.0, 400.0), highest)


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
		var asleep := state == "sleep"
		if state in ["view", "dance"]:
			gaming.put_off()
		start("idle")
		if asleep:
			talking.quip("woken")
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
