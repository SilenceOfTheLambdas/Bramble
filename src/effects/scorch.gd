extends Window
## A mark where Bramble's fire ended, in a click-through window of its own: little flames on a
## charred patch, which die down to soot. Wiggling the pointer over it rubs it away.

const LIFE := 60.0
const FADE := 3.0
## After this the flames and embers are over, and nothing moves.
const SETTLED := 9.0
## Redrawing a window costs a lot, so the flames flicker like a cartoon's.
const FLICKER := 12.0
const AREA := Vector2(140, 165)
const MIDDLE := Vector2(70, 100)
const REACH := 60.0
## How far the pointer has to travel over the mark to rub it all away.
const RUB := 700.0
const INK := Color("2b2321")
const CHAR := Color("17110f")
const ORANGE := Color("e0662a")
const YELLOW := Color("f3b13c")
const CREAM := Color("fbeeb8")
const SMOKE := Color("8d8a84")

var age := 0.0
var rubbed := 0.0
var pointer := DisplayServer.mouse_get_position
var _scale := 1.0
var _canvas := Node2D.new()
## Each is [position, velocity, age].
var _dust: Array[Array] = []
var _last := Vector2.INF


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
	title = "Bramble's scorch mark"


## "at" is the middle of the mark on the screen.
func place(at: Vector2, factor: float) -> void:
	_scale = factor
	size = Vector2i((AREA * factor).ceil())
	position = Vector2i((at - MIDDLE * factor).round())


func _ready() -> void:
	_canvas.scale = Vector2.ONE * _scale
	_canvas.draw.connect(_draw_mark)
	add_child(_canvas)
	visible = true


func _process(delta: float) -> void:
	var before := _strength()
	age += delta
	_rub()
	for speck in _dust:
		speck[2] += delta
		speck[0] += speck[1] * delta
		speck[1].y += 90.0 * delta
	var had_dust := not _dust.is_empty()
	_dust = _dust.filter(func(speck: Array) -> bool: return speck[2] < 0.5)
	if age >= LIFE or (rubbed >= 1.0 and _dust.is_empty()):
		queue_free()
	elif had_dust or _strength() != before or age < 0.4 or (age < SETTLED and int(age * FLICKER) != int((age - delta) * FLICKER)):
		_canvas.queue_redraw()


func _rub() -> void:
	var at := Vector2(pointer.call() - position) / _scale
	if at.distance_to(MIDDLE) > REACH:
		_last = Vector2.INF
		return
	if _last != Vector2.INF and rubbed < 1.0:
		var moved := at.distance_to(_last)
		rubbed += moved / RUB
		for i in ceili(moved / 9.0):
			_dust.append([at + Vector2(randf_range(-10, 10), 0), Vector2(randf_range(-30, 30), randf_range(-50, 0)), 0.0])
	_last = at


## How solid the mark still is, from 0 to 1.
func _strength() -> float:
	return clampf((LIFE - age) / FADE, 0.0, 1.0) * clampf(1.0 - rubbed, 0.0, 1.0)


func _noise(n: float) -> float:
	return fposmod(sin(n * 127.1) * 43758.5453, 1.0)


func _blob(radius: float, points: int, rough: float, seed_: int) -> PackedVector2Array:
	var outline := PackedVector2Array()
	for i in points:
		var out := radius * (1.0 + (-rough if i % 2 else rough) * (0.4 + _noise(seed_ + i)))
		outline.append(Vector2.from_angle(TAU * i / points) * out * Vector2(1.0, 0.86))
	return outline


func _fill(outline: PackedVector2Array, colour: Color) -> void:
	_canvas.draw_colored_polygon(outline, colour)
	outline.append(outline[0])
	_canvas.draw_polyline(outline, colour, 1.0, true)


func _dot(at: Vector2, radius: float, colour: Color) -> void:
	if radius > 0.2:
		_canvas.draw_circle(at, radius, colour, true, -1.0, true)


