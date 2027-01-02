extends "res://src/bramble/part.gd"
## Resting on top of a window.

const PERCHED := ["settledown", "dangle", "slip"]
## Those pictures are drawn this much further right and higher up, in rendered pixels, to
## leave room for the legs below the edge (see tools/bake.py).
const PERCH_SHIFT := Vector2(22.8, 64.6)
## Keep clear of the buttons at the right of a title bar, and this high above the floor.
const PERCH_BUTTONS := 180
const PERCH_LOWEST := 110.0
## Moving the window faster than this, in pixels a second, shakes Bramble off.
const YANK := 1500.0

## The window Bramble is on or flying to: its name, edges, and how far along it to lie.
var _perch := {}
var is_on := false
## Where the window has been lately, to notice it being yanked away.
var ride: Array = []
## Started with "--state perch": go as soon as there is somewhere to rest.
var is_wanted := false


## The stretches of window edges on this screen with enough room to lie down.
func find() -> Array[Dictionary]:
	var area := DisplayServer.screen_get_usable_rect(pet.screen)
	var found: Array[Dictionary] = []
	for perch in pet.hotkey.perches:
		var left := maxi(perch.left, area.position.x) + 10
		var right := mini(mini(perch.right, perch.window_right - PERCH_BUTTONS), area.end.x) - 10
		var above: float = perch.top - area.position.y
		if right - left < pet.look.size.x or above < pet.look.soles + pet.movement.LANDING_HEIGHT + 10.0 or area.end.y - perch.top < PERCH_LOWEST:
			continue
		var choice: Dictionary = perch.duplicate()
		choice.first = left + pet.look.size.x / 2.0
		choice.last = right - pet.look.size.x / 2.0
		found.append(choice)
	return found


## Mostly a window that is not being used. Returns whether there is one.
func choose() -> bool:
	var found := find()
	if not found or not pet.hotkey.can_watch():
		return false
	var quiet := found.filter(func(perch: Dictionary) -> bool: return not perch.in_use)
	var choice: Dictionary = (quiet if quiet and randf() < 0.85 else found).pick_random()
	var middle := randf_range(choice.first, choice.last)
	_perch = {"window": choice.window, "left": choice.window_left, "right": choice.window_right, "top": choice.top,
		"along": middle - choice.window_left}
	var half := int(pet.look.size.x * 0.3)
	pet.hotkey.follow(choice.window, int(_perch.along) - half, int(_perch.along) + half)
	return true


func forget() -> void:
	if _perch:
		pet.hotkey.unfollow()
	_perch = {}
	is_on = false


## How high the edge is above the floor of this screen.
func height() -> float:
	return DisplayServer.screen_get_usable_rect(pet.screen).end.y - _perch.top


func _perch_x() -> float:
	return _perch.left + _perch.along - pet.look.size.x / 2.0


func is_over() -> bool:
	return absf(_perch_x() - pet.x) < 14.0 and absf(pet.altitude - height() - pet.movement.LANDING_HEIGHT * 0.9) < 6.0


## Flies to above the spot, then down to it. Returns the speed, as pet.stealing.swoop does.
func approach() -> float:
	var ahead: float = (_perch_x() - pet.x) * pet.direction
	var highest: float = DisplayServer.screen_get_usable_rect(pet.screen).size.y - pet.look.soles
	pet.movement.cruise_altitude = minf(height() + (pet.movement.LANDING_HEIGHT * 0.9 if absf(ahead) < 50.0 else 80.0), highest)
	pet.movement.wants_turn = ahead < -100.0
	return clampf(ahead * 3.0, -90.0, pet.movement.fly_speed())


## Stays put on the window while it is moved about, unless it is yanked away.
func ride_along(delta: float) -> void:
	pet.look.squash = move_toward(pet.look.squash, 0.0, delta * 2.5)
	pet.look.angle = move_toward(pet.look.angle, 0.0, delta * 5.0)
	var spot := Vector2(_perch.left + _perch.along, _perch.top)
	ride.append([pet.time, spot])
	while ride.size() > 2 and pet.time - ride[0][0] > 0.12:
		ride.pop_front()
	var screen: int = pet.screens.screen_at(spot - Vector2(0, 5))
	if screen >= 0:
		pet.screen = screen
	var area := DisplayServer.screen_get_usable_rect(pet.screen)
	var is_off: bool = (screen < 0 or spot.y - area.position.y < pet.look.soles * 0.6 or _perch.along + pet.look.size.x * 0.25 > _perch.right - _perch.left
		or ride[0][1].distance_to(spot) > YANK * 0.12)
	if is_off:
		_slip()
		return
	# The landing is drawn from above, and drifts to the exact spot.
	pet.x = lerpf(pet.x, _perch_x(), 1.0 - exp(-delta * 8.0)) if pet.clip == "land" else _perch_x()
	pet.altitude = height()
	if pet.clip == "land":
		pet.altitude += pet.movement.landing_from * smoothstep(0.4, 0.0, pet.progress)
	pet.movement.place_window(Vector2i(roundi(pet.x - pet.look.margin), roundi(area.end.y - pet.look.soles - pet.altitude)))


## Nothing underneath any more: hang there for a moment, then fall.
func _slip() -> void:
	# Where Bramble last lay, not where the window went.
	var was_lying: bool = pet.clip == "dangle"
	forget()
	pet.start("thrown")
	pet.movement.begin("slip", 0.0 if was_lying else 0.15)
	pet.voice.stop("snore")


func fall_off() -> void:
	var art: float = pet.look.NORMAL_SCALE * pet.menu.size_factor
	var soles: float = DisplayServer.screen_get_usable_rect(pet.screen).end.y - pet.altitude
	pet.movement.begin("tumble")
	pet.voice.play("yelp")
	pet.throwing.middle = Vector2(pet.x + pet.look.size.x / 2.0 + PERCH_SHIFT.x * art * pet.direction, soles - 71.0 * art)
	pet.throwing.speed = Vector2.ZERO
	pet.throwing.spin = pet.direction * 5.0
	pet.throwing.hits = 1  # straight down, without bouncing off anything
	pet.throwing.follow_middle()


func on_window_moved(window: String, left: int, right: int, top: int) -> void:
	if _perch and _perch.window == window:
		_perch.left = left
		_perch.right = right
		_perch.top = top


func on_window_gone(window: String) -> void:
	if not _perch or _perch.window != window:
		return
	if is_on:
		_slip()
	else:
		pet.start("fly")


## Something else is in front now, so go and find another place.
func on_window_covered(window: String) -> void:
	if _perch and _perch.window == window and pet.state == "perch":
		pet.start("fly")


## From where a picture of resting on a window is drawn to where it belongs.
func shift(mirrored: bool) -> Vector2:
	return Vector2(PERCH_SHIFT.x if mirrored else -PERCH_SHIFT.x, PERCH_SHIFT.y) * pet.look.NORMAL_SCALE * pet.menu.size_factor
