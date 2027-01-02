extends "res://src/bramble/part.gd"
## Picked up by the tail, and thrown.

## Dragging starts once the mouse has moved this far with the button down. It takes a
## flick to throw Bramble: this many pixels a second, over at least this distance, and
## still going at nearly that speed when let go. Raise THROW to make it harder.
const DRAG_FROM := 6.0
const THROW := 2200.0
const FLICK_LENGTH := 130.0
const THROWN_MOST := 3200.0
## The first is light, so that a throw reaches the edge of the screen.
const THROWN_GRAVITY := 650.0
const FALL_GRAVITY := 1900.0
## Points in the rendered pictures: where Bramble is held, the middle, and the wall it is flat on.
const GRIP := Vector2(289, 80)
const MIDDLE := Vector2(228, 220)
const WALL := Vector2(137, 247)
## How close to the middle of a tumble things are bumped into, in rendered pixels.
const TUMBLE_REACH := 155.0
## Clips in which the picture may turn or be squashed anywhere in the window.
const LOOSE := ["pickup", "held", "letgo", "tumble", "splat", "dazed"]

## The mouse button went down on Bramble here, and where the pointer has been since.
var pressed := false
var press_at := Vector2i.ZERO
var _trail: Array = []
## How far the pointer still is from the tail, just after grabbing.
var _slack := Vector2.ZERO
## While thrown: the middle of the picture on the screen, its speed, and what it has hit.
var middle := Vector2.ZERO
var speed := Vector2.ZERO
var spin := 0.0
var hits := 0
var wall := Vector2i.ZERO
var _swing := 0.0


## A press that moves far enough becomes a drag.
func mind() -> void:
	if pressed and pet.state != "held" and Vector2(pet.pointer() - press_at).length() > DRAG_FROM:
		_pick_up()


func _pick_up() -> void:
	if pet.state == "leave":  # caught while on the way out
		pet.hoard.away = false
	pet.menu.hide()
	pet.errands.after = ""
	pet.perching.forget()
	pet.start("held")
	pet.movement.begin("pickup")
	pet.voice.play("yelp")
	pet.hop = 0.0
	pet.look.angle = 0.0
	_swing = 0.0
	pet.look.squash = 0.0
	_trail = []
	_slack = Vector2(pet.pointer() - pet.get_window().position) - _spot_in_window(GRIP)
	pet.talking.quip("grabbed")


## A point of the rendered pictures, in the window, before any turning.
func _spot_in_window(raw: Vector2) -> Vector2:
	var spot: Vector2 = raw * pet.look.NORMAL_SCALE * pet.menu.size_factor
	if pet.direction > 0:
		spot.x = pet.look.size.x - spot.x
	return spot + Vector2(pet.look.margin, 0)


func hang(delta: float) -> void:
	var pointer := Vector2(pet.pointer())
	_trail.append([pet.time, pointer])
	while _trail.size() > 2 and pet.time - _trail[0][0] > 0.1:
		_trail.pop_front()
	# The body trails behind the pointer, and swings when it stops.
	var behind := clampf(_trail_speed().x * 0.0008, -0.75, 0.75)
	_swing += ((behind - pet.look.angle) * 90.0 - _swing * 5.0) * delta
	pet.look.angle = clampf(pet.look.angle + _swing * delta, -0.9, 0.9)
	_slack = _slack.lerp(Vector2.ZERO, 1.0 - exp(-delta * 14.0))

	var screen: int = pet.screens.screen_at(pointer)
	if screen >= 0:
		pet.screen = screen
	var area := DisplayServer.screen_get_usable_rect(pet.screen)
	var corner := pointer - _slack - _spot_in_window(GRIP)
	pet.x = corner.x + pet.look.margin
	pet.altitude = maxf(area.end.y - pet.look.soles - corner.y, 0.0)
	pet.movement.place_window(Vector2i(roundi(corner.x), roundi(area.end.y - pet.look.soles - pet.altitude)))


## Held by the tail, the body hangs a little in front. Swinging further that way would
## lift it out of the window, so it goes less far.
func held_angle() -> float:
	return pet.look.angle * (0.35 if pet.look.angle * pet.direction < 0.0 else 1.0)


## The speed of the pointer over the last tenth of a second, or less.
func _trail_speed(seconds := 0.1) -> Vector2:
	var first := 0
	while first < _trail.size() - 2 and _trail[-1][0] - _trail[first][0] > seconds + 0.001:
		first += 1
	if _trail.size() < 2 or _trail[-1][0] - _trail[first][0] < 0.005:
		return Vector2.ZERO
	return (_trail[-1][1] - _trail[first][1]) / (_trail[-1][0] - _trail[first][0])


func _is_flicked() -> bool:
	return (_trail_speed().length() > THROW and _trail_speed(0.035).length() > THROW * 0.8
		and _trail[0][1].distance_to(_trail[-1][1]) > FLICK_LENGTH)


