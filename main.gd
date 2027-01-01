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
## How close counts as being there.
const NEAR := 16.0
## The corner that the hoard is in: 1 is right, -1 is left.
const HOARD_SIDE := 1
const AWAY_SECONDS := 2.0
## Before sleeping Bramble wanders a little, turns back, then circles on the spot.
const POTTER_SECONDS := 7.0

## Movements that play once, in seconds. Each joins two poses, so the pictures
## never jump: standing, mid-walk, mid-flight and curled up.
const MOVES := {
	"setoff": 0.5, "halt": 0.5, "halthalf": 0.5,
	"takeoff": 0.75, "land": 0.8,
	"turn": 1.2, "turnback": 1.2, "flyturn": 1.2, "flyturnback": 1.2,
	"circle": 2.6, "settle": 3.2, "fire": 2.2,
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
	"nest": Vector2(0, 0),
	"steal": Vector2(0, 0),
}

## What Bramble likes to do after walking or idling, for each level of chaos.
const HABITS := [
	{"walk": {"idle": 85, "fly": 15}, "idle": {"walk": 60, "bed": 32, "fly": 8}},
	{"walk": {"idle": 55, "fly": 30, "fire": 15}, "idle": {"walk": 35, "bed": 17, "fly": 18, "fire": 15, "fetch": 15}},
	{"walk": {"idle": 25, "fly": 35, "fire": 30, "steal": 10}, "idle": {"walk": 15, "bed": 5, "fly": 20, "fire": 25, "fetch": 20, "steal": 15}},
]
## How long the quiet activities last, against DURATIONS.
const PATIENCE := [1.6, 1.0, 0.5]

var _frames := {}
## Set by the size on the menu. "ratio" is against ART_SCALE, where distances were tuned.
var _ratio := 1.0
## Empty room on both sides of the picture, for the flames.
var _margin := 0.0
var _walk_speed := 0.0
var _menu := preload("res://menu.gd").new()
var _hotkey := preload("res://hotkey.gd").new()
var _voice := preload("res://voice.gd").new()
## Outlines and mouths as rendered, before scaling.
var _raw := {}
## Outline of each animation in screen pixels, facing left.
var _hulls := {}
## Where the mouth is in each picture, and a point ahead of it, by animation.
var _mouths := {}
var _sprite := Sprite2D.new()
var _flames := preload("res://flames.gd").new()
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
var _hoard := preload("res://hoard.gd").new()
var _screen := 0
var _time := 0.0
var _hop := 0.0
var _x := 0.0
var _shape_key := ""
var _snapshot_path := ""


func _ready() -> void:
	_load_frames()
	_screen = get_window().current_screen
	add_child(_menu)
	add_child(_voice)
	_resize()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_sprite)
	add_child(_flames)
	_loot_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_loot_sprite)
	_add_snores()

	# "--snapshot <file> <progress> <clip>" saves one frame and quits.
	# "--state <activity>" starts Bramble off doing that.
	var args := OS.get_cmdline_user_args()
	if args.size() == 4 and args[0] == "--snapshot":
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

	var area := DisplayServer.screen_get_usable_rect(_screen)
	var window := get_window()
	_x = area.end.x - _size.x - 40
	window.position = Vector2i(int(_x - _margin), roundi(area.end.y - _floor))
	_hoard.position = Vector2i(area.end.x - _hoard.size.x if HOARD_SIDE > 0 else area.position.x, area.end.y - _hoard.size.y)
	_hotkey.pressed.connect(_on_hotkey)
	_hotkey.settled.connect(_menu.show_hotkey)
	add_child(_hotkey)
	_menu.changed.connect(_on_menu_changed)
	_menu.quit_chosen.connect(get_tree().quit)
	_hoard.poked.connect(_on_hoard_poked)
	_hoard.landed.connect(_voice.play.bind("clink"))
	_hoard.visibility_changed.connect(_stay_in_front)
	add_child(_hoard)
	_stay_in_front()
	if args.size() == 2 and args[0] == "--state" and args[1] in DURATIONS:
		# Asking for sleep shows the whole bedtime routine.
		_start("potter" if args[1] == "sleep" else args[1])
	_leave_standing()


func _load_frames() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/small/frames.json"))
	for animation: String in data:
		var textures: Array[Texture2D] = []
		for i in int(data[animation].count):
			textures.append(load("res://art/small/%s/%03d.png" % [animation, i]))
		_frames[animation] = textures
	_raw = data


