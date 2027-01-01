extends Node2D
## Little hearts that float up while Bramble is being stroked. They rise from this node's position.

const COUNT := 3
const INK := Color("2b2321")
const PINK := Color("e0525a")
## How far up they float.
var reach := 36.0

var _time := 0.0


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


func _draw() -> void:
	for i in COUNT:
		var up := fposmod(_time * 0.7 + float(i) / COUNT, 1.0)
		var at := Vector2((i - 1) * 16.0 + sin(up * 6.0 + i) * 5.0, -up * reach)
		var size := (0.6 + 0.5 * up) * sin(up * PI)
		if size > 0.1:
			draw_colored_polygon(_heart(at, size * 8.0 + 2.0), INK)
			draw_colored_polygon(_heart(at, size * 8.0), PINK)


func _heart(middle: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 20:
		var t := TAU * i / 20.0
		points.append(middle + Vector2(pow(sin(t), 3), -(0.81 * cos(t) - 0.31 * cos(2 * t) - 0.12 * cos(3 * t) - 0.06 * cos(4 * t))) * radius)
	return points