func _flame(foot: Vector2, height: float, seed_: float) -> void:
	var wide := height * 0.42
	var lean := sin(age * 9.0 + seed_) * wide * 0.5
	for layer: Array in [[1.25, INK], [1.0, ORANGE], [0.66, YELLOW], [0.34, CREAM]]:
		var k: float = layer[0]
		var h := height * k * (0.93 if k > 1.0 else 1.0)
		var w := wide * k
		var tip := foot + Vector2(lean * k, -h)
		var right := foot + Vector2(w * 0.75, 0)
		var left := foot - Vector2(w * 0.75, 0)
		var outline := PackedVector2Array()
		for i in 8:
			outline.append(tip.bezier_interpolate(foot + Vector2(w * 0.4, -h * 0.55), foot + Vector2(w, -h * 0.35), right, i / 8.0))
		for i in 6:
			var t := i / 6.0
			outline.append(right.lerp(foot + Vector2(0, w * 0.8), t).lerp((foot + Vector2(0, w * 0.8)).lerp(left, t), t))
		for i in 8:
			outline.append(left.bezier_interpolate(foot + Vector2(-w, -h * 0.35), foot + Vector2(-w * 0.4, -h * 0.55), tip, i / 8.0))
		_fill(outline, layer[1])


func _draw_mark() -> void:
	_canvas.modulate.a = _strength()
	var pop := 1.0 + 0.25 * sin(clampf(age / 0.3, 0.0, 1.0) * PI)
	var radius := 38.0 * smoothstep(0.0, 1.0, age / 0.18) * pop
	_canvas.draw_set_transform(MIDDLE)
	if radius > 1.0:
		_fill(_blob(radius, 26, 0.22, 3), INK)
		_fill(_blob(radius * 0.62, 18, 0.16, 40), CHAR)
		for i in 7:
			var out := Vector2.from_angle(_noise(i + 9) * TAU) * radius * (1.25 + 0.4 * _noise(i)) * Vector2(1.0, 0.86)
			_dot(out, 2.0 + 3.0 * _noise(i + 2), INK)
	# Embers show as the flames die, then cool.
	var hot := smoothstep(2.5, 3.5, age) * (1.0 - smoothstep(5.0, 8.0, age))
	for i in 11:
		var at := Vector2.from_angle(_noise(i + 50) * TAU) * radius * (0.35 + 0.6 * _noise(i + 60)) * Vector2(1.0, 0.86)
		var glow := hot * (0.6 + 0.4 * sin(age * 11.0 + i * 4.0))
		if glow > 0.05:
			_dot(at, 4.0 * glow, ORANGE)
			_dot(at, 2.0 * glow, CREAM)
	var burn := (1.0 - smoothstep(3.0, 5.0, age)) * smoothstep(0.0, 0.25, age)
	var flames := [[-19.0, 2.0, 25.0], [2.0, -4.0, 40.0], [21.0, 5.0, 22.0], [-4.0, 10.0, 17.0]]
	for i in flames.size():
		var k := burn * (0.8 + 0.2 * sin(age * 13.0 + i * 2.4))
		if k > 0.08:
			_flame(Vector2(flames[i][0], flames[i][1]), flames[i][2] * k, i * 2.0)
	if burn > 0.2:
		for i in 5:
			var up := fposmod(age * 0.9 + _noise(i), 1.0)
			_dot(Vector2((_noise(i + 3) - 0.5) * 50.0, -10.0 - up * 55.0), 2.0 * (1.0 - up), YELLOW)
	var smoking := smoothstep(2.5, 3.7, age) * (1.0 - smoothstep(5.5, 8.0, age))
	for i in 5:
		var up := fposmod(age * 0.55 + _noise(90 + i), 1.0)
		var puff := sin(up * PI) * (5.0 + 5.0 * _noise(i)) * smoking
		if puff >= 1.0:
			var at := Vector2((_noise(90 + i * 3) - 0.5) * 46.0 + sin(up * 5.0 + i) * 7.0, -8.0 - up * 70.0)
			_dot(at, puff + 2.0, INK)
			_dot(at, puff, SMOKE)
	_canvas.draw_set_transform(Vector2.ZERO)
	for speck in _dust:
		_dot(speck[0], 3.0 * (1.0 - speck[2] * 2.0) + 1.0, Color("5a4d48"))
