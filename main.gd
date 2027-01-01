extends Node2D
## Bramble walks, waits, naps and flies around the screen in a small transparent window.
## The animations are pictures rendered from 3D models by tools/bake.py.

## Screen pixels per pixel of the rendered pictures.
const SCALE := 0.45
## Empty room on both sides of the picture, for the flames.
const MARGIN := 130.0
const WALK_CYCLE := 1.0
const IDLE_CYCLE := 4.0
const FLAPS_PER_SECOND := 1.6
const BREATH_CYCLE := 3.6
## Window speed that matches the planted feet: 0.17 model units (190 picture
## pixels each) travelled in the 65% of a step that a foot is on the ground.
const WALK_SPEED := 0.17 * 190.0 * SCALE / (0.65 * WALK_CYCLE)
const FLY_SPEED := 130.0
const CLIMB_SPEED := 110.0
## Bramble glides this high until the wings are up, then lands.
const LANDING_HEIGHT := 26.0
const HOP_HEIGHT := 6.0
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
}

var _frames := {}
## Outline of each animation in screen pixels, facing left.
var _hulls := {}
## Where the mouth is in each fire picture, and a point ahead of it.
var _mouths: Array[PackedVector2Array] = []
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
var _time := 0.0
var _hop := 0.0
var _x := 0.0
var _shape_key := ""
var _snapshot_path := ""


func _ready() -> void:
	_load_frames()
	_size = _frames["idle"][0].get_size()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(_sprite)
	add_child(_flames)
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
		_show()
		_save_snapshot()
		return

	var area := DisplayServer.screen_get_usable_rect()
	var window := get_window()
	_x = area.end.x - _size.x - 40
	window.position = Vector2i(int(_x - MARGIN), roundi(area.end.y - _floor))
	if args.size() == 2 and args[0] == "--state" and args[1] in DURATIONS:
		# Asking for sleep shows the whole bedtime routine.
		_start("potter" if args[1] == "sleep" else args[1])
	_leave_standing()


func _load_frames() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/frames/frames.json"))
	for animation: String in data:
		var textures: Array[Texture2D] = []
		for i in int(data[animation].count):
			var image: Image = load("res://art/frames/%s/%03d.png" % [animation, i]).get_image()
			image.convert(Image.FORMAT_RGBA8)
			# Shrink once here: sharper than scaling while drawing, and uses less memory.
			image.fix_alpha_edges()
			image.resize(roundi(image.get_width() * SCALE), roundi(image.get_height() * SCALE), Image.INTERPOLATE_LANCZOS)
			textures.append(ImageTexture.create_from_image(image))
		_frames[animation] = textures
		var hull := PackedVector2Array()
		for point: Array in data[animation].hull:
			hull.append(Vector2(point[0], point[1]) * SCALE)
		_hulls[animation] = hull
		for spot: Array in data[animation].get("mouth", []):
			_mouths.append(PackedVector2Array([Vector2(spot[0], spot[1]) * SCALE, Vector2(spot[2], spot[3]) * SCALE]))
	_floor = _lowest("idle") - 5.0 * SCALE


func _lowest(animation: String) -> float:
	var lowest := 0.0
	for point: Vector2 in _hulls[animation]:
		lowest = maxf(lowest, point.y)
	return lowest


func _process(delta: float) -> void:
	if _snapshot_path:
		return
	_time += delta
	_hop = maxf(_hop - delta, 0.0)
	_play(delta)
	_move(delta)
	if _clip == "fire":
		_breathe_fire(delta)
	elif not _flames.is_out():
		_flames.put_out()
	_show()


## Blows flames from the mouth, which moves with the pictures, then a little smoke.
func _breathe_fire(delta: float) -> void:
	var mouth := _mouths[clampi(int(_progress * _mouths.size()), 0, _mouths.size() - 1)]
	var from := mouth[0]
	var heading := mouth[1] - mouth[0]
	if _direction > 0:
		from.x = _size.x - from.x
		heading.x = -heading.x
	from.x += MARGIN
	var strength := smoothstep(0.37, 0.44, _progress) * smoothstep(0.74, 0.68, _progress)
	_flames.advance(delta, from, heading.normalized(), strength)
	var before := _progress - delta / MOVES["fire"]
	for at: float in [0.76, 0.79, 0.82]:
		if before < at and _progress >= at:
			_flames.smoke(from, heading.normalized())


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
		_progress += delta * pace / MOVES[_clip]
		if _progress >= 1.0 or _progress <= 0.0:
			_finish(_progress >= 1.0)
		return

	_progress += delta / {"idle": IDLE_CYCLE, "walk": WALK_CYCLE, "fly": 1.0 / FLAPS_PER_SECOND, "coiled": BREATH_CYCLE}[_clip]
	var wrapped := _progress >= 1.0
	_progress = fposmod(_progress, 1.0)
	match _clip:
		"idle":
			if wrapped and _state != "idle":
				_leave_standing()
		"coiled":
			if wrapped and _state != "sleep":
				_begin("settle", 1.0)
		"walk":
			if wrapped or (before < 0.5 and _progress >= 0.5):
				_step_taken(0.0 if wrapped else 0.5)
		"fly":
			if wrapped and _wants_turn:
				_begin_turn()
			elif wrapped and _state != "fly" and _altitude <= LANDING_HEIGHT:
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
		"fire":
			_begin("fire")
		"idle":
			_begin("idle")
		_:
			_begin("setoff")


