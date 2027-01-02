extends "res://src/bramble/part.gd"
## Stalking a pointer that has been left lying near him, and pouncing on it or missing.

## Pouncing on a pointer left lying near Bramble. For each level of chaos: the chance each
## time it comes to rest, and the seconds between pounces. The pointer itself never moves.
const POUNCE_CHANCE := [0.0, 0.25, 0.85]
const POUNCE_REST := [INF, 90.0, 25.0]
const STILL_BEFORE_POUNCE := 1.2
## How often he overdoes it, and how far the pointer must dodge, in pixels, to make him.
const FUMBLE_CHANCE := 0.25
const DODGE := 30.0
const POUNCES := ["stalk", "spring", "fumble"]
## These pictures are drawn this far back from where the others are, in rendered pixels.
const POUNCE_BACK := 24.7
## His front paws land this far ahead of his middle, and this far below the pointer.
const PAWS := Vector2(79.0, 30.0)
## Where he is through each clip: [time, share of the way there, height of the arc in
## rendered pixels, share of the pointer's height]. Times are those in tools/bake.py.
const POUNCE_PATHS := {
	"stalk": [[0.0, 0.0, 0.0, 0.0], [0.1, 0.0, 0.0, 0.0], [0.36, 0.22, 0.0, 0.0], [0.54, 0.22, 0.0, 0.0]],
	"spring": [[0.54, 0.22, 0.0, 0.0], [0.57, 0.22, 0.0, 0.0], [0.64, 0.75, 62.0, 0.75], [0.7, 1.0, 0.0, 1.0],
		[0.87, 1.0, 0.0, 1.0], [0.93, 0.5, 55.0, 0.5], [1.0, 0.0, 0.0, 0.0]],
	"fumble": [[0.32, 0.22, 0.0, 0.0], [0.39, 0.22, 0.0, 0.0], [0.48, 0.55, 75.0, 0.6], [0.58, 0.95, 80.0, 1.0],
		[0.7, 1.35, 0.0, 0.0], [0.9, 1.35, 0.0, 0.0], [0.96, 0.6, 40.0, 0.0], [1.0, 0.0, 0.0, 0.0]],
}
## Squashed and stretched for a moment: [time, width, height].
const SQUASHES := {
	"spring": [[0.57, 1.06, 0.93], [0.61, 0.93, 1.08], [0.7, 1.1, 0.9]],
	"fumble": [[0.37, 1.07, 0.92], [0.42, 0.93, 1.09], [0.71, 1.12, 0.86]],
}
const LANDINGS := {"spring": 0.7, "fumble": 0.7}

## Where the pointer last came to rest, for how long, and whether that chance has been taken.
var _rest_spot := Vector2i.ZERO
var _rested := 0.0
var rest := 20.0
## A pounce under way: where it started from, where it aims, how high, and at what.
var _pounce_home := 0.0
var _pounce_goal := 0.0
var _pounce_height := 0.0
var prey := Vector2i.ZERO
var last_time := 0.0


## Notices a pointer lying still within reach, and now and then goes for it.
func mind(delta: float) -> void:
	rest = maxf(rest - delta, 0.0)
	var pointer: Vector2i = pet.pointer()
	if Vector2(pointer - _rest_spot).length() > 3.0:
		_rest_spot = pointer
		_rested = 0.0
		return
	var before := _rested
	_rested += delta
	if before >= STILL_BEFORE_POUNCE or _rested < STILL_BEFORE_POUNCE:
		return  # one chance each time it comes to rest
	if pet.state not in ["walk", "idle"] or pet.clip not in ["idle", "walk"] or pet.altitude > 0.0 or pet.perching.is_on or pet.errands.loot:
		return
	if rest > 0.0 or pet.menu.visible or pet.throwing.pressed or not pet.hotkey.can_watch() or not _is_prey(pointer):
		return
	if randf() < POUNCE_CHANCE[pet.menu.chaos]:
		prey = pointer
		pet.start("pounce")  # the helper now says whether a button is held or something is full screen