## Fits everything to the size on the menu, keeping Bramble's middle where it was.
func _resize() -> void:
	var art := NORMAL_SCALE * _menu.size_factor
	_ratio = art / ART_SCALE
	_margin = 130.0 * _ratio
	_walk_speed = WALK_SPEED * art
	var middle := _x + _size.x / 2.0
	_size = (_frames["idle"][0].get_size() * _ratio).round()
	_x = middle - _size.x / 2.0
	for animation: String in _raw:
		var hull := PackedVector2Array()
		for point: Array in _raw[animation].hull:
			hull.append(Vector2(point[0], point[1]) * art)
		_hulls[animation] = hull
		_mouths[animation] = []
		for spot: Array in _raw[animation].get("mouth", []):
			_mouths[animation].append(PackedVector2Array([Vector2(spot[0], spot[1]) * art, Vector2(spot[2], spot[3]) * art]))
	_floor = _lowest("idle") - 5.0 * art
	_sprite.scale = Vector2.ONE * _ratio
	_voice.pitch = 1.0 / sqrt(_menu.size_factor)
	_flames.scale = Vector2.ONE * _ratio
	_flames.put_out()
	_shape_key = ""
	get_window().size = Vector2i(roundi(_size.x + 2.0 * _margin), int(_size.y))


func _on_menu_changed() -> void:
	if not is_equal_approx(_ratio, NORMAL_SCALE * _menu.size_factor / ART_SCALE):
		_resize()
	if _state == "steal":
		_start("fly")


func _lowest(animation: String) -> float:
	var lowest := 0.0
	for point: Vector2 in _hulls[animation]:
		lowest = maxf(lowest, point.y)
	return lowest


func _process(delta: float) -> void:
	if _snapshot_path:
		return
	if _state == "away":
		return
	_time += delta
	_hop = maxf(_hop - delta, 0.0)
	_steal_rest = maxf(_steal_rest - delta, 0.0)
	var clip := _clip
	var before := _progress
	_play(delta)
	if _clip == clip:
		if _clip != "coiled" or _state == "sleep":
			_voice.follow(_clip, before, _progress)
	elif clip == "coiled":
		_voice.stop("snore")
	_move(delta)
	if _clip == "fire":
		_breathe_fire(delta)
	elif not _flames.is_out():
		_flames.put_out()
	_show()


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
		var cursor := Vector2(DisplayServer.mouse_get_position() - get_window().position)
		heading = heading.rotated(clampf(heading.angle_to(cursor - mouth[0]), -0.7, 0.7))
		if heading.y > 0.5:  # any steeper and the flames would go through the floor
			heading = Vector2(signf(heading.x) * sqrt(0.75), 0.5)
	var strength := smoothstep(0.37, 0.44, _progress) * smoothstep(0.74, 0.68, _progress)
	_flames.advance(delta, from, heading, strength)
	var before := _progress - delta / MOVES["fire"]
	for at: float in [0.76, 0.79, 0.82]:
		if before < at and _progress >= at:
			_flames.smoke(from, heading)


## Somebody touched the treasure, or the pointer is there for the taking.
func _rushing() -> bool:
	return (_state == "steal" and not _has_pointer) or _state == "leave" or (_state == "go" and _then == "blast") or (_state == "blast" and _clip != "fire")


func _fly_speed() -> float:
	return FLY_SPEED * (RUSH_FLIGHT if _rushing() else 1.0)


func _climb_speed() -> float:
	if _state == "leave":
		return CLIMB_SPEED * LEAVING_CLIMB
	return CLIMB_SPEED * (RUSH_FLIGHT if _rushing() else 1.0)


## Moves the current clip on. Changes happen only where the pictures match.
func _play(delta: float) -> void:
	if _clip == {"potter": "walk", "sleep": "coiled"}.get(_state, _state):
		_state_left -= delta
		if _state == "potter" and _state_left < POTTER_SECONDS * 0.45 and _state_left + delta >= POTTER_SECONDS * 0.45:
			_wants_turn = true
		if _state_left <= 0.0:
			_start(_next_state())

	var before := _progress
	if _clip in MOVES:
		var pace := 1.0
		if _clip == "settle" and _state != "sleep":
			pace = -1.3  # getting up again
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
	_progress += delta * pace / {"idle": IDLE_CYCLE, "walk": WALK_CYCLE, "fly": 1.0 / FLAPS_PER_SECOND, "coiled": BREATH_CYCLE}[_clip]
	var wrapped := _progress >= 1.0
	_progress = fposmod(_progress, 1.0)
	match _clip:
		"idle":
			if wrapped and _state != "idle":
				_leave_standing()
		"coiled":
			if _state != "sleep":  # the breathing is slight enough to wake at any point
				_begin("settle", 1.0)
		"walk":
			if wrapped or (before < 0.5 and _progress >= 0.5):
				_step_taken(0.0 if wrapped else 0.5)
		"fly":
			if wrapped and _wants_turn:
				_begin_turn()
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
	match _state:
		"fly":
			_begin("takeoff")
		"sleep":
			_begin("settle")
		"fire", "blast":
			_begin("fire")
		"fetch", "leave", "steal":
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
	# Mirrored pictures swap the near and far legs, which puts them half a cycle out.
	if phase == (0.0 if _direction < 0 else 0.5):
		if _wants_turn:
			_begin_turn()
			return
		if _state == "circle":
			_begin("circle")
			return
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
			if _state == "go":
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
		_:  # halted or landed
			_leave_standing()