## Called each half cycle of the walk, when one of the back feet lifts.
func _step_taken(phase: float) -> void:
	# Mirrored pictures swap the near and far legs, which puts them half a cycle out.
	if phase == (0.0 if _direction < 0 else 0.5):
		if _wants_turn:
			_begin_turn()
			return
		if _state == "circle":
			_begin("circle")
			return
	if _state not in ["walk", "potter", "circle"]:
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
		"circle":
			if _state == "circle":
				_start("sleep")
			_begin("walk", phase)
			_step_taken(phase)
		"fire":
			if _state == "fire":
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
	var area := DisplayServer.screen_get_usable_rect()
	var window := get_window()
	var speed := 0.0
	var heading := float(_direction)
	match _clip:
		"walk":
			speed = WALK_SPEED
		"setoff":
			speed = WALK_SPEED * smoothstep(0.0, 1.0, _progress)
		"halt", "halthalf":
			speed = WALK_SPEED * smoothstep(1.0, 0.0, _progress)
		"takeoff":
			var off := smoothstep(0.55, 1.0, _progress)
			speed = FLY_SPEED * off
			_altitude += CLIMB_SPEED * off * delta
		"land":
			speed = FLY_SPEED * smoothstep(0.5, 0.0, _progress)
			_altitude = _landing_from * smoothstep(0.4, 0.0, _progress)
		"turn", "turnback", "flyturn", "flyturnback":
			# The window follows the curve: slowing, then setting off back.
			speed = FLY_SPEED if _clip.begins_with("fly") else WALK_SPEED
			heading = -_direction * cos(PI * lerpf(_progress, smoothstep(0.0, 1.0, _progress), 0.6))
	if _clip.begins_with("fly"):
		speed = FLY_SPEED
		var target := _cruise_altitude if _state == "fly" else LANDING_HEIGHT * 0.9
		_altitude = move_toward(_altitude, target, CLIMB_SPEED * delta)

	_x += heading * speed * delta
	# Turning waits for the right moment in the step or wingbeat, so ask early.
	var right_edge := area.end.x - _size.x
	var ahead := (_x - area.position.x) if _direction < 0 else (right_edge - _x)
	if _clip == "walk" and ahead < WALK_SPEED * (WALK_CYCLE + 0.4):
		_wants_turn = true
	elif _clip == "fly" and ahead < FLY_SPEED * (1.0 / FLAPS_PER_SECOND + 0.4):
		_wants_turn = true
	_x = clampf(_x, area.position.x, right_edge)
	window.position = Vector2i(roundi(_x - MARGIN), roundi(area.end.y - _floor - _altitude))


func _next_state() -> String:
	var roll := randf()
	match _state:
		"walk":
			if roll < 0.15 and _has_room_for_fire():
				return "fire"
			return "idle" if roll < 0.7 else "fly"
		"idle":
			if roll < 0.15 and _has_room_for_fire():
				return "fire"
			if roll < 0.6:
				return "walk"
			return "potter" if roll < 0.8 else "fly"
		"potter":
			return "circle"
		"circle":
			return "sleep"
	return "idle"


## Flames would go off the screen if Bramble were facing a nearby edge.
func _has_room_for_fire() -> bool:
	var area := DisplayServer.screen_get_usable_rect()
	return (_x - area.position.x if _direction < 0 else area.end.x - _size.x - _x) > MARGIN


func _start(state: String) -> void:
	_state = state
	_state_left = randf_range(DURATIONS[state].x, DURATIONS[state].y)
	# A turn asked for earlier, such as by pottering, is no longer wanted.
	_wants_turn = state in ["walk", "fly"] and randf() < 0.3
	if state == "fly":
		var area := DisplayServer.screen_get_usable_rect()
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
	_sprite.position = Vector2(MARGIN, -hop)

	var asleep := animation == "coiled" and _state == "sleep"
	for i in _snores.size():
		var rise := fposmod(_time * 0.4 + i / 3.0, 1.0)
		var at := Vector2(0.3 - rise * 0.14, 0.52 - rise * 0.25) * _size
		if mirrored:
			at.x = _size.x - at.x - 10.0
		_snores[i].position = at + Vector2(MARGIN, 0)
		_snores[i].modulate.a = sin(rise * PI)
		_snores[i].visible = asleep

	_set_shape(animation, mirrored)


## The click area. Windows also clips drawing to it, so it covers the whole
## animation, the hop, and the sleeping z's.
func _set_shape(animation: String, mirrored: bool) -> void:
	var key := "%s %s" % [animation, mirrored]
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
	if animation == "fire":
		for corner: Vector2 in [Vector2(-MARGIN, 0), Vector2(-MARGIN, _size.y), Vector2(_size.x * 0.3, _size.y)]:
			points.append(Vector2(_size.x - corner.x if mirrored else corner.x, corner.y))
	for i in points.size():
		points[i].x += MARGIN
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
			if _state in ["potter", "circle", "sleep"]:
				_start("idle")
			elif _clip in ["idle", "walk"]:
				_hop = 0.4
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			get_tree().quit()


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
