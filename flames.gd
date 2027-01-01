extends Node2D
## Cartoon flames: teardrops drawn in layers (ink, orange, yellow, cream), so that
## they merge into one outlined shape. Ends in a few puffs of smoke.

const PER_SECOND := 42.0
const LIFE := 0.5
const SPEED := 235.0
const INK := Color("2b2321")
const LAYERS := [[Color("e0662a"), 1.0], [Color("f3b13c"), 0.66], [Color("fbeeb8"), 0.36]]
const SMOKE := Color("8d8a84")
## Texture pixels per unit; a teardrop has radius 1 and its tip at 2.4.
const DETAIL := 24
const TIP := 2.4

var _drop: ImageTexture
var _ball: ImageTexture
## Each is [position, velocity, age, size, is smoke].
var _puffs: Array[Array] = []
var _owed := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_drop = _make_shape(true)
	_ball = _make_shape(false)


## A circle, or with a tip, a teardrop.
func _make_shape(pointed: bool) -> ImageTexture:
	var image := Image.create(int(3.8 * DETAIL), int(2.4 * DETAIL), true, Image.FORMAT_RGBA8)
	# The sides run straight from the tip to where they touch the circle.
	var touch := 1.0 / TIP
	var slope := sqrt(1.0 - touch * touch) / (TIP - touch)
	for y in image.get_height():
		for x in image.get_width():
			var p := Vector2((x + 0.5) / DETAIL - 1.2, absf((y + 0.5) / DETAIL - 1.2))
			var gap := p.length() - 1.0
			if pointed and p.x > touch:
				gap = (p.y - (TIP - p.x) * slope) / sqrt(1.0 + slope * slope)
			image.set_pixel(x, y, Color(1, 1, 1, clampf(0.5 - gap * DETAIL, 0.0, 1.0)))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## "strength" is how hard Bramble is blowing, from 0 to 1.
func advance(delta: float, mouth: Vector2, heading: Vector2, strength: float) -> void:
	for puff in _puffs:
		puff[2] += delta
		puff[0] += puff[1] * delta
		puff[1] = puff[1] * (1.0 - 1.6 * delta) + Vector2(0, -60.0 * delta)
	_puffs = _puffs.filter(func(puff: Array) -> bool: return puff[2] < LIFE)
	_owed = _owed + PER_SECOND * strength * delta if strength > 0.0 else 0.0
	while _owed >= 1.0:
		_owed -= 1.0
		var aim := heading.rotated(randf_range(-0.16, 0.16))
		_puffs.append([mouth - heading * 7.0, aim * SPEED * randf_range(0.8, 1.05) * (0.5 + 0.5 * strength), 0.0, randf_range(8.0, 12.0), false])
	queue_redraw()


func smoke(mouth: Vector2, heading: Vector2) -> void:
	_puffs.append([mouth, heading * 30.0 + Vector2(0, -28), 0.0, randf_range(4.0, 6.0), true])


func is_out() -> bool:
	return _puffs.is_empty()


func put_out() -> void:
	_puffs.clear()
	queue_redraw()


func _size(puff: Array) -> float:
	var age: float = puff[2] / LIFE
	if puff[4]:
		return puff[3] * sin(PI * clampf(age, 0.05, 1.0))
	# Narrow at the mouth, widest two thirds of the way, then burning away.
	return puff[3] * (0.3 + 1.0 * smoothstep(0.0, 0.55, age)) * (1.0 - smoothstep(0.6, 1.0, age))


func _draw() -> void:
	for puff in _puffs:
		_draw_drop(puff, _size(puff) + 2.0, INK)
	for puff in _puffs:
		if puff[4]:
			_draw_drop(puff, _size(puff), SMOKE)
	for layer: Array in LAYERS:
		for puff in _puffs:
			if not puff[4]:
				# The hot middle fades away towards the end of the flame.
				var heat: float = 1.0 if layer[1] == 1.0 else 1.0 - 0.7 * puff[2] / LIFE
				_draw_drop(puff, _size(puff) * layer[1] * heat, layer[0])


func _draw_drop(puff: Array, radius: float, colour: Color) -> void:
	if radius < 0.4 or _size(puff) < 0.4:
		return
	draw_set_transform(puff[0], (puff[1] as Vector2).angle(), Vector2.ONE * radius / DETAIL)
	draw_texture(_ball if puff[4] else _drop, Vector2(-1.2, -1.2) * DETAIL, colour)
