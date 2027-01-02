extends "res://tests/case.gd"
## Picked up, carried, and thrown at the edges of the screen.

const CASES := ["left", "right", "up", "down", "skim", "big", "small", "asleep", "loot", "gentle", "swinging", "click", "flicks"]
const THROWS := {"left": Vector2(-2800, -300), "right": Vector2(2800, -200), "up": Vector2(200, -2800), "down": Vector2(300, 2600),
	"skim": Vector2(-2800, 900), "asleep": Vector2(-2600, 0), "loot": Vector2(2600, -300), "big": Vector2(-2600, -300), "small": Vector2(200, -2600)}


func set_up() -> void:
	super()
	pet._menu.size_factor = {"big": 1.25, "small": 0.75}.get(case, 1.0)


func run() -> void:
	keep_calm()
	walk(1300.0)
	if case == "asleep":
		sleep(1300.0)
	if case == "loot":
		pet._loot = "crown"
	if case == "click":
		spot = body()
		pet.fake = spot
		click()
		check(pet._hop > 0.0 and pet._state == "walk", "a click only makes him hop")
		return
	if case == "flicks":
		await _flicks()
		return
	await _lift()
	check(pet._state == "held", "is picked up")
	if case == "swinging":
		var hung := spot
		pointing = func() -> Vector2: return hung + Vector2(300.0 * sin(clock * 9.0), 0)
		await wait(3.0)
		pointing = Callable()
	await _throw(THROWS.get(case, Vector2(120, 0)), 0.15)
	if case in ["gentle", "swinging"]:
		check(pet._state != "thrown", "is put down gently")
	else:
		check(pet._state == "thrown", "is thrown")
		check(await until_clip("dazed", 12.0), "lands in a heap")
		check(("splat" in clips) == (case != "down"), "hits the edge, unless thrown at the floor")
	check(await until(func() -> bool: return pet._clip in ["idle", "walk"] and is_on_screen(), 45.0), "gets up again")


func _lift() -> void:
	spot = body()
	pet.fake = spot
	press(true)
	var from := spot
	var began := clock
	pointing = func() -> Vector2: return from + Vector2(0, -400.0 * minf((clock - began) / 0.5, 1.0))
	await wait(0.8)
	spot = pet.fake
	pointing = Callable()


func _throw(speed: Vector2, seconds: float) -> void:
	var from := spot
	var began := clock
	pointing = func() -> Vector2: return from + speed * (clock - began)
	await wait(seconds)
	press(false)
	pointing = Callable()


## It takes a real flick: [speed, for how long, whether that throws him].
func _flicks() -> void:
	for flick: Array in [[600.0, 0.3, false], [1200.0, 0.3, false], [1900.0, 0.3, false], [2800.0, 0.15, true], [4500.0, 0.12, true], [3000.0, 0.03, false]]:
		stand(1500.0)
		await wait(0.2)
		await _lift()
		await _throw(Vector2(-flick[0], 0), flick[1])
		check((pet._state == "thrown") == flick[2], "%d pixels a second for %.2f s" % [flick[0], flick[1]])
