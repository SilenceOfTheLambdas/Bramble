extends "res://tests/case.gd"
## The sneeze, chasing his tail, and the marshmallow.

const CASES := ["sneeze_left", "sneeze_right", "sneeze_edge", "sneeze_hotkey", "dizzy_left", "dizzy_right", "dizzy_click", "dizzy_poke",
	"toast_left", "toast_right", "toast_poke", "toast_hotkey"]


func run() -> void:
	keep_calm()
	var antic := case.get_slice("_", 0)
	var how := case.get_slice("_", 1)
	stand(900.0, 1 if how == "right" else -1)
	if how == "edge":
		stand(area().size.x - pet.look.size.x - 5.0)
	var before: float = pet.x
	pet.start(antic)
	check(await until_clip(antic, 6.0), "begins")
	if how in ["click", "poke", "hotkey"]:
		await wait(2.0)
		match how:
			"click": click()
			"poke": poke_pile()
			"hotkey": pet.leaving.toggle()
		await wait(8.0)
		check(pet.clip != antic, "ends")
		return
	check(await until_clip("idle", 9.0), "ends")
	check(is_on_screen(), "is still on the screen")
	if antic == "sneeze" and how != "edge":
		check((pet.x - before) * pet.direction < -20.0, "is shoved backwards")
