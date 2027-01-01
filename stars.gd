extends Node2D
## Little stars that circle a bumped head. Drawn about this node's position.

const COUNT := 4
const INK := Color("2b2321")
const GOLD := Color("f2c84b")

var _turn := 0.0


func _process(delta: float) -> void:
	if visible:
		_turn += delta * 4.5
		queue_redraw()


func _draw() -> void:
	var stars := []
	for i in COUNT:
		var angle := _turn + TAU * i / COUNT
		stars.append([sin(angle), Vector2(cos(angle) * 46.0, sin(angle) * 13.0), angle])
	stars.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])  # the nearest last
	for star: Array in stars:
		var near: float = 0.8 + 0.25 * star[0]
		draw_colored_polygon(_star(star[1], 14.0 * near, star[2]), INK)
		draw_colored_polygon(_star(star[1], 9.0 * near, star[2]), GOLD)


func _star(middle: Vector2, radius: float, turned: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 10:
		points.append(middle + Vector2.from_angle(turned + TAU * i / 10.0) * radius * (1.0 if i % 2 == 0 else 0.5))
	return points
