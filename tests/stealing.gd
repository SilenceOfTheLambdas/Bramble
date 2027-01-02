extends "res://tests/case.gd"
## Making off with the pointer, and every way that it is given back.

const CASES := ["left", "right", "under", "low", "edge", "top", "asleep", "shaken", "button", "hotkey", "calmed", "dodging"]


func run() -> void:
	keep_calm()
	pet.menu.chaos = 2
	stand(1200.0)
	var at := area().position
	spot = Vector2(at) + {"left": Vector2(500, 900), "right": Vector2(2000, 500), "under": Vector2(1290, 1150), "low": Vector2(700, 1375),
		"edge": Vector2(3, 700), "top": Vector2(1500, 5)}.get(case, Vector2(800, 900))
	spot = spot.clamp(Vector2(at), Vector2(area().end) - Vector2.ONE)
	if case == "asleep":
		sleep(1200.0)
	if case == "dodging":
		pointing = func() -> Vector2: return Vector2(at) + Vector2(1200 + 700 * sin(clock * 2.2), 800 + 300 * cos(clock * 1.7))
	await process_frame
	pet.start("steal")
	if case == "button":
		pointing = func() -> Vector2:
			pet.hotkey.busy = true
			return spot
		await wait(17.0)
		check(pet.puts == 0 and pet.state != "steal", "never takes it while a button is held")
		return
	var took := await until(func() -> bool: return pet.stealing.has_pointer, 14.0)
	if case == "dodging":
		pointing = Callable()
		return
	if not took:
		check(case == "top" or case == "edge" or case == "low", "takes the pointer")
		return
	var from: Vector2 = pet.fake
	var began := clock
	pointing = Callable()
	await wait(0.4)
	match case:
		"shaken":
			pointing = func() -> Vector2: return pet.fake + Vector2(30 if int(clock * 20) % 2 else -30, 0)
			await until(func() -> bool: return not pet.stealing.has_pointer, 2.0)
			pointing = Callable()
			check(clock - began < 1.5, "lets go when shaken")
		"hotkey": pet.leaving.toggle()
		"calmed":
			pet.menu.chaos = 0
			pet._on_menu_changed()
	spot = pet.fake
	check(await until(func() -> bool: return not pet.stealing.has_pointer, 2.5), "gives it back")
	var puts: int = pet.puts
	check(pet.fake.distance_to(from) < 600.0, "does not take it far")
	spot = pet.fake
	await wait(4.0)
	check(pet.puts == puts, "leaves it alone afterwards")