## Whether the pointer is low enough, neither too close nor too far, with room to land.
func _is_prey(pointer: Vector2i) -> bool:
	var area := DisplayServer.screen_get_usable_rect(pet.screen)
	var height := area.end.y - pointer.y
	var away := absf(pointer.x - (pet.x + pet.look.size.x / 2.0))
	if not area.has_point(pointer) or height > pet.look.size.y * 0.8:
		return false
	var side := signf(pointer.x - (pet.x + pet.look.size.x / 2.0))
	var goal := _goal_for(pointer, side)
	return away > pet.look.size.x * 0.55 and away < pet.look.size.x * 1.6 and goal >= area.position.x and goal <= area.end.x - pet.look.size.x


## Where his window goes for his paws to land on the pointer.
func _goal_for(pointer: Vector2i, facing: float) -> float:
	return pointer.x - pet.look.size.x / 2.0 - facing * PAWS.x * pet.look.NORMAL_SCALE * pet.menu.size_factor


func is_behind(pointer: Vector2i) -> bool:
	return (pointer.x - (pet.x + pet.look.size.x / 2.0)) * pet.direction < 0.0


## From standing and facing it, the start of the creep.
func begin() -> void:
	var pointer: Vector2i = pet.pointer()
	if not _is_prey(pointer):
		pet.start("idle")
		pet.movement.begin("idle")
		return
	var area := DisplayServer.screen_get_usable_rect(pet.screen)
	var art: float = pet.look.NORMAL_SCALE * pet.menu.size_factor
	prey = pointer
	_pounce_home = pet.x
	_pounce_goal = _goal_for(pointer, pet.direction)
	_pounce_height = clampf(area.end.y - pointer.y - PAWS.y * art, 0.0, 200.0 * art)
	pet.movement.begin("stalk")


## The time in tools/bake.py that a pounce clip is at.
func time_in(clip: String, progress: float) -> float:
	if clip == "spring":
		return lerpf(0.54, 1.0, progress)
	if clip == "fumble":
		return lerpf(0.32, 1.0, progress)
	var i: float = progress * (pet.look.counts["stalk"] - 1)
	return 0.36 * i / 23.0 if i <= 23.0 else 0.36 + 0.18 * (i - 23.0) / (pet.look.counts["stalk"] - 24)


## Moves the window through a pounce.
func move() -> void:
	var area := DisplayServer.screen_get_usable_rect(pet.screen)
	var t := time_in(pet.clip, pet.progress)
	var keys: Array = POUNCE_PATHS[pet.clip]
	var at: Array = keys[-1]
	for i in range(1, keys.size()):
		var a: Array = keys[i - 1]
		var b: Array = keys[i]
		if t <= b[0]:
			var u := clampf((t - a[0]) / (b[0] - a[0]), 0.0, 1.0)
			var high: float = b[2] + b[3]
			var rising: bool = high > a[2] + a[3]
			var lift := 1.0 - (1.0 - u) * (1.0 - u) if rising else u * u
			at = [t, lerpf(a[1], b[1], smoothstep(0.0, 1.0, u)), lerpf(a[2], b[2], lift), lerpf(a[3], b[3], lift)]
			break
	pet.x = clampf(_pounce_home + (_pounce_goal - _pounce_home) * at[1], area.position.x, area.end.x - pet.look.size.x)
	pet.altitude = at[2] * pet.look.NORMAL_SCALE * pet.menu.size_factor + at[3] * _pounce_height
	pet.movement.place_window(Vector2i(roundi(pet.x - pet.look.margin), roundi(area.end.y - pet.look.soles - pet.altitude)))


## How far a pounce picture is drawn to bring it into line with the rest.
func shift(mirrored: bool) -> Vector2:
	return Vector2((1.0 if mirrored else -1.0) * POUNCE_BACK * pet.look.NORMAL_SCALE * pet.menu.size_factor, 0.0)


func squashed(clip: String, t: float) -> Vector2:
	for squash: Array in SQUASHES.get(clip, []):
		var off: float = absf(t - squash[0]) / 0.035
		if off < 1.0:
			return Vector2.ONE.lerp(Vector2(squash[1], squash[2]), 1.0 - off * off)
	return Vector2.ONE