func let_go() -> void:
	var flick := _trail_speed()
	pet.look.angle = held_angle()
	if not _is_flicked():
		pet.start("deliver" if pet.errands.loot else "idle")
		pet.movement.begin("letgo")
		return
	pet.start("thrown")
	pet.movement.begin("tumble")
	pet.talking.quip("thrown")
	speed = flick.normalized() * minf(flick.length(), THROWN_MOST)
	pet.direction = 1 if speed.x > 0.0 else -1
	spin = pet.direction * clampf(speed.length() / 200.0, 7.0, 14.0)
	hits = 0
	middle = Vector2(pet.get_window().position) + Vector2(pet.look.margin, 0) + pet.look.size / 2.0


func reach() -> float:
	return TUMBLE_REACH * pet.look.NORMAL_SCALE * pet.menu.size_factor


## Tumbling through the air, or flat against the edge of the screen.
func hurtle(delta: float) -> void:
	if pet.clip == "splat":
		if wall.x and pet.progress > 0.45:
			middle.y += 70.0 * delta  # slide down it
		pet.look.squash = _splat_squash(pet.progress)
		follow_middle()
		return
	pet.look.squash = 0.0
	speed.y += (FALL_GRAVITY if hits else THROWN_GRAVITY) * delta
	pet.look.angle += spin * delta
	middle += speed * delta
	var radius := reach()
	var bounds := Rect2(DisplayServer.screen_get_position(pet.screen), DisplayServer.screen_get_size(pet.screen))
	var floor_y: float = DisplayServer.screen_get_usable_rect(pet.screen).end.y

	# Sideways: on to the next screen, or into the outer edge.
	var side := 1 if speed.x > 0.0 else -1
	var edge := bounds.end.x if side > 0 else bounds.position.x
	if (middle.x - edge) * side > -radius and pet.screens.screen_at(Vector2(edge + 10.0 * side, middle.y)) < 0:
		middle.x = edge - radius * side
		if hits == 0:
			_hit(Vector2i(side, 0), edge)
			return
		speed.x = 0.0
	elif (middle.x - edge) * side > 0.0:
		pet.screen = maxi(pet.screens.screen_at(Vector2(edge + 10.0 * side, middle.y)), 0)
		return
	if speed.y < 0.0 and middle.y - radius < bounds.position.y and pet.screens.screen_at(Vector2(middle.x, bounds.position.y - 10.0)) < 0:
		middle.y = bounds.position.y + radius
		if hits == 0:
			_hit(Vector2i(0, -1), bounds.position.y)
			return
		speed.y = 0.0
	elif middle.y < bounds.position.y:
		pet.screen = maxi(pet.screens.screen_at(middle), 0)
	elif speed.y > 0.0 and middle.y + radius > floor_y:
		middle.y = floor_y - radius
		if hits == 0 and absf(speed.x) > 700.0:  # skim off the floor, and on to the edge
			speed = Vector2(speed.x * 0.9, -minf(absf(speed.y) * 0.5, 500.0))
			pet.voice.play("bonk")
		else:
			_land_in_a_heap()
			return
	follow_middle()


## Slams flat against an edge, which is at this position across the screen or down it.
func _hit(side: Vector2i, at: float) -> void:
	hits += 1
	wall = side
	pet.voice.play("bonk")
	pet.movement.begin("splat")
	pet.look.squash = 0.0
	if side.x:
		pet.direction = side.x
		pet.look.angle = 0.0
		middle.x = at - (_spot_in_window(WALL).x - pet.look.margin - pet.look.size.x / 2.0)
	else:
		pet.direction = -1
		pet.look.angle = PI / 2.0
		middle.y = at + pet.look.size.y / 2.0
	follow_middle()


func _land_in_a_heap() -> void:
	pet.voice.play("bonk")
	pet.movement.begin("dazed")
	pet.talking.quip("bumped")
	pet.look.angle = 0.0
	pet.look.squash = 0.45
	var area := DisplayServer.screen_get_usable_rect(pet.screen)
	pet.x = clampf(middle.x - pet.look.size.x / 2.0, area.position.x, area.end.x - pet.look.size.x)
	pet.altitude = 0.0
	pet.movement.place_window(Vector2i(roundi(pet.x - pet.look.margin), roundi(area.end.y - pet.look.soles)))


func follow_middle() -> void:
	var corner: Vector2 = middle - pet.look.size / 2.0
	pet.x = corner.x
	pet.altitude = DisplayServer.screen_get_usable_rect(pet.screen).end.y - pet.look.soles - corner.y
	pet.movement.place_window(Vector2i(roundi(corner.x - pet.look.margin), roundi(corner.y)))


## Squashed flat on impact, quivering, then filling out again.
func _splat_squash(t: float) -> float:
	if t < 0.07:
		return 0.62 * t / 0.07
	var settled := lerpf(0.52, 0.15, smoothstep(0.5, 1.0, t))
	return settled + 0.1 * cos((t - 0.07) * 45.0) * exp(-(t - 0.07) * 7.0)
