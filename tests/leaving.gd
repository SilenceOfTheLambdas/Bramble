extends "res://tests/case.gd"
## Sent away with the hotkey from whatever he is doing, and called back.

const CASES := ["walking", "asleep", "circling", "fire", "flying", "carrying", "changed_mind", "on_the_right"]


func run() -> void:
	keep_calm()
	fill_pile(6)
	walk(1200.0)
	match case:
		"asleep": sleep(1200.0)
		"on_the_right": walk(area().size.x - 260.0, 1)
		"circling":
			pet.start("potter")
			check(await until_clip("circle", 25.0), "circles")
		"fire":
			pet.start("fire")
			await until_clip("fire")
			await wait(1.0)
		"flying":
			pet.start("fly")
			pet.state_left = 1e9
			await until_clip("fly")
		"carrying":
			pet.start("fetch")
			check(await until(func() -> bool: return pet.errands.loot != "" and is_on_screen(), 50.0), "has treasure")
	await wait(0.5)
	pet.leaving.toggle()
	check(not pet.hoard.visible, "the pile goes at once")
	if case == "changed_mind":
		await until_clip("fly", 6.0)
		pet.leaving.toggle()
		check(pet.hoard.visible and pet.state == "fly", "stays after all")
		return
	check(await until_state("away", 8.0), "goes")
	await wait(1.0)
	check(not Rect2i(root.position, root.size).intersects(area()), "is out of sight")
	pet.leaving.toggle()
	check(pet.hoard.visible, "the pile comes back")
	check(await until(func() -> bool: return is_on_screen() and pet.clip in ["idle", "walk"], 40.0), "comes back")
	if case == "carrying":
		check(await until(func() -> bool: return pet.hoard.pieces.size() == 7, 30.0), "delivers what he was carrying")
