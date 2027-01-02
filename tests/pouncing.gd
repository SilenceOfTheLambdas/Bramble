extends "res://tests/case.gd"
## Stalking a pointer that has been left lying near him.

const CASES := ["left", "right", "behind", "raised", "dodged", "calm", "too_far", "too_high", "button", "hotkey", "picked_up", "clicked",
	"hotkey_in_air", "picked_up_in_air", "clicked_in_air"]


func run() -> void:
	keep_calm()
	var facing := 1 if case == "right" else -1
	stand(1000.0, facing)
	pet.menu.chaos = 0 if case == "calm" else 2
	pet.pouncing.rest = 0.0
	var side := -facing if case == "behind" else facing
	var middle: float = pet.x + pet.look.size.x / 2.0
	spot = Vector2(middle + side * (600.0 if case == "too_far" else 190.0),
		area().end.y - {"too_high": 250.0, "raised": 80.0}.get(case, 15.0))
	var before: float = pet.x
	# He does not always go for it, so let it come to rest a few times.
	for i in 8:
		if await until_state("pounce", 1.6):
			break
		spot.y += 4 if i % 2 else -4
	if case in ["calm", "too_far", "too_high"]:
		check("pounce" not in states, "leaves it alone")
		return
	check(pet.state == "pounce", "goes for it")
	check(await until_clip("stalk", 8.0), "creeps up")
	if case in ["dodged", "button", "hotkey", "picked_up", "clicked"]:
		await wait(1.5)
	elif case.ends_with("in_air"):
		await until(func() -> bool: return pet.clip in ["spring", "fumble"], 6.0)
		await wait(0.35)
	match case:
		"dodged":
			spot += Vector2(-120, -40)
			check(await until_clip("fumble", 6.0), "misses")
			check(await until_clip("idle", 8.0), "and gets over it")
		"button":
			pet.hotkey.busy = true
			await wait(4.0)
			check("spring" not in clips and "fumble" not in clips, "does not spring while a button is held")
		"hotkey", "hotkey_in_air":
			pet.leaving.toggle()
			check(await until_state("away", 12.0), "goes away")
		"picked_up", "picked_up_in_air":
			pet.throwing._pick_up()
			await wait(1.0)
			check(pet.state == "held", "is picked up")
			pet.throwing.let_go()
		"clicked", "clicked_in_air":
			pet._click()
			check(await until_clip("idle", 8.0), "ends up standing")
		_:
			check(await until(func() -> bool: return pet.clip in ["spring", "fumble"], 6.0), "springs")
			check(await until_clip("idle", 8.0), "gets up")
			check(absf(pet.x - before) < 60.0 or case == "behind", "ends up where he was")
			check(pet.pouncing.rest > 0.0, "and rests")
	check(pet.puts == 0, "never moves the pointer")
