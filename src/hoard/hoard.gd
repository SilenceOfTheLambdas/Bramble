extends Window
## Bramble's treasure: a pile on the floor of the screen, in a window of its own.
## It is only a drawing, and is remembered between runs. Drag it along the floor to move it.

signal poked
signal landed
## It has been dragged somewhere else.
signal moved

const KINDS := ["coin", "coin", "coin", "ruby", "sapphire", "goblet", "crown", "ring"]
## How many pieces fit in each row, from the floor up.
const ROWS := [8, 7, 5, 3, 1]
const PIECE := 24.0
const AREA := Vector2i(190, 120)
const TOSS_SECONDS := 0.45
## It stays put until the pointer has travelled this far with the button held.
const SLACK := 6

var file := "user://hoard.cfg"
var pieces: Array = []
## Hidden while Bramble has been sent away.
var away := false:
	set(value):
		away = value
		_refresh()

var pointer := DisplayServer.mouse_get_position
## How far along the floor it lies, from 0 at the left of the screen to 1 at the right.
var along := 1.0
var _area := Rect2i()
## Where the pointer and the pile were when the button went down.
var _pressed := false
var _dragged := false
var _from := 0
var _was := 0
var _textures := {}
var _canvas := Node2D.new()
## Where the newest piece was let go, and how long ago.
var _tossed_from := Vector2.ZERO
var _toss := TOSS_SECONDS


func _init() -> void:
	borderless = true
	transparent = true
	transparent_bg = true
	always_on_top = true
	unfocusable = true
	unresizable = true
	transient = false
	visible = false
	title = "Bramble's hoard"
	size = AREA


func _ready() -> void:
	for kind: String in KINDS:
		_textures[kind] = load("res://art/treasure/%s.svg" % kind)
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_canvas.draw.connect(_draw_pile)
	add_child(_canvas)
	window_input.connect(_on_input)
	var saved := ConfigFile.new()
	if saved.load(file) == OK:
		for kind: Variant in saved.get_value("hoard", "pieces", []):
			if kind in _textures and not is_full():
				pieces.append(kind)
		along = clampf(float(saved.get_value("hoard", "along", along)), 0.0, 1.0)
	if _area.size.x:
		settle(_area)
	_refresh()


## Lies on the floor of this part of the screen, where it was last left.
func settle(area: Rect2i) -> void:
	_area = area
	position = Vector2i(area.position.x + roundi(along * (area.size.x - size.x)), area.end.y - size.y)


## 1 if it lies towards the right of the screen, -1 if towards the left.
func side() -> int:
	return 1 if position.x + size.x / 2 >= _area.get_center().x else -1


func is_full() -> bool:
	var room := 0
	for row: int in ROWS:
		room += row
	return pieces.size() >= room


func texture(kind: String) -> Texture2D:
	return _textures[kind]


## Takes a piece dropped at a point on the screen.
func add(kind: String, from: Vector2) -> void:
	if is_full():
		return
	pieces.append(kind)
	_tossed_from = from - Vector2(position)
	_toss = 0.0
	_save()
	_refresh()


func _save() -> void:
	var saved := ConfigFile.new()
	saved.set_value("hoard", "pieces", pieces)
	saved.set_value("hoard", "along", along)
	saved.save(file)


func _process(delta: float) -> void:
	if _toss < TOSS_SECONDS:
		_toss = minf(_toss + delta, TOSS_SECONDS)
		if _toss == TOSS_SECONDS:
			landed.emit()
		_refresh()


func _refresh() -> void:
	visible = not pieces.is_empty() and not away
	# Windows clips drawing to the click area, so open it up while a piece is falling.
	var outline := PackedVector2Array([Vector2.ZERO, Vector2(AREA.x, 0), Vector2(AREA), Vector2(0, AREA.y)])
	if _toss >= TOSS_SECONDS and not pieces.is_empty():
		outline = PackedVector2Array()
		for i in pieces.size():
			var at := _place(i)
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				outline.append((at + corner * PIECE * 0.68).clamp(Vector2.ZERO, Vector2(AREA)))
		outline = Geometry2D.convex_hull(outline)
	mouse_passthrough_polygon = outline
	_canvas.queue_redraw()


func _row(i: int) -> int:
	for row in ROWS.size():
		if i < ROWS[row]:
			return row
		i -= ROWS[row]
	return ROWS.size() - 1


## Each row fills from the middle outwards, with a little untidiness.
func _place(i: int) -> Vector2:
	var row := _row(i)
	var along := i
	for lower in row:
		along -= ROWS[lower]
	var steps := ceilf(along / 2.0) * (1.0 if along % 2 else -1.0)
	var mess := RandomNumberGenerator.new()
	mess.seed = hash(i * 7919)
	return Vector2(
		AREA.x / 2.0 + (steps + (row % 2) * 0.5 - 0.25) * PIECE * 0.78 + mess.randf_range(-4, 4),
		AREA.y - PIECE * (0.52 + row * 0.44) - mess.randf_range(0, 4))


func _draw_pile() -> void:
	# Upper rows first, so that the lower ones sit in front.
	for row in range(ROWS.size() - 1, -1, -1):
		for i in pieces.size():
			if _row(i) != row:
				continue
			var at := _place(i)
			var lean := RandomNumberGenerator.new()
			lean.seed = hash(i * 104729)
			var angle := lean.randf_range(-0.6, 0.6)
			if i == pieces.size() - 1 and _toss < TOSS_SECONDS:
				var t := _toss / TOSS_SECONDS
				at = _tossed_from.lerp(at, t) - Vector2(0, sin(t * PI) * 14.0)
				angle += (1.0 - t) * 4.0
			_canvas.draw_set_transform(at, angle)
			_canvas.draw_texture_rect(_textures[pieces[i]], Rect2(-PIECE / 2, -PIECE / 2, PIECE, PIECE), false)


func _on_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressed = true
			_dragged = false
			_from = pointer.call().x
			_was = position.x
			poked.emit()  # at once: touching it is enough, and so is taking hold of it
		else:
			_let_go()
	elif event is InputEventMouseMotion and _pressed:
		if not event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_let_go()  # the release went elsewhere
			return
		var by: int = pointer.call().x - _from
		_dragged = _dragged or absi(by) > SLACK
		if _dragged:
			position.x = clampi(_was + by, _area.position.x, _area.end.x - size.x)


## Whether you have hold of the pile.
func is_held() -> bool:
	return _pressed


func _let_go() -> void:
	if not _pressed:
		return
	_pressed = false
	if not _dragged:
		return
	along = float(position.x - _area.position.x) / maxf(_area.size.x - size.x, 1.0)
	_save()
	moved.emit()
