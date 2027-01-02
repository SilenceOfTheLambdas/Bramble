extends "res://src/bramble/part.gd"
## When his treasure is touched: chasing the pointer, and setting it alight.

## After the hoard is touched: how long he chases the pointer before giving up, and how long
## one blast of fire in the air lasts, and when in it the pointer catches.
const HUNT_SECONDS := 8.0
const BLOW_SECONDS := 1.3
const IGNITE_AT := 0.6

## Before he gives up.
var time_left := 0.0
## The fire on your pointer, while there is one.
var burn: Window = null


func _set_alight() -> void:
	burn = preload("res://src/effects/burn.gd").new()
	burn.pointer = pet.pointer
	burn.start(pet.menu.size_factor)
	var lit := burn
	lit.tree_exiting.connect(func() -> void:
		if burn == lit:
			burn = null)
	pet.add_child(lit)
	if DisplayServer.get_name() == "Windows":
		pet.hotkey.tell("through %d" % DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE, lit.get_window_id()))
	pet.voice.play("chirp")


## Flies after the pointer and, once just short of it, breathes fire. Returns the speed.
func hunt(delta: float) -> float:
	var area := DisplayServer.screen_get_usable_rect(pet.screen)
	var pointer: Vector2i = pet.pointer()
	var mouth: Vector2 = pet.look.mouth_on_screen()
	var reach: float = pet.fire.FLAME_REACH * pet.look.ratio
	pet.movement.cruise_altitude = clampf(pet.movement.height_to_reach(pointer.y), 5.0, area.size.y - pet.look.size.y)
	if pet.clip != "fly" and pet.clip != "flyturn" and pet.clip != "flyturnback":
		return 60.0
	var ahead: float = (pointer.x - mouth.x) * pet.direction
	var below: float = pointer.y - mouth.y
	if pet.fire.blow >= 0.0:
		pet.fire.blow += delta
		if not burn and pet.fire.blow >= IGNITE_AT and mouth.distance_to(pointer) < reach * 1.6:
			_set_alight()
		if pet.fire.blow >= BLOW_SECONDS:
			pet.fire.blow = -1.0
			if burn:  # got you
				pet.start("fly")
				return pet.movement.fly_speed()
	else:
		time_left -= delta
		if time_left <= 0.0 or pet.menu.visible or pet.hotkey.full:
			pet.voice.play("growl")  # it got away
			pet.start("fly")
			return pet.movement.fly_speed()
		if pet.clip == "fly" and ahead > 0.0 and ahead < reach and below > -reach * 0.6 and below < reach * 1.2:
			pet.fire.blow = 0.0
			pet.fire.huffing = true  # the last of the flames burn out by themselves
			pet.voice.play("roar")
	# Turning puts the mouth at the other end, so only turn for a pointer beyond that.
	pet.movement.wants_turn = pet.fire.blow < 0.0 and ahead < -absf(pet.look.size.x - 2.0 * pet.look.mouths["fly"][0][0].x) - 20.0
	# Stop short of it, so that the flames have room.
	var short: float = ahead - reach * 0.6
	if short > 0.0 and absf(below) > 60.0:
		short = maxf(short - 80.0, 0.0)  # get level with it first
	return clampf(short * 3.0, -90.0, pet.movement.fly_speed())


func on_hoard_poked() -> void:
	# Not while away or carrying something, nor when already on the way.
	if pet.errands.loot or burn or pet.state in ["fetch", "blast", "leave", "away", "held", "thrown", "hunt"] or (pet.state == "visit" and pet.errands.after in ["guard", "hunt"]) or (pet.state == "go" and pet.errands.then == "blast"):
		return
	pet.voice.play("growl")
	pet.talking.quip("treasure")
	# After your pointer, unless the menu or something full screen is in the way.
	pet.start("guard" if pet.menu.visible or pet.hotkey.full else "hunt")
	if pet.state == "go":
		pet.movement.cruise_altitude = 70.0  # no time to climb
