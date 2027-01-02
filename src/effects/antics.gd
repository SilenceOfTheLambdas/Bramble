extends Node2D
## What goes with Bramble's antics and is not part of his pictures: the soot after a
## sneeze, and the marshmallow, its stick and its flames.
##
## Everything is worked out as if he faced left, in the units of a rendered picture
## ("k" screen pixels each), and mirrored when he faces right.

const INK := Color("2b2321")
const ORANGE := Color("e0662a")
const YELLOW := Color("f3b13c")
const CREAM := Color("fbeeb8")
const SMOKE := Color("8a847e")
const WOOD := Color("9a6b3f")
const SOOT := Color("2a2422")
## The toasting clip spends this many of its pictures sitting down, and again getting up.
const SIT_PICTURES := 14.0
const TOAST_PICTURES := 108.0
## How brown the marshmallow is, by how far through the toasting he is.
const TOASTING := [[0.0, 0.0], [0.14, 0.25], [0.4, 0.6], [0.5, 0.75], [0.6, 1.0]]
const SHADES := [[0.0, Color("fffaee")], [0.5, Color("e8b05c")], [0.75, Color("965c30")], [1.0, Color("2d221e")]]
const FLOOR_DROP := 47.0

var _kind := ""
var _t := 0.0
## Mouth, a point ahead of it, top of the head and near front paw.
var _spots := PackedVector2Array()
var _mirrored := false
var _width := 0.0
var _margin := 0.0
var _k := 1.0


## "t" is how far through the clip. Call with no kind to clear.
func show_antic(kind := "", t := 0.0, spots := PackedVector2Array(), mirrored := false, width := 0.0, margin := 0.0, k := 1.0) -> void:
	if not kind and not _kind:
		return
	_kind = kind
	_t = t
	_spots = spots
	_mirrored = mirrored
	_width = width
	_margin = margin
	_k = k
	queue_redraw()


## From a point in the picture, facing left, to the window.
func _at(point: Vector2) -> Vector2:
	return Vector2((_width - point.x if _mirrored else point.x) + _margin, point.y)


func _blob(point: Vector2, radius: float, colour: Color, ink := 0.0) -> void:
	if ink > 0.0:
		draw_circle(_at(point), (radius + ink) * _k, Color(INK, colour.a), true, -1.0, true)
	draw_circle(_at(point), radius * _k, colour, true, -1.0, true)


func _smoke(point: Vector2, t: float) -> void:
	for i in 5:
		var u := fposmod(t * 6.0 + i / 5.0, 1.0)
		var drift := Vector2(sin(i * 3.0 + t * 20.0) * 10.0 - u * 16.0, -u * 70.0)
		_blob(point + drift * _k, 5.0 + u * 10.0, Color(SMOKE, 0.8 * (1.0 - u)))


## A stream of flame from one point along a direction.
func _flames(from: Vector2, heading: Vector2, size: float, t: float) -> void:
	for layer: Array in [[ORANGE, 1.0], [YELLOW, 0.66], [CREAM, 0.34]]:
		for i in 9:
			var u := i / 8.0
			var wobble := sin(t * 60.0 + i * 2.0) * 7.0 * u * size
			var point := from + (heading * u * 130.0 * size + heading.orthogonal() * wobble) * _k
			_blob(point, (5.0 + u * 24.0) * size * layer[1], layer[0], 2.0 if layer[1] == 1.0 and i > 6 else 0.0)


func _along(keys: Array, t: float) -> float:
	var value: float = keys[0][1]
	for i in range(1, keys.size()):
		if t >= keys[i - 1][0]:
			value = lerpf(keys[i - 1][1], keys[i][1], smoothstep(keys[i - 1][0], keys[i][0], t))
	return value


func _shade(amount: float) -> Color:
	for i in range(1, SHADES.size()):
		if amount <= SHADES[i][0]:
			return (SHADES[i - 1][1] as Color).lerp(SHADES[i][1], inverse_lerp(SHADES[i - 1][0], SHADES[i][0], amount))
	return SHADES[-1][1]


func _heart(point: Vector2, size: float) -> void:
	var points := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		var shape := Vector2(16.0 * pow(sin(a), 3), -(13.0 * cos(a) - 5.0 * cos(2 * a) - 2.0 * cos(3 * a) - cos(4 * a))) / 16.0
		points.append(_at(point + shape * size * _k))
	draw_colored_polygon(points, Color("e4636b"))
	points.append(points[0])
	draw_polyline(points, INK, 2.5 * _k, true)


func _draw() -> void:
	if not _kind or _spots.size() < 3:
		return
	if _kind == "sneeze":
		_draw_soot()
	elif _kind == "toast" and _spots.size() > 3:
		_draw_marshmallow()


func _draw_soot() -> void:
	if _t < 0.68 or _t > 0.98:
		return
	var mouth := _spots[0]
	var fade := minf((0.98 - _t) / 0.08, 1.0) * 0.75
	for patch: Vector3 in [Vector3(0, -6, 10), Vector3(12, -2, 8), Vector3(-8, 0, 7)]:
		_blob(mouth + Vector2(patch.x, patch.y) * _k, patch.z, Color(SOOT, fade))
	if _t < 0.8:
		_smoke(mouth + Vector2(0, -8) * _k, _t)


func _draw_marshmallow() -> void:
	# How far through the toasting, leaving out sitting down and getting up.
	var t := (_t * TOAST_PICTURES - SIT_PICTURES) / 80.0
	if t < 0.0 or t > 1.0:
		return
	var mouth := _spots[0]
	var paw := _spots[3] + Vector2(-10, -4) * _k
	var tip := paw + Vector2(-78, -34) * _k
	if t < 0.86:
		var butt := _at(paw + Vector2(14, 6) * _k)
		draw_line(butt, _at(tip), INK, 9.0 * _k, true)
		draw_line(butt, _at(tip), WOOD, 4.0 * _k, true)
	var spot := tip
	var seen := true
	if t > 0.75:  # down the hatch
		var u := minf((t - 0.75) / 0.07, 1.0)
		spot = tip.lerp(mouth, u)
		seen = u < 1.0
	for breath: Vector2 in [Vector2(0.08, 0.14), Vector2(0.5, 0.61)]:
		if t > breath.x and t < breath.y:
			var gap := spot - mouth
			_flames(mouth, gap.normalized(), 0.7 * minf(gap.length() / (90.0 * _k), 1.2), t)
	if seen:
		var box := StyleBoxFlat.new()
		box.bg_color = _shade(_along(TOASTING, t))
		box.border_color = INK
		box.set_border_width_all(maxi(1, roundi(3.0 * _k)))
		box.set_corner_radius_all(maxi(2, roundi(8.0 * _k)))
		draw_style_box(box, Rect2(_at(spot) - Vector2(15, 12) * _k, Vector2(30, 24) * _k))
		if t > 0.24 and t < 0.64:  # alight
			_flames(spot + Vector2(0, -6) * _k, Vector2.UP, 0.42, t)
	if t > 0.64 and t < 0.74:
		_smoke(spot, t)
	if t > 0.84 and t < 0.97:
		_heart(_spots[2] + Vector2(6, -20 - (t - 0.84) * 120.0) * _k, 13.0)
