extends Window
## Your pointer, on fire: flames lick up off it and embers drop as it moves, in a
## click-through window that follows it. The pointer itself is not touched. Shake it
## to put the fire out.

const LIFE := 7.0
## How long the last smoke hangs about.
const AFTER := 0.9
## How hard it has to be shaken, and how fast that is forgiven, in pixels.
const SHAKE := 650.0
const FORGIVE := 260.0
const AREA := Vector2(200, 210)
## Where the tip of the pointer is in the window.
const TIP := Vector2(100, 100)
const INK := Color("2b2321")
const ORANGE := Color("e0662a")
const YELLOW := Color("f3b13c")
const CREAM := Color("fbeeb8")
const SMOKE := Color("6d6862")
## Each flame: where it stands by the arrow, its height, width and timing.
const FLAMES := [[Vector2(3, 7), 34.0, 7.0, 0.0], [Vector2(10, 15), 27.0, 6.0, 2.0], [Vector2(0, 15), 22.0, 5.0, 4.0]]

var pointer := DisplayServer.mouse_get_position
var age := 0.0
var shaken := 0.0
## When it went out, or below zero while it burns.
var out_at := -1.0
var _scale := 1.0
var _canvas := Node2D.new()
## Each is [position on screen, velocity, age, life, radius, is smoke].
var _bits: Array[Array] = []
var _last := Vector2.ZERO
var _owed := 0.0


func _init() -> void:
	borderless = true
	transparent = true
	transparent_bg = true
	always_on_top = true
	unfocusable = true
	unresizable = true
	transient = false
	mouse_passthrough = true
	visible = false
	title = "Bramble's fire on your pointer"


func start(factor: float) -> void:
	_scale = factor
	size = Vector2i((AREA * factor).ceil())
	_last = Vector2(pointer.call())
	_place()


func _ready() -> void:
	_canvas.scale = Vector2.ONE * _scale
	_canvas.draw.connect(_draw_fire)
	add_child(_canvas)
	visible = true


func is_burning() -> bool:
	return out_at < 0.0


func _place() -> void:
	position = Vector2i((_last - TIP * _scale).round())


func _process(delta: float) -> void:
	age += delta
	var at := Vector2(pointer.call())
	var moved := at.distance_to(_last)
	_last = at
	_place()
	if is_burning():
		shaken = maxf(shaken + moved - FORGIVE * delta, 0.0)
		if age >= LIFE or shaken > SHAKE:
			out_at = age
			for i in 12:
				_add(at + Vector2(randf_range(-8, 8), randf_range(0, 14)) * _scale, Vector2(randf_range(-20, 20), randf_range(-60, -20)), randf_range(0.5, 0.85), randf_range(3, 7), true)
		else:  # embers, more of them the faster it goes
			_owed += delta * 8.0 + moved * 0.08
			while _owed >= 1.0:
				_owed -= 1.0
				_add(at + Vector2(randf_range(0, 10), randf_range(4, 14)) * _scale, Vector2(randf_range(-18, 18), randf_range(10, 45)), randf_range(0.4, 0.8), randf_range(1.5, 3.0), false)
	elif age - out_at >= AFTER:
		queue_free()
	for bit in _bits:
		bit[2] += delta
		bit[0] += bit[1] * _scale * delta
	_bits = _bits.filter(func(bit: Array) -> bool: return bit[2] < bit[3])
	_canvas.queue_redraw()


func _add(at: Vector2, speed: Vector2, life: float, radius: float, smoke: bool) -> void:
	_bits.append([at, speed, 0.0, life, radius, smoke])


func _draw_fire() -> void:
	if is_burning():
		for flame: Array in FLAMES:
			var flicker: float = 1.0 + 0.22 * sin(age * 19.0 + flame[3])
			var lean: float = sin(age * 13.0 + flame[3]) * 4.0
			# Ink round the outside, then orange, yellow and cream.
			_tongue(TIP + flame[0], flame[1] * flicker + 2.0, flame[2] + 1.5, lean, INK)
			for layer: Array in [[1.0, ORANGE], [0.66, YELLOW], [0.34, CREAM]]:
				_tongue(TIP + flame[0], flame[1] * flicker * layer[0], flame[2] * layer[0], lean * layer[0], layer[1])
	for bit in _bits:
		var old: float = bit[2] / bit[3]
		var at: Vector2 = (bit[0] - Vector2(position)) / _scale
		if bit[5]:
			_canvas.draw_circle(at, bit[4] * (1.0 + old), Color(SMOKE, 0.75 * (1.0 - old)))
		else:
			_canvas.draw_circle(at, bit[4], CREAM if old < 0.25 else YELLOW if old < 0.5 else ORANGE)


## A flame standing on "base": a round bottom and a tip that leans.
func _tongue(base: Vector2, height: float, half: float, lean: float, colour: Color) -> void:
	var points := PackedVector2Array()
	for i in 9:  # the round bottom, from right to left
		var angle := PI * i / 8.0
		points.append(base + Vector2(cos(angle), sin(angle)) * half)
	var tip := base + Vector2(lean, -height)
	for i in range(1, 8):  # up the left side to the tip
		var t := i / 8.0
		points.append((base + Vector2(-half, 0)).bezier_interpolate(base + Vector2(-half * 1.1, -height * 0.35), base + Vector2(-half * 0.5, -height * 0.55), tip, t))
	points.append(tip)
	for i in range(1, 8):  # and down the right
		var t := i / 8.0
		points.append(tip.bezier_interpolate(base + Vector2(half * 0.6, -height * 0.5), base + Vector2(half * 1.1, -height * 0.3), base + Vector2(half, 0), t))
	_canvas.draw_colored_polygon(points, colour)
