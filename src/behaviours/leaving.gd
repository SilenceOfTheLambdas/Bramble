extends "res://src/bramble/part.gd"
## Sent away and called back, by the hotkey or the menu.

## Sent away, Bramble shoots off upwards, so that it is gone within a few seconds.
const LEAVING_CLIMB := 5.0


## Sends Bramble and the treasure away, or calls them back.
func toggle() -> void:
	if pet.state in ["held", "thrown"]:
		return
	pet.watching.stays_anyway = pet.watching.makes_way
	pet.watching.makes_way = false
	match pet.state:
		"away":
			pet.menu.hide()
			_come_back()
		"leave":  # changed your mind
			pet.menu.hide()
			pet.hoard.away = false
			pet.start("fly")
		_:
			pet.menu.hide()
			pet.hoard.away = true
			pet.start("leave")
			pet.talking.quip("sent")
			var edges: Array[int] = pet.screens.free_edges()
			pet.errands.exit = 0
			if edges:
				pet.errands.exit = pet.direction if pet.direction in edges else edges[0]
			# Right off the top, unless there is another screen up there.
			var area := DisplayServer.screen_get_usable_rect(pet.screen)
			pet.movement.cruise_altitude = area.size.y + (100.0 if pet.screens.is_top_free() else -pet.look.size.y)


func is_gone() -> bool:
	return pet.movement.is_out_of_sight() or pet.altitude >= pet.movement.cruise_altitude and (pet.screens.is_top_free() or pet.errands.exit == 0)


func vanish() -> void:
	pet.state = "away"
	pet.bubble.hush()
	pet.look.sprite.visible = false
	pet.errands.loot_sprite.visible = false
	var area := DisplayServer.screen_get_usable_rect(pet.screen)
	pet.movement.place_window(area.position - pet.get_window().size - Vector2i(50, 50))


func _come_back() -> void:
	var area := DisplayServer.screen_get_usable_rect(pet.screen)
	var edges: Array[int] = pet.screens.free_edges()
	var side: int = edges.pick_random() if edges else pet.hoard.side()
	pet.x = area.position.x - pet.look.size.x - 20.0 if side < 0 else area.end.x + 20.0
	if not edges:
		pet.x = clampf(pet.x, area.position.x, area.end.x - pet.look.size.x)
	pet.direction = -side
	pet.altitude = 200.0
	pet.look.sprite.visible = true
	pet.hoard.away = false
	pet.movement.begin("fly")
	if pet.errands.loot:  # it was carrying something when it was sent away
		pet.start("deliver")
	else:
		pet.errands.go(randf_range(area.position.x + 250.0, area.end.x - pet.look.size.x - 250.0), 0, "idle")
	pet.movement.cruise_altitude = 200.0
	pet.talking.quip_when_seen("called")
