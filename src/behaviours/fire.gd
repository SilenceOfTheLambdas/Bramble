extends "res://src/bramble/part.gd"
## Everything that comes out of his mouth: flames, smoke, and the marks they leave.

## How far the flames carry, where the mark they leave goes.
const FLAME_REACH := 78.0
const MOST_SCORCHES := 3
const Scorch := preload("res://src/effects/scorch.gd")

var flames := preload("res://src/effects/flames.gd").new()
var _scorches: Array[Window] = []
var huffing := false
## How far through a blast in the air, or below zero when not blowing.
var blow := -1.0


## Leaves a mark at a point in Bramble's window, unless he is calm or something is full screen.
func _scorch(spot: Vector2) -> void:
	var at := Vector2(pet.get_window().position) + spot
	if pet.snapshot_path or pet.menu.chaos == 0 or pet.hotkey.full or DisplayServer.get_screen_from_rect(Rect2(at, Vector2.ONE)) < 0:
		return
	if _scorches.size() >= MOST_SCORCHES:
		_scorches.pop_front().queue_free()
	var mark := Scorch.new()
	mark.pointer = pet.pointer
	mark.place(at, pet.look.ratio / 1.28)
	mark.tree_exiting.connect(func() -> void: _scorches.erase(mark))
	_scorches.append(mark)
	pet.add_child(mark)
	if DisplayServer.get_name() == "Windows":
		pet.hotkey.tell("through %d" % DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE, mark.get_window_id()))
	pet.stay_in_front()


## Marks go when Bramble does, when he is calmed, and when anything takes the whole screen.
func mind() -> void:
	if pet.state in ["away", "leave"] or pet.menu.chaos == 0 or pet.hotkey.full:
		for mark in _scorches:
			mark.queue_free()
		_scorches.clear()
	if pet.defending.burn and (pet.state in ["away", "leave"] or pet.hotkey.full):
		pet.defending.burn.queue_free()
		pet.defending.burn = null
	pet.hotkey.watch_screen(pet.clip == "fire" or not _scorches.is_empty() or pet.state == "hunt" or pet.defending.burn != null)


func huff() -> void:
	var mouth: Array[Vector2] = pet.look.mouth()
	flames.smoke(mouth[0] / pet.look.ratio, mouth[1])
	flames.smoke(mouth[0] / pet.look.ratio, mouth[1].rotated(-0.5))
	huffing = true


## Blows flames from the mouth, which moves with the pictures, then a little smoke.
func breathe(delta: float) -> void:
	var mouth: Array[Vector2] = pet.look.mouth()
	var from: Vector2 = mouth[0] / pet.look.ratio
	var heading: Vector2 = mouth[1]
	if pet.state == "blast":  # aim at the cursor, as far as the neck allows
		var cursor := Vector2(pet.pointer() - pet.get_window().position)
		heading = heading.rotated(clampf(heading.angle_to(cursor - mouth[0]), -0.7, 0.7))
		if heading.y > 0.5:  # any steeper and the flames would go through the floor
			heading = Vector2(signf(heading.x) * sqrt(0.75), 0.5)
	var strength := smoothstep(0.37, 0.44, pet.progress) * smoothstep(0.74, 0.68, pet.progress)
	flames.advance(delta, from, heading, strength)
	var before: float = pet.progress - delta / pet.movement.MOVES["fire"]
	if before < 0.55 and pet.progress >= 0.55:
		_scorch(mouth[0] + heading * FLAME_REACH * pet.look.ratio)
	for at: float in [0.76, 0.79, 0.82]:
		if before < at and pet.progress >= at:
			flames.smoke(from, heading)


## The sneeze comes out as a burst of flame.
func sneeze(delta: float) -> void:
	var mouth: Array[Vector2] = pet.look.mouth()
	var strength := smoothstep(0.59, 0.61, pet.progress) * smoothstep(0.75, 0.7, pet.progress)
	flames.advance(delta, mouth[0] / pet.look.ratio, mouth[1], strength)


## Fire from the air, aimed at the pointer.
func breathe_in_flight(delta: float) -> void:
	var mouth: Array[Vector2] = pet.look.mouth()
	var aim: Vector2 = Vector2(pet.pointer() - pet.get_window().position) - mouth[0]
	var heading: Vector2 = mouth[1].rotated(clampf(mouth[1].angle_to(aim), -0.9, 0.9))
	var strength := 1.0 if blow > 0.1 and blow < 1.0 else 0.0
	flames.advance(delta, mouth[0] / pet.look.ratio, heading, strength)


## Flames would go off the screen if Bramble were facing a nearby edge.
func has_room() -> bool:
	var area := DisplayServer.screen_get_usable_rect(pet.screen)
	return (pet.x - area.position.x if pet.direction < 0 else area.end.x - pet.look.size.x - pet.x) > pet.look.margin
