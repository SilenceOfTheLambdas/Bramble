extends "res://tests/case.gd"
## Breathing fire, and the mark that it leaves.

const CASES := ["left", "right", "calm", "rubbed", "fades", "most"]


func run() -> void:
	keep_calm()
	stand(1000.0, 1 if case == "right" else -1)
	pet._menu.chaos = 0 if case == "calm" else 1
	for i in 5 if case == "most" else 1:
		pet._start("fire")
		check(await until_clip("fire", 6.0), "breathes fire")
		await until_clip("idle", 6.0)
		pet._state_left = 1e9
	match case:
		"calm":
			check(pet._scorches.is_empty(), "leaves no mark when calm")
		"most":
			check(pet._scorches.size() == 3, "leaves no more than three marks, not %d" % pet._scorches.size())
		_:
			check(pet._scorches.size() == 1, "leaves a mark")
	if case == "rubbed":
		var middle: Vector2 = Vector2(pet._scorches[0].position) + Vector2(pet._scorches[0].size) * 0.55
		pointing = func() -> Vector2: return middle + Vector2(sin(clock * 20.0) * 30.0, 0)
		check(await until(func() -> bool: return pet._scorches.is_empty(), 6.0), "can be rubbed away")
	elif case == "fades":
		await wait(50.0)
		check(not pet._scorches.is_empty(), "stays for a while")
		check(await until(func() -> bool: return pet._scorches.is_empty(), 15.0), "fades away")
