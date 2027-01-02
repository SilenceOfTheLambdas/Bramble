extends Node2D
## Puffs of dust kicked up by a landing, to both sides of this node's position.

const LASTS := 0.45
const PALE := Color("fff7e8")
const EDGE := Color("a8876a")

var _age := LASTS


func puff() -> void:
	_age = 0.0


func _process(delta: float) -> void:
	if _age < LASTS:
		_age += delta
		queue_redraw()


func _draw() -> void:
	var gone := _age / LASTS
	if gone >= 1.0:
		return
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var at := Vector2(side * (40.0 + i * 24.0 + gone * 55.0), -4.0 - i * 7.0 - gone * 22.0)
			var radius := (11.0 - i * 2.5) * (0.6 + gone)
			draw_circle(at, radius + 1.5, Color(EDGE, 1.0 - gone))
			draw_circle(at, radius, Color(PALE, 1.0 - gone))