func _move(delta: float) -> void:
	var area := DisplayServer.screen_get_usable_rect(_screen)
	var window := get_window()
	var speed := 0.0
	var heading := float(_direction)
	match _clip:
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
		speed = _swoop(delta) if _state == "steal" else _fly_speed()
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
	elif _state == "go":
		if _clip == "fly":
			_wants_turn = inside and (_target_x - _x) * _direction < -40.0
	elif _state == "steal":
		pass  # _swoop decides
	elif _clip == "walk" and ahead < _walk_speed * (WALK_CYCLE + 0.4):
		_wants_turn = true
	elif _clip == "fly" and ahead < FLY_SPEED * (1.0 / FLAPS_PER_SECOND + 0.4):
		_wants_turn = true
	if inside and _state != "fetch" and not (_state == "leave" and _exit):
		_x = clampf(_x, left_edge, right_edge)
	if _state == "leave" and _clip.begins_with("fly") and _is_gone():
		_vanish()
		return
	window.position = Vector2i(roundi(_x - _margin), roundi(area.end.y - _floor - _altitude))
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
	return _state in ["fly", "fetch", "leave", "steal"] or (_state == "go" and not _coming_down)


func _is_out_of_sight() -> bool:
	var area := DisplayServer.screen_get_usable_rect(_screen)
	return _x < area.position.x - _size.x - 20.0 or _x > area.end.x + 20.0


## Sends Bramble and the treasure away, or calls them back.
func _on_hotkey() -> void:
	match _state:
		"away":
			_come_back()
		"leave":  # changed your mind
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
	get_window().position = area.position - get_window().size - Vector2i(50, 50)


func _come_back() -> void:
	var area := DisplayServer.screen_get_usable_rect(_screen)
	var edges := _free_edges()
	var side: int = edges.pick_random() if edges else HOARD_SIDE
	_x = area.position.x - _size.x - 20.0 if side < 0 else area.end.x + 20.0
	if not edges:
		_x = clampf(_x, area.position.x, area.end.x - _size.x)
	_direction = -side
	_altitude = 200.0
	_sprite.visible = true
	_hoard.away = false
	_begin("fly")
	if _loot:  # it was carrying something when it was sent away
		_go(_beside_hoard(0.0), HOARD_SIDE, "drop")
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


## Whether no other screen shows this part of the desktop.
func _is_clear(part: Rect2i) -> bool:
	for other in DisplayServer.get_screen_count():
		if other != _screen and part.intersects(Rect2i(DisplayServer.screen_get_position(other), DisplayServer.screen_get_size(other))):
			return false
	return true


func _come_back_with_loot() -> void:
	_loot = _hoard.KINDS.pick_random()
	_direction = -_exit
	_go(_beside_hoard(0.0), HOARD_SIDE, "drop")
	_cruise_altitude = minf(_cruise_altitude, 160.0)


func _hoard_middle() -> float:
	return _hoard.position.x + _hoard.size.x / 2.0


## Where to stand, facing the hoard, with the mouth this far short of its middle.
func _beside_hoard(gap: float) -> float:
	var mouth: float = _mouths["idle"][0][0].x
	if HOARD_SIDE > 0:
		return _hoard_middle() - (_size.x - mouth) - gap
	return _hoard_middle() - mouth + gap


func _on_hoard_poked() -> void:
	# Not while away or carrying something, nor when already on the way.
	if _loot or _state in ["fetch", "blast", "leave", "away"] or (_state == "go" and _then == "blast"):
		return
	_voice.play("growl")
	_start("guard")
	_cruise_altitude = 70.0  # no time to climb


func _go(x: float, facing: int, then: String) -> void:
	var area := DisplayServer.screen_get_usable_rect(_screen)
	_start("go")
	_target_x = clampf(x, area.position.x, area.end.x - _size.x)
	_target_facing = facing
	_then = then
	_coming_down = false


func _next_state() -> String:
	match _state:
		"walk", "idle":
			return _pick_next(HABITS[_menu.chaos][_state])
		"potter":
			return "circle"
		"circle":
			return "sleep"
	return "idle"


