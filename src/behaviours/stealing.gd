extends "res://src/bramble/part.gd"
## Making off with the pointer. He soon gives it back.

## Stealing the pointer: how long Bramble chases it and then keeps it, in seconds, how
## fast it carries it, and how long it leaves the pointer alone afterwards.
const CHASE_SECONDS := 12.0
const KEEP_SECONDS := 1.8
const KEEP_SPEED := 170.0
const STEAL_REST := 90.0
## How close the mouth has to come, and how far the mouse has to be shaken to get away.
const GRAB_REACH := 22.0
const SHAKE := 220.0

## The pointer, while Bramble is after it or has it.
var has_pointer := false
var time_left := 0.0
var rest := 20.0
var pointer_put := Vector2i.ZERO
var _struggle := 0.0


## Chases the pointer and carries it off a short way. Returns the speed, which is
## below zero to hover backwards.
func swoop(delta: float) -> float:
	time_left -= delta
	var area := DisplayServer.screen_get_usable_rect(pet.screen)
	var pointer: Vector2i = pet.pointer()
	if has_pointer:
		# Anywhere the pointer went by itself is somebody pulling at it.
		_struggle = maxf(_struggle - 400.0 * delta, 0.0) + Vector2(pointer - pointer_put).length()
		var room: float = (pet.x - area.position.x) if pet.direction < 0 else (area.end.x - pet.look.size.x - pet.x)
		if time_left <= 0.0 or _struggle > SHAKE or pet.hotkey.busy or pet.menu.visible or room < 20.0:
			if _struggle > SHAKE:
				pet.talking.quip("aww")
			pet.start("fly")
		return KEEP_SPEED

	if time_left <= 0.0 or pet.menu.visible or not area.has_point(pointer):
		pet.talking.quip("aww")  # it got away
		pet.start("fly")
		return pet.movement.fly_speed()
	var mouth: Vector2 = pet.look.mouth_on_screen()
	pet.movement.cruise_altitude = clampf(pet.movement.height_to_reach(pointer.y), 5.0, area.size.y - pet.look.size.y)
	if pet.clip != "fly":
		return 60.0
	if mouth.distance_to(pointer) < GRAB_REACH * maxf(pet.look.ratio, 0.8) and not pet.hotkey.busy:
		has_pointer = true
		time_left = KEEP_SECONDS
		_struggle = 0.0
		pointer_put = pointer
		pet.movement.cruise_altitude = minf(pet.altitude + 70.0, area.size.y - pet.look.size.y)
		pet.voice.play("chirp")
		pet.talking.quip("yoink")
		return KEEP_SPEED
	var ahead: float = (pointer.x - mouth.x) * pet.direction
	# Turning puts the mouth at the other end, so only turn for a pointer beyond that.
	pet.movement.wants_turn = ahead < -absf(pet.look.size.x - 2.0 * pet.look.mouths["fly"][0][0].x) - 20.0
	if ahead > 0.0 and absf(pointer.y - mouth.y) > 60.0:
		ahead = maxf(ahead - 80.0, 0.0)  # get level with it first
	return clampf(ahead * 3.0, -90.0, pet.movement.fly_speed())


func can_steal() -> bool:
	var pointer: Vector2i = pet.pointer()
	return (rest <= 0.0 and pet.hotkey.can_watch() and not pet.menu.visible
		and DisplayServer.screen_get_usable_rect(pet.screen).has_point(pointer) and pet.movement.height_to_reach(pointer.y) > -10.0)
