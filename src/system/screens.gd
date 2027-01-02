extends "res://src/bramble/part.gd"
## The screens round the one Bramble is on.

func is_top_free() -> bool:
	var area := DisplayServer.screen_get_usable_rect(pet.screen)
	return _is_clear(Rect2i(area.position.x, area.position.y - 210, area.size.x, 200))


## The screen edges with no other screen beyond them, where Bramble can vanish.
func free_edges() -> Array[int]:
	var area := DisplayServer.screen_get_usable_rect(pet.screen)
	var free: Array[int] = []
	for side: int in [-1, 1]:
		var beyond := Rect2i(area.end.x + 10 if side > 0 else area.position.x - 210, area.position.y, 200, area.size.y)
		if _is_clear(beyond):
			free.append(side)
	return free


## The screen next to this one on a side, or -1.
func neighbour(side: int) -> int:
	var area := DisplayServer.screen_get_usable_rect(pet.screen)
	var beyond := Rect2i(area.end.x + 10 if side > 0 else area.position.x - 210, area.position.y, 200, area.size.y)
	for other in DisplayServer.get_screen_count():
		if other != pet.screen and beyond.intersects(DisplayServer.screen_get_usable_rect(other)):
			return other
	return -1


func screen_at(point: Vector2) -> int:
	for i in DisplayServer.get_screen_count():
		if Rect2(DisplayServer.screen_get_position(i), DisplayServer.screen_get_size(i)).has_point(point):
			return i
	return -1


## Whether no other screen shows this part of the desktop.
func _is_clear(part: Rect2i) -> bool:
	for other in DisplayServer.get_screen_count():
		if other != pet.screen and part.intersects(Rect2i(DisplayServer.screen_get_position(other), DisplayServer.screen_get_size(other))):
			return false
	return true
