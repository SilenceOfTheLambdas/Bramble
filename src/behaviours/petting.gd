extends "res://src/bramble/part.gd"
## Being stroked with the pointer: hearts, a purr, and now and then a roll onto his back.

## Stroking: the pointer going back and forth over Bramble with no button down. It takes this
## many changes of direction to begin, each after this much travel, and stops this long after
## the last one.
const STROKES := 3
const STROKE_TRAVEL := 12.0
const STROKE_LASTS := 1.0
## Stroking on for this long earns the roll over, then not again for a while.
const TREAT_AFTER := 4.5
const TREAT_REST := 60.0
## On Full menace, this much is too much.
const TOO_MUCH := 11.0
const SULK := 10.0

## How the stroking is going: where the pointer was, which way it was going, how far it has
## gone that way, and when it last turned back.
var _stroke_from := Vector2i.ZERO
var _stroke_way := Vector2.ZERO
var _stroke_travel := 0.0
var _strokes: Array[float] = []
var stroked := false
var _petted := 0.0
var treating := false
var _treat_rest := 0.0
var _sulk := 0.0
var _purr_rest := 0.0


## Whether the pointer is being run back and forth over Bramble.
func _is_being_stroked() -> bool:
	var pointer: Vector2i = pet.pointer()
	var moved := Vector2(pointer - _stroke_from)
	_stroke_from = pointer
	var on_him := Geometry2D.is_point_in_polygon(Vector2(pointer - pet.get_window().position), pet.get_window().mouse_passthrough_polygon)
	if not on_him or pet.throwing.pressed or pet.menu.visible:
		_strokes.clear()
		_stroke_travel = 0.0
		return false
	if moved.length() >= 1.0:
		if moved.dot(_stroke_way) < 0.0:
			if _stroke_travel >= STROKE_TRAVEL:
				_strokes.append(pet.time)
			_stroke_travel = 0.0
		_stroke_way = moved.normalized()
		_stroke_travel += moved.length()
	while _strokes and pet.time - _strokes[0] > 2.0:
		_strokes.pop_front()
	if not _strokes or pet.time - _strokes[-1] > STROKE_LASTS:
		return false
	return stroked or _strokes.size() >= STROKES


## Starts, keeps up and ends the fuss. Asleep, he only purrs.
func mind(delta: float) -> void:
	_treat_rest = maxf(_treat_rest - delta, 0.0)
	_purr_rest = maxf(_purr_rest - delta, 0.0)
	_sulk = maxf(_sulk - delta, 0.0)
	var was := stroked
	var free: bool = _sulk <= 0.0 and pet.state in ["walk", "idle", "potter", "pet", "sleep", "perch"]
	stroked = free and _is_being_stroked()
	if not stroked:
		if was and treating:
			treating = false
			_treat_rest = TREAT_REST
		_petted = 0.0
		if pet.state == "pet":
			pet.start("idle")
		return
	if _purr_rest <= 0.0:
		pet.voice.play("purr")
		_purr_rest = 1.15
	if pet.state in ["walk", "idle", "potter"] and pet.altitude <= 0.0 and not pet.perching.is_on and pet.clip in ["idle", "walk", "setoff", "halt", "halthalf"]:
		pet.start("pet")
		pet.talking.quip("petted")
	if pet.state != "pet" or pet.clip not in ["pet", "rollon", "roll"]:
		return
	_petted += delta
	if _petted >= TREAT_AFTER and _treat_rest <= 0.0:
		treating = true
	if pet.menu.chaos == 2 and _petted >= TOO_MUCH:  # enough!
		pet.fire.huff()
		pet.voice.play("growl")
		treating = false
		_treat_rest = TREAT_REST
		_sulk = SULK
		stroked = false
		_strokes.clear()
		pet.start("idle")
