extends Window
## A comic speech bubble in a click-through window of its own. Its words type themselves out,
## and "mouth" says how far Bramble's mouth should be open for the one being typed.

## It has come on screen.
signal appeared

const SPEED := 28.0  # letters a second
const WIDEST := 190.0
const LINE := 19.0
const TAIL := 20.0
const FONT_SIZE := 14
## Bramble's own colours: the olive brown of his wings and the cream of his belly.
const EDGE := Color("5f5428")
const CREAM := Color("e6e3bf")
const INK := Color("302a16")
## 0 is shut, 1 part open and 2 wide open.
var mouth := 0

var _lines: PackedStringArray = []
var _letters := 0
var _age := 0.0
var _lasts := 0.0
var _held := 0.0
var _leftwards := false
var _font := SystemFont.new()
var _canvas := Node2D.new()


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
	title = "Bramble's speech bubble"
	_font.font_names = PackedStringArray(["Segoe UI", "sans-serif"])
	_font.font_weight = 600


func _ready() -> void:
	_canvas.draw.connect(_draw_bubble)
	add_child(_canvas)


func say(words: String) -> void:
	_lines = _wrap(words)
	_letters = words.length()
	_age = 0.0
	_held = 0.0
	mouth = 0
	_lasts = _letters / SPEED + 2.5 + _letters / 30.0
	var wide := 0.0
	for line in _lines:
		wide = maxf(wide, _font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x)
	size = Vector2i(ceili(wide) + 36, ceili(_lines.size() * LINE + 22 + TAIL))
	_canvas.queue_redraw()


func is_speaking() -> bool:
	return not _lines.is_empty()


func hush() -> void:
	_lines = []
	mouth = 0
	visible = false


## Keeps the tip of the tail at "at", a point on the screen, with the bubble on the side
## away from where Bramble faces, unless the screen ends there.
func follow(at: Vector2, area: Rect2i, facing: float) -> void:
	if _lines.is_empty():
		return
	var leftwards := facing > 0.0
	if leftwards and at.x - size.x < area.position.x:
		leftwards = false
	elif not leftwards and at.x + size.x > area.end.x:
		leftwards = true
	if leftwards != _leftwards:
		_leftwards = leftwards
		_canvas.queue_redraw()
	var corner := Vector2i(roundi(at.x - (size.x - 8.0 if leftwards else 8.0)), roundi(at.y - size.y))
	corner = corner.clamp(area.position, area.end - size)
	if corner != position:
		position = corner
	if not visible:
		visible = true
		appeared.emit()


func _process(delta: float) -> void:
	if _lines.is_empty():
		return
	var before := int(_age * SPEED)
	_age += delta
	if _age >= _lasts:
		hush()
		return
	var typed := int(_age * SPEED)
	if typed != before and typed <= _letters + 1:
		_canvas.queue_redraw()
	# A shape of the mouth is held for a moment, so that it does not flutter.
	_held -= delta
	if _held <= 0.0:
		var now := _shape_at(typed)
		if now != mouth:
			mouth = now
			_held = 0.09


## Wide for a vowel, part open for another letter, and shut between words and afterwards.
func _shape_at(letter: int) -> int:
	if letter >= _letters:
		return 0
	var said := " ".join(_lines)
	var c := said.substr(letter, 1).to_lower()
	if c in ["a", "e", "i", "o", "u", "y"]:
		return 2
	return 1 if c != c.to_upper() or c.is_valid_int() else 0


func _wrap(words: String) -> PackedStringArray:
	var lines := PackedStringArray([""])
	for word in words.split(" "):
		var longer := (lines[-1] + " " + word).strip_edges()
		if lines[-1] and _font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x > WIDEST:
			lines.append(word)
		else:
			lines[-1] = longer
	return lines


func _draw_bubble() -> void:
	if _lines.is_empty():
		return
	var box := Rect2(3, 3, size.x - 6, size.y - 6 - TAIL)
	var style := StyleBoxFlat.new()
	style.bg_color = CREAM
	style.border_color = EDGE
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	_canvas.draw_style_box(style, box)
	var tip := Vector2(8, size.y - 3)
	var from := Vector2(20, box.end.y - 2)
	var to := Vector2(42, box.end.y - 2)
	if _leftwards:
		tip.x = size.x - tip.x
		from.x = size.x - from.x
		to.x = size.x - to.x
	_canvas.draw_colored_polygon(PackedVector2Array([from - Vector2(0, 2), tip, to - Vector2(0, 2)]), CREAM)
	_canvas.draw_polyline(PackedVector2Array([from, tip, to]), EDGE, 3.0, true)
	var left := int(_age * SPEED)
	for i in _lines.size():
		var shown := _lines[i].substr(0, maxi(left, 0))
		_canvas.draw_string(_font, Vector2(18, 13 + FONT_SIZE + i * LINE), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, INK)
		left -= _lines[i].length() + 1
