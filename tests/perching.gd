extends "res://tests/case.gd"
## Resting on top of a pretend window, and what can happen to it meanwhile.

const CASES := ["bored", "rides", "yanked", "closed", "closed_midflight", "closed_settling", "covered", "covered_midflight", "clicked",
	"hotkey", "grabbed", "too_narrow", "big", "small"]


func set_up() -> void:
	super()
	pet.menu.size_factor = {"big": 1.25, "small": 0.75}.get(case, 1.0)


func run() -> void:
	keep_calm()
	stand(1000.0)
	var left := area().position.x + 600
	var right := left + (300 if case == "too_narrow" else 1000)
	var top := area().end.y - 500
	var helper: Node = pet.hotkey
	helper.perches.assign([{"window": "1", "left": left, "right": right, "top": top, "in_use": false, "window_left": left, "window_right": right}])
	if case == "too_narrow":
		check(pet.perching.find().is_empty(), "there is no room")
		return
	pet.start("perch")
	match case:
		"closed_midflight", "covered_midflight":
			await until_clip("fly")
			(helper.window_gone if case == "closed_midflight" else helper.window_covered).emit("1")
			check(pet.state == "fly", "flies somewhere else")
			return
		"closed_settling":
			await until_clip("settledown")
			await wait(1.0)
			helper.window_gone.emit("1")
			check(await until_clip("dazed"), "falls")
			return
	check(await until_clip("dangle", 30.0), "lies down on it")
	pet.state_left = 1e9
	await wait(1.0)
	check(absf(root.position.y + pet.look.soles - top) < 2.0, "right on the edge")
	match case:
		"bored":
			pet.state_left = 0.1
			check(await until_state("fly", 10.0), "flies off")
		"rides":
			for i in 60:
				helper.window_moved.emit("1", left + i * 4, right + i * 4, top - i * 2)
				await process_frame
			await wait(0.2)
			check(pet.clip == "dangle", "stays on")
			check(absf(root.position.y + pet.look.soles - (top - 118)) < 2.0, "goes along with it")
		"yanked":
			helper.window_moved.emit("1", left + 700, right + 700, top - 100)
			check(await until_clip("dazed"), "falls off")
		"closed", "big", "small":
			helper.window_gone.emit("1")
			check(await until_clip("slip", 1.0), "hangs there for a moment")
			check(await until_clip("dazed"), "falls")
		"covered":
			helper.window_covered.emit("1")
			check(pet.state == "fly", "leaves")
		"clicked":
			click()
			check(await until(func() -> bool: return pet.clip == "idle", 20.0), "flies down")
		"hotkey":
			pet.leaving.toggle()
			check(await until_state("away", 15.0), "goes away")
		"grabbed":
			spot = body()
			pet.fake = spot
			press(true)
			spot += Vector2(0, -120)
			await wait(1.0)
			check(pet.state == "held" and not pet.perching.is_on, "is picked up")
			press(false)
			check(await until(func() -> bool: return pet.clip == "idle" or pet.clip == "walk", 20.0), "lands")
