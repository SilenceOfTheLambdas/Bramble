extends "res://tests/case.gd"
## Touching the treasure: he chases the pointer and sets it alight.

const CASES := ["near", "far", "low", "behind", "asleep", "walking", "moving", "pile_left", "shaken", "escape", "unreachable",
	"again", "full", "full_midway", "hotkey", "menu"]


func run() -> void:
	keep_calm()
	fill_pile(4)
	stand(900.0)
	spot = Vector2(area().position.x + 600.0, area().end.y - 420.0)
	match case:
		"far": spot = Vector2(area().end.x - 200.0, area().end.y - 700.0)
		"low": spot = Vector2(area().position.x + 400.0, area().end.y - 12.0)
		"behind": spot.x = area().position.x + 1500.0
		"asleep": sleep(900.0)
		"walking": walk(900.0, 1)
		"moving": pointing = func() -> Vector2: return spot + Vector2(sin(clock * 1.5) * 150.0, sin(clock * 2.3) * 60.0)
		"escape": pointing = func() -> Vector2: return Vector2(area().end.x - 50 if pet._x < area().get_center().x else area().position.x + 50, spot.y)
		"unreachable": spot.y = area().position.y - 900.0
		"pile_left": drag_pile(-9000)
		"full", "menu": pet._hotkey.full = true
	await wait(0.4)
	stand_clear()
	poke_pile()
	if case == "full":  # he only guards it then
		check(pet._state == "go", "goes to the pile instead")
		check(await until_clip("fire", 30.0), "breathes fire beside it")
		check(pet._burn == null, "leaves the pointer alone")
		return
	if case == "full_midway":
		await wait(1.2)
		pointing = func() -> Vector2:
			pet._hotkey.full = true
			return spot
		await wait(6.0)
		check(pet._burn == null and pet._state != "hunt", "gives up")
		return
	var lit := await until(func() -> bool: return pet._burn != null, 16.0)
	if case in ["escape", "unreachable"]:
		check(not lit, "does not catch it")
		check(pet._state != "hunt", "gives up in the end")
		return
	if case == "menu":
		return
	check(lit, "sets the pointer alight")
	await wait(1.0)
	match case:
		"shaken":
			pointing = func() -> Vector2: return spot + Vector2(sin(clock * 40.0) * 60.0, 0)
			check(await until(func() -> bool: return pet._burn == null, 2.5), "can be shaken out")
		"hotkey":
			pet._on_hotkey()
			await wait(0.3)
			check(pet._burn == null, "goes out when he is sent away")
		"again":
			poke_pile()
			check(pet._state != "hunt", "once at a time")
		_:
			check(await until(func() -> bool: return pet._burn == null, 9.0), "burns out")


## The states above may have changed what he was doing while waiting.
func stand_clear() -> void:
	pet._state_left = 1e9