## Picks one of the activities that are possible now, by their weights.
func _pick_next(weights: Dictionary) -> String:
	var possible := {}
	var total := 0.0
	for activity: String in weights:
		if activity == "fire" and not _has_room_for_fire():
			continue
		if activity == "fetch" and (_hoard.is_full() or not _free_edges()):
			continue
		if activity == "steal" and not _can_steal():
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
	if state == "nest":
		_go(_hoard_middle() - _size.x / 2.0, 0, "circle")
		return
	if state == "guard":
		_go(_beside_hoard(70.0 * _ratio), HOARD_SIDE, "blast")
		return
	if _state == "steal" or state == "steal":
		_has_pointer = false
		_steal_left = CHASE_SECONDS
		_steal_rest = STEAL_REST
		_hotkey.watch(state == "steal")
	_state = state
	var lasts: Vector2 = DURATIONS.get(state, Vector2.ZERO)
	_state_left = randf_range(lasts.x, lasts.y)
	if state in ["walk", "idle", "sleep"]:
		_state_left *= PATIENCE[_menu.chaos]
	if state == "fetch":
		var edges := _free_edges()
		_exit = edges.pick_random() if edges else HOARD_SIDE
		_away_left = AWAY_SECONDS
	# A turn asked for earlier, such as by pottering, is no longer wanted.
	_wants_turn = state in ["walk", "fly"] and randf() < 0.3
	if state in ["fly", "fetch", "go"]:
		var area := DisplayServer.screen_get_usable_rect(_screen)
		var highest := maxf(area.size.y - get_window().size.y, 0.0)
		_cruise_altitude = minf(randf_range(120.0, 400.0), highest)


## Which picture to draw: [animation, frame number, mirrored to face right].
func _pick() -> Array:
	var count: int = _frames[_clip].size()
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
	return [_clip, clampi(int(_progress * count), 0, count - 1), right]


func _show() -> void:
	var picked := _pick()
	var animation: String = picked[0]
	var mirrored: bool = picked[2]
	var hop := sin(_hop / 0.4 * PI) * HOP_HEIGHT if _hop > 0.0 else 0.0
	_sprite.texture = _frames[animation][picked[1]]
	_sprite.flip_h = mirrored
	_sprite.centered = false
	_sprite.position = Vector2(_margin, -hop)

	_loot_sprite.visible = _loot != ""
	if _loot:
		_loot_sprite.texture = _hoard.texture(_loot)
		_loot_sprite.scale = Vector2.ONE * _hoard.PIECE / _loot_sprite.texture.get_width()
		_loot_sprite.position = _mouth()[0] + Vector2(0, 5.0 - hop)
		_loot_sprite.rotation = sin(_time * 6.0) * 0.2

	var asleep := animation == "coiled" and _state == "sleep"
	for i in _snores.size():
		var rise := fposmod(_time * 0.4 + i / 3.0, 1.0)
		var at := Vector2(0.3 - rise * 0.14, 0.52 - rise * 0.25) * _size
		if mirrored:
			at.x = _size.x - at.x - 10.0
		_snores[i].position = at + Vector2(_margin, 0)
		_snores[i].modulate.a = sin(rise * PI)
		_snores[i].visible = asleep

	_set_shape(animation, mirrored)


## The click area. Windows also clips drawing to it, so it covers the whole
## animation, the hop, and the sleeping z's.
func _set_shape(animation: String, mirrored: bool) -> void:
	var key := "%s %s %s" % [animation, mirrored, _loot]
	if key == _shape_key:
		return
	_shape_key = key
	var points := PackedVector2Array()
	for point: Vector2 in _hulls[animation]:
		var x := _size.x - point.x if mirrored else point.x
		points.append(Vector2(x, point.y))
		points.append(Vector2(x, point.y - HOP_HEIGHT))
	if animation == "coiled":
		for corner: Vector2 in [Vector2(0.1, 0.2), Vector2(0.4, 0.2), Vector2(0.4, 0.62)]:
			var x := 1.0 - corner.x if mirrored else corner.x
			points.append(Vector2(x, corner.y) * _size)
	if _loot:
		for spot: PackedVector2Array in _mouths[animation]:
			var at := Vector2(_size.x - spot[0].x if mirrored else spot[0].x, spot[0].y + 5.0)
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				points.append(at + corner * _hoard.PIECE * 0.7)
	if animation == "fire":
		for corner: Vector2 in [Vector2(-_margin, 0), Vector2(-_margin, _size.y), Vector2(_size.x * 0.3, _size.y)]:
			points.append(Vector2(_size.x - corner.x if mirrored else corner.x, corner.y))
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
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_voice.play("chirp")
			if _state in ["potter", "circle", "sleep"]:
				_start("idle")
			elif _clip in ["idle", "walk"]:
				_hop = 0.4
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_menu.open(DisplayServer.mouse_get_position(), DisplayServer.screen_get_usable_rect(_screen))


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
