extends "res://tests/case.gd"
## Stroking him with the pointer.

const CASES := ["short", "walking", "asleep", "treat", "too_much", "clicked", "hotkey", "picked_up", "passing_by"]


func run() -> void:
	keep_calm()
	stand()
	if case == "walking":
		walk()
	elif case == "asleep":
		sleep()
	elif case == "too_much":
		pet.menu.chaos = 2
	await wait(0.3)
	if case == "passing_by":
		var from := body() + Vector2(-400, 0)
		var began := clock
		pointing = func() -> Vector2: return from + Vector2((clock - began) * 800.0, 0)
		await wait(1.5)
		check("pet" not in states, "crossing him once is not stroking")
		return
	stroking = true
	if case == "asleep":
		await wait(3.0)
		check(pet.look.hearts.visible and pet.state == "sleep", "has hearts, and sleeps on")
		return
	check(await until_clip("pet", 6.0), "leans into it")
	check(pet.look.hearts.visible, "has hearts")
	match case:
		"short", "walking":
			await wait(1.0)
			stroking = false
			check(await until_clip("idle", 6.0), "stops when it stops")
			check("roll" not in clips, "does not roll over yet")
		"treat":
			check(await until_clip("roll", 10.0), "rolls over")
			stroking = false
			check(await until_clip("idle", 8.0), "gets up")
			clips.clear()
			stroking = true
			await wait(7.0)
			check("roll" not in clips, "does not do it again so soon")
		"too_much":
			check(await until(func() -> bool: return pet.petting._sulk > 0.0, 16.0), "has enough")
			await wait(4.0)
			check(pet.state != "pet", "sulks")
		"clicked":
			stroking = false
			click()
			check(await until_clip("idle", 6.0), "stops")
		"hotkey":
			await until_clip("roll", 10.0)
			pet.leaving.toggle()
			stroking = false
			check(await until_state("away", 12.0), "goes away")
		"picked_up":
			stroking = false
			spot = body()
			pet.fake = spot
			press(true)
			spot += Vector2(0, -150)
			await wait(1.0)
			check(pet.state == "held", "is picked up")
			press(false)
