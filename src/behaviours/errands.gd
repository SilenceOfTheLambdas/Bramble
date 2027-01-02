extends "res://src/bramble/part.gd"
## Going somewhere to do something: to the treasure, off the screen to find more, or to another screen.

## Further than this, he flies there instead of trotting.
const FAR := 280.0
## How close counts as being there.
const NEAR := 16.0
## How long he is off the screen finding treasure.
const AWAY_SECONDS := 2.0

## Where an errand ("go") leads, which way to face there (0 is either), and what to do then.
var target_x := 0.0
var target_facing := 0
var then := ""
var coming_down := false
## Which edge he leaves by: 1 is right, -1 is left. And how much longer he stays out of sight.
var exit := 1
var away_left := 0.0
## The treasure in his mouth, or "".
var loot := ""
var loot_sprite := Sprite2D.new()
## The screen with the treasure on it, and what to do on reaching another screen.
var home := 0
var after := ""


## Which side to leave by for the screen with the treasure, or with the video when that is
## the errand, or 0 if there is no way.
func way_there() -> int:
	var goal: int = pet.watching.target_screen() if after == "watch" else home
	var there := DisplayServer.screen_get_usable_rect(goal).get_center().x
	var side := signi(there - DisplayServer.screen_get_usable_rect(pet.screen).get_center().x)
	return side if side and pet.screens.neighbour(side) >= 0 else 0


## Flies from one screen to the next, at a height that both of them have.
func cross_over() -> void:
	var here := DisplayServer.screen_get_usable_rect(pet.screen)
	var other: int = pet.screens.neighbour(exit)
	if other < 0:  # unplugged
		pet.start("fly")
		return
	var there := DisplayServer.screen_get_usable_rect(other)
	var lowest := here.end.y - mini(here.end.y, there.end.y) + 40.0
	var highest: float = here.end.y - maxi(here.position.y, there.position.y) - pet.look.size.y
	pet.movement.cruise_altitude = clampf(pet.movement.cruise_altitude, lowest, maxf(lowest, highest))
	var border := here.end.x if exit > 0 else here.position.x
	var past: float = (pet.x + pet.look.size.x / 2.0 - border) * exit
	if absf(pet.altitude - pet.movement.cruise_altitude) > 30.0 and past > -pet.look.size.x / 2.0:
		pet.x -= (past + pet.look.size.x / 2.0) * exit  # wait at the border until level
	elif past >= 0.0:
		pet.screen = other
		pet.altitude += there.end.y - here.end.y
		var next := after
		after = ""
		pet.start(next if next else "fly")


func come_back_with_loot() -> void:
	loot = pet.hoard.KINDS.pick_random()
	pet.direction = -exit
	go(beside_hoard(0.0), pet.hoard.side(), "drop")
	pet.movement.cruise_altitude = minf(pet.movement.cruise_altitude, 160.0)


func hoard_middle() -> float:
	return pet.hoard.position.x + pet.hoard.size.x / 2.0


## Where to stand, facing the hoard, with the mouth this far short of its middle.
func beside_hoard(gap: float) -> float:
	var mouth: float = pet.look.mouths["idle"][0][0].x
	if pet.hoard.side() > 0:
		return hoard_middle() - (pet.look.size.x - mouth) - gap
	return hoard_middle() - mouth + gap


## If he is on his way to it, he heads for where it is now.
func on_hoard_moved() -> void:
	if pet.state != "go" or then not in ["drop", "blast", "circle"]:
		return
	var x: float = hoard_middle() - pet.look.size.x / 2.0
	if then != "circle":
		x = beside_hoard(70.0 * pet.look.ratio if then == "blast" else 0.0)
		target_facing = pet.hoard.side()
	var area := DisplayServer.screen_get_usable_rect(pet.screen)
	target_x = clampf(x, area.position.x, area.end.x - pet.look.size.x)


func go(x: float, facing: int, errand: String) -> void:
	var area := DisplayServer.screen_get_usable_rect(pet.screen)
	pet.start("go")
	target_x = clampf(x, area.position.x, area.end.x - pet.look.size.x)
	target_facing = facing
	then = errand
	coming_down = false
